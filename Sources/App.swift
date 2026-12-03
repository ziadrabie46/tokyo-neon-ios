import UIKit
import WebKit
import UniformTypeIdentifiers
import CryptoKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = GameViewController()
        window.backgroundColor = .black
        window.makeKeyAndVisible()
        self.window = window
        return true
    }
}

/// Serves the bundled Game folder under tokyoneon://app/ so fetch() and module loading work offline.
final class BundleSchemeHandler: NSObject, WKURLSchemeHandler {
    private let root: URL = Bundle.main.resourceURL!.appendingPathComponent("Game", isDirectory: true)

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else { return }
        var path = url.path
        if path.isEmpty || path == "/" { path = "/index.html" }
        let rel = String(path.dropFirst())
        // a downloaded in-game update wins over the files bundled in the app
        var file = root.appendingPathComponent(rel).standardizedFileURL
        let upd = Updater.gameDir.appendingPathComponent(rel).standardizedFileURL
        if upd.path.hasPrefix(Updater.gameDir.standardizedFileURL.path + "/"), FileManager.default.fileExists(atPath: upd.path) { file = upd }
        guard file.path.hasPrefix(root.standardizedFileURL.path) || file == upd,
              let data = try? Data(contentsOf: file) else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        let mime: String
        switch file.pathExtension.lowercased() {
        case "html": mime = "text/html; charset=utf-8"
        case "js": mime = "text/javascript; charset=utf-8"
        case "glb": mime = "model/gltf-binary"
        default: mime = UTType(filenameExtension: file.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        }
        let headers = ["Content-Type": mime, "Content-Length": String(data.count), "Access-Control-Allow-Origin": "*"]
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: headers)!
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}

/// In-game updates: changed game files from the gh-pages branch are downloaded into Application Support/upd/game
/// and served instead of the bundled ones. An update that never reaches the menu twice in a row is removed,
/// and a newer app build always wins.
final class Updater: NSObject, WKScriptMessageHandler {
    static let native = 2
    static let base = "https://raw.githubusercontent.com/ziadrabie46/tokyo-neon-ios/gh-pages/"
    static let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("upd", isDirectory: true)
    static let gameDir = dir.appendingPathComponent("game", isDirectory: true)
    static let stageDir = dir.appendingPathComponent("stage", isDirectory: true)
    weak var webView: WKWebView?
    private var remote: [String: Any]?
    private var busy = false
    private let fm = FileManager.default
    private let ud = UserDefaults.standard

    private static func json(_ url: URL) -> [String: Any]? {
        guard let d = try? Data(contentsOf: url) else { return nil }
        return (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
    }
    private var bundled: [String: Any] {
        let u: URL = Bundle.main.resourceURL!.appendingPathComponent("Game/manifest.json")
        return Updater.json(u) ?? [:]
    }
    private var current: [String: Any] {
        let u: URL = Updater.gameDir.appendingPathComponent("manifest.json")
        if let j = Updater.json(u) { return j }
        return bundled
    }
    private static func int(_ o: [String: Any], _ k: String, _ d: Int) -> Int {
        if let v = o[k] as? Int { return v }
        return d
    }
    private static func files(_ o: [String: Any]) -> [String: [String: Any]] {
        if let f = o["files"] as? [String: [String: Any]] { return f }
        return [:]
    }
    private static func hash(_ f: [String: [String: Any]], _ k: String) -> String? {
        guard let e = f[k] else { return nil }
        return e["h"] as? String
    }
    private static func size(_ f: [String: [String: Any]], _ k: String) -> Int {
        guard let e = f[k] else { return 0 }
        return Updater.int(e, "s", 0)
    }

    /// Called once per launch, before the page loads.
    func boot() {
        guard fm.fileExists(atPath: Updater.gameDir.path) else { return }
        let om: [String: Any] = Updater.json(Updater.gameDir.appendingPathComponent("manifest.json")) ?? [:]
        let ob: Int = Updater.int(om, "build", 0)
        let bb: Int = Updater.int(bundled, "build", 0)
        let fails = ud.integer(forKey: "updFails")
        if ob <= bb || fails >= 2 { try? fm.removeItem(at: Updater.gameDir); ud.set(0, forKey: "updFails") }
        else { ud.set(fails + 1, forKey: "updFails") }
    }

    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        switch m.body as? String {
        case "ok": ud.set(0, forKey: "updFails")
        case "check": Task { await check() }
        case "start": Task { await start() }
        case "apply": webView?.load(URLRequest(url: URL(string: "tokyoneon://app/index.html")!))
        default: break
        }
    }

    private func send(_ o: [String: Any]) {
        guard let d = try? JSONSerialization.data(withJSONObject: o), let s = String(data: d, encoding: .utf8) else { return }
        DispatchQueue.main.async { self.webView?.evaluateJavaScript("window.__upd&&window.__upd(\(s))") }
    }

    private func fetch(_ path: String) async throws -> Data {
        var req = URLRequest(url: URL(string: Updater.base + path)!)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.timeoutInterval = 30
        let (d, r) = try await URLSession.shared.data(for: req)
        guard (r as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return d
    }

    /// (files to download, files to keep from the current update); files equal to the bundled ones are skipped.
    private func plan(_ r: [String: Any]) -> ([String], [String]) {
        let rf: [String: [String: Any]] = Updater.files(r)
        let bf: [String: [String: Any]] = Updater.files(bundled)
        let isUpd: Bool = fm.fileExists(atPath: Updater.gameDir.appendingPathComponent("manifest.json").path)
        var cf: [String: [String: Any]] = [:]
        if isUpd { cf = Updater.files(current) }
        var dl: [String] = []
        var keep: [String] = []
        for k in rf.keys {
            guard let h = Updater.hash(rf, k) else { continue }
            if Updater.hash(bf, k) == h { continue }
            let local: String = Updater.gameDir.appendingPathComponent(k).path
            if Updater.hash(cf, k) == h && fm.fileExists(atPath: local) { keep.append(k); continue }
            dl.append(k)
        }
        return (dl, keep)
    }

    private func check() async {
        if busy { return }
        do {
            let d = try await fetch("manifest.json?t=\(Int(Date().timeIntervalSince1970))")
            guard let r = (try JSONSerialization.jsonObject(with: d)) as? [String: Any] else { throw URLError(.cannotParseResponse) }
            remote = r
            let rb: Int = Updater.int(r, "build", 0)
            let cb: Int = Updater.int(current, "build", 0)
            let rf: [String: [String: Any]] = Updater.files(r)
            var size: Int = 0
            for k in plan(r).0 { size += Updater.size(rf, k) }
            let store: Bool = Updater.int(r, "minNative", 1) > Updater.native
            let avail: Bool = rb > cb
            let name: String = (r["name"] as? String) ?? ""
            var o: [String: Any] = [:]
            o["t"] = "info"; o["cur"] = cb; o["build"] = rb; o["name"] = name; o["store"] = store; o["avail"] = avail; o["size"] = size
            send(o)
        } catch { send(["t": "err", "e": "\(error)"]) }
    }

    private func start() async {
        guard !busy, let r = remote else { return }
        if Updater.int(r, "minNative", 1) > Updater.native { return }
        busy = true
        defer { busy = false }
        do {
            let p = plan(r)
            let dl: [String] = p.0
            let keep: [String] = p.1
            let rf: [String: [String: Any]] = Updater.files(r)
            try? fm.removeItem(at: Updater.stageDir)
            try fm.createDirectory(at: Updater.stageDir, withIntermediateDirectories: true)
            for k in keep {
                let to = Updater.stageDir.appendingPathComponent(k)
                try fm.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true)
                try fm.copyItem(at: Updater.gameDir.appendingPathComponent(k), to: to)
            }
            var total: Int = 1
            for k in dl { total += Updater.size(rf, k) }
            var done: Int = 0
            for k in dl {
                let h: String = Updater.hash(rf, k) ?? ""
                var parts: [String] = []
                for seg in k.split(separator: "/") {
                    let s0: String = String(seg)
                    parts.append(s0.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? s0)
                }
                let enc: String = parts.joined(separator: "/")
                let d: Data = try await fetch(enc + "?v=" + h)
                var got: String = ""
                for byte in Insecure.SHA1.hash(data: d) { got += String(format: "%02x", byte) }
                guard got == h else { throw URLError(.cannotDecodeContentData) }
                let to = Updater.stageDir.appendingPathComponent(k)
                try fm.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true)
                try d.write(to: to)
                done += d.count
                let frac: Double = min(1.0, Double(done) / Double(total))
                send(["t": "prog", "p": frac])
            }
            try JSONSerialization.data(withJSONObject: r).write(to: Updater.stageDir.appendingPathComponent("manifest.json"))
            try? fm.removeItem(at: Updater.gameDir)
            try fm.moveItem(at: Updater.stageDir, to: Updater.gameDir)
            ud.set(0, forKey: "updFails")
            let nb: Int = Updater.int(r, "build", 0)
            send(["t": "done", "build": nb])
        } catch {
            try? fm.removeItem(at: Updater.stageDir)
            send(["t": "err", "e": "\(error)"])
        }
    }
}

final class GameViewController: UIViewController, WKNavigationDelegate {
    private var webView: WKWebView!
    private let updater = Updater()

    override func loadView() {
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(BundleSchemeHandler(), forURLScheme: "tokyoneon")
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.websiteDataStore = .default()
        updater.boot()
        config.userContentController.add(updater, name: "upd")
        webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.navigationDelegate = self
        updater.webView = webView
        view = webView
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        webView.load(URLRequest(url: URL(string: "tokyoneon://app/index.html")!))
    }

    /// iOS kills the web content process when memory runs out; reload instead of leaving a black screen.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.load(URLRequest(url: URL(string: "tokyoneon://app/index.html?recovered=1")!))
    }

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }
}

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
    private var bundled: [String: Any] { Updater.json(Bundle.main.resourceURL!.appendingPathComponent("Game/manifest.json")) ?? [:] }
    private var current: [String: Any] { Updater.json(Updater.gameDir.appendingPathComponent("manifest.json")) ?? bundled }

    /// Called once per launch, before the page loads.
    func boot() {
        guard fm.fileExists(atPath: Updater.gameDir.path) else { return }
        let ob = (Updater.json(Updater.gameDir.appendingPathComponent("manifest.json"))?["build"] as? Int) ?? 0
        let bb = (bundled["build"] as? Int) ?? 0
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
        let rf = r["files"] as? [String: [String: Any]] ?? [:]
        let bf = bundled["files"] as? [String: [String: Any]] ?? [:]
        let isUpd = fm.fileExists(atPath: Updater.gameDir.appendingPathComponent("manifest.json").path)
        let cf = isUpd ? (current["files"] as? [String: [String: Any]] ?? [:]) : [:]
        var dl: [String] = [], keep: [String] = []
        for (k, v) in rf {
            let h = v["h"] as? String ?? ""
            if (bf[k]?["h"] as? String) == h { continue }
            if (cf[k]?["h"] as? String) == h, fm.fileExists(atPath: Updater.gameDir.appendingPathComponent(k).path) { keep.append(k); continue }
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
            let rb = r["build"] as? Int ?? 0, cb = current["build"] as? Int ?? 0
            let rf = r["files"] as? [String: [String: Any]] ?? [:]
            let size = plan(r).0.reduce(0) { $0 + ((rf[$1]?["s"] as? Int) ?? 0) }
            send(["t": "info", "cur": cb, "build": rb, "name": r["name"] as? String ?? "", "store": (r["minNative"] as? Int ?? 1) > Updater.native, "avail": rb > cb, "size": size])
        } catch { send(["t": "err", "e": "\(error)"]) }
    }

    private func start() async {
        guard !busy, let r = remote, (r["minNative"] as? Int ?? 1) <= Updater.native else { return }
        busy = true
        defer { busy = false }
        do {
            let (dl, keep) = plan(r)
            let rf = r["files"] as? [String: [String: Any]] ?? [:]
            try? fm.removeItem(at: Updater.stageDir)
            try fm.createDirectory(at: Updater.stageDir, withIntermediateDirectories: true)
            for k in keep {
                let to = Updater.stageDir.appendingPathComponent(k)
                try fm.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true)
                try fm.copyItem(at: Updater.gameDir.appendingPathComponent(k), to: to)
            }
            let total = max(1, dl.reduce(0) { $0 + ((rf[$1]?["s"] as? Int) ?? 0) })
            var done = 0
            for k in dl {
                let h = rf[k]?["h"] as? String ?? ""
                let enc = k.split(separator: "/").map { String($0).addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? String($0) }.joined(separator: "/")
                let d = try await fetch(enc + "?v=" + h)
                let got = Insecure.SHA1.hash(data: d).map { String(format: "%02x", $0) }.joined()
                guard got == h else { throw URLError(.cannotDecodeContentData) }
                let to = Updater.stageDir.appendingPathComponent(k)
                try fm.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true)
                try d.write(to: to)
                done += d.count
                send(["t": "prog", "p": min(1.0, Double(done) / Double(total))])
            }
            try JSONSerialization.data(withJSONObject: r).write(to: Updater.stageDir.appendingPathComponent("manifest.json"))
            try? fm.removeItem(at: Updater.gameDir)
            try fm.moveItem(at: Updater.stageDir, to: Updater.gameDir)
            ud.set(0, forKey: "updFails")
            send(["t": "done", "build": r["build"] as? Int ?? 0])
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

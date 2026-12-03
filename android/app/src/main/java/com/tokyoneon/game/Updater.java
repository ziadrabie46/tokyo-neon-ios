package com.tokyoneon.game;

import android.app.Activity;
import android.content.SharedPreferences;
import android.webkit.JavascriptInterface;
import android.webkit.WebResourceResponse;
import android.webkit.WebView;

import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.net.URLEncoder;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.Iterator;
import java.util.List;

/**
 * In-game updates. The game files published on the gh-pages branch are compared with the ones in the app
 * (Game/manifest.json); changed files are downloaded into filesDir/upd/game and served instead of the bundled assets.
 * An update that never reaches the menu twice in a row is removed again, and a newer APK always wins.
 */
public class Updater {
    static final int NATIVE = 2;
    static final String BASE = "https://raw.githubusercontent.com/ziadrabie46/tokyo-neon-ios/gh-pages/";

    private final Activity act;
    private final WebView web;
    private final File game, stage;
    private final SharedPreferences sp;
    private volatile JSONObject remote;
    private volatile boolean busy;

    Updater(Activity a, WebView w) {
        act = a; web = w;
        File dir = new File(a.getFilesDir(), "upd");
        game = new File(dir, "game"); stage = new File(dir, "stage");
        sp = a.getSharedPreferences("upd", 0);
    }

    /** Called once per app launch, before the page loads. */
    void boot() {
        try {
            if (!game.isDirectory()) return;
            int ob = readJson(new File(game, "manifest.json")).optInt("build", 0);
            int bb = bundled().optInt("build", 0);
            int fails = sp.getInt("fails", 0);
            if (ob <= bb || fails >= 2) { del(game); sp.edit().putInt("fails", 0).apply(); }
            else sp.edit().putInt("fails", fails + 1).apply();
        } catch (Exception e) { del(game); }
    }

    /** Serves a downloaded file if there is one, otherwise null so the bundled asset is used. */
    WebResourceResponse serve(String path) {
        if (!game.isDirectory()) return null;
        try {
            File root = game.getCanonicalFile();
            File f = new File(root, path).getCanonicalFile();
            if (!f.getPath().startsWith(root.getPath() + File.separator) || !f.isFile()) return null;
            return new WebResourceResponse(mime(path), path.endsWith(".html") || path.endsWith(".js") ? "UTF-8" : null, new FileInputStream(f));
        } catch (Exception e) { return null; }
    }

    @JavascriptInterface public void bootOk() { sp.edit().putInt("fails", 0).apply(); }

    @JavascriptInterface public void check() {
        if (busy) return;
        new Thread(() -> {
            try {
                JSONObject r = new JSONObject(new String(get(BASE + "manifest.json?t=" + System.currentTimeMillis()), "UTF-8"));
                remote = r;
                JSONObject cur = current();
                JSONObject o = new JSONObject();
                o.put("t", "info"); o.put("cur", cur.optInt("build")); o.put("build", r.optInt("build")); o.put("name", r.optString("name"));
                o.put("store", r.optInt("minNative", 1) > NATIVE); o.put("avail", r.optInt("build") > cur.optInt("build"));
                long size = 0; for (String k : plan(cur, bundled(), r)[0]) size += r.getJSONObject("files").getJSONObject(k).optLong("s");
                o.put("size", size);
                send(o);
            } catch (Exception e) { err(e); }
        }).start();
    }

    @JavascriptInterface public void start() {
        final JSONObject r = remote;
        if (busy || r == null || r.optInt("minNative", 1) > NATIVE) return;
        busy = true;
        new Thread(() -> {
            try {
                JSONObject cur = current();
                List<String>[] p = plan(cur, bundled(), r);
                JSONObject rf = r.getJSONObject("files");
                del(stage); stage.mkdirs();
                for (String k : p[1]) copy(new File(game, k), new File(stage, k));
                long total = 1, done = 0; int last = -1;
                for (String k : p[0]) total += rf.getJSONObject(k).optLong("s");
                for (String k : p[0]) {
                    String h = rf.getJSONObject(k).getString("h");
                    File out = new File(stage, k); out.getParentFile().mkdirs();
                    MessageDigest md = MessageDigest.getInstance("SHA-1");
                    HttpURLConnection c = open(BASE + enc(k) + "?v=" + h);
                    try (InputStream in = c.getInputStream(); OutputStream os = new FileOutputStream(out)) {
                        byte[] buf = new byte[65536]; int n;
                        while ((n = in.read(buf)) > 0) {
                            os.write(buf, 0, n); md.update(buf, 0, n); done += n;
                            int pc = (int) (done * 100 / total);
                            if (pc != last) { last = pc; JSONObject o = new JSONObject(); o.put("t", "prog"); o.put("p", Math.min(1.0, done / (double) total)); send(o); }
                        }
                    } finally { c.disconnect(); }
                    if (!hex(md.digest()).equals(h)) throw new Exception("bad file " + k);
                }
                write(new File(stage, "manifest.json"), r.toString().getBytes("UTF-8"));
                del(game);
                if (!stage.renameTo(game)) throw new Exception("rename failed");
                sp.edit().putInt("fails", 0).apply();
                JSONObject o = new JSONObject(); o.put("t", "done"); o.put("build", r.optInt("build")); send(o);
            } catch (Exception e) { del(stage); err(e); }
            finally { busy = false; }
        }).start();
    }

    @JavascriptInterface public void apply() {
        act.runOnUiThread(() -> web.loadUrl("https://appassets.androidplatform.net/index.html"));
    }

    // ---- helpers
    /** [0] files to download, [1] files to keep from the current update. Files equal to the bundled ones are skipped. */
    @SuppressWarnings("unchecked")
    private List<String>[] plan(JSONObject cur, JSONObject bun, JSONObject r) throws Exception {
        List<String> dl = new ArrayList<>(), keep = new ArrayList<>();
        JSONObject rf = r.getJSONObject("files"), bf = bun.optJSONObject("files"), cf = cur.optJSONObject("files");
        boolean curIsUpd = new File(game, "manifest.json").isFile();
        for (Iterator<String> it = rf.keys(); it.hasNext(); ) {
            String k = it.next(), h = rf.getJSONObject(k).getString("h");
            if (bf != null && bf.has(k) && h.equals(bf.getJSONObject(k).optString("h"))) continue;
            if (curIsUpd && cf != null && cf.has(k) && h.equals(cf.getJSONObject(k).optString("h")) && new File(game, k).isFile()) { keep.add(k); continue; }
            dl.add(k);
        }
        return new List[]{dl, keep};
    }

    private JSONObject bundled() throws Exception {
        try (InputStream in = act.getAssets().open("manifest.json")) { return new JSONObject(new String(readAll(in), "UTF-8")); }
    }

    private JSONObject current() throws Exception {
        File f = new File(game, "manifest.json");
        return f.isFile() ? readJson(f) : bundled();
    }

    private void send(JSONObject o) {
        final String js = "window.__upd&&window.__upd(" + o + ")";
        act.runOnUiThread(() -> web.evaluateJavascript(js, null));
    }

    private void err(Exception e) {
        try { JSONObject o = new JSONObject(); o.put("t", "err"); o.put("e", String.valueOf(e.getMessage())); send(o); } catch (Exception ignored) {}
    }

    private static HttpURLConnection open(String u) throws Exception {
        HttpURLConnection c = (HttpURLConnection) new URL(u).openConnection();
        c.setConnectTimeout(15000); c.setReadTimeout(30000); c.setUseCaches(false);
        if (c.getResponseCode() != 200) { c.disconnect(); throw new Exception("HTTP " + c.getResponseCode()); }
        return c;
    }

    private static byte[] get(String u) throws Exception {
        HttpURLConnection c = open(u);
        try (InputStream in = c.getInputStream()) { return readAll(in); } finally { c.disconnect(); }
    }

    private static String enc(String path) throws Exception {
        StringBuilder b = new StringBuilder();
        for (String s : path.split("/")) { if (b.length() > 0) b.append('/'); b.append(URLEncoder.encode(s, "UTF-8").replace("+", "%20")); }
        return b.toString();
    }

    private static byte[] readAll(InputStream in) throws Exception {
        ByteArrayOutputStream o = new ByteArrayOutputStream(); byte[] b = new byte[65536]; int n;
        while ((n = in.read(b)) > 0) o.write(b, 0, n);
        return o.toByteArray();
    }

    private static JSONObject readJson(File f) throws Exception {
        try (InputStream in = new FileInputStream(f)) { return new JSONObject(new String(readAll(in), "UTF-8")); }
    }

    private static void write(File f, byte[] b) throws Exception {
        f.getParentFile().mkdirs();
        try (OutputStream o = new FileOutputStream(f)) { o.write(b); }
    }

    private static void copy(File a, File b) throws Exception {
        b.getParentFile().mkdirs();
        try (InputStream in = new FileInputStream(a); OutputStream o = new FileOutputStream(b)) {
            byte[] buf = new byte[65536]; int n; while ((n = in.read(buf)) > 0) o.write(buf, 0, n);
        }
    }

    private static void del(File f) {
        if (f == null || !f.exists()) return;
        File[] l = f.listFiles();
        if (l != null) for (File c : l) del(c);
        f.delete();
    }

    private static String hex(byte[] d) {
        StringBuilder s = new StringBuilder(); for (byte x : d) s.append(String.format("%02x", x)); return s.toString();
    }

    private static String mime(String p) {
        String e = p.substring(p.lastIndexOf('.') + 1).toLowerCase();
        switch (e) {
            case "html": return "text/html";
            case "js": return "text/javascript";
            case "json": return "application/json";
            case "glb": return "model/gltf-binary";
            case "woff2": return "font/woff2";
            case "png": return "image/png";
            case "jpg": case "jpeg": return "image/jpeg";
            case "webp": return "image/webp";
            case "txt": return "text/plain";
            case "mp3": return "audio/mpeg";
            case "wav": return "audio/wav";
            default: return "application/octet-stream";
        }
    }
}

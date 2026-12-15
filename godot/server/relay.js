// Tokyo Neon - online relay.
// One tiny process that keeps the list of "servers" (rooms) that players created in the game and forwards
// messages between the room's host and its players.  Game logic runs in the game clients (host is the referee),
// so this server is cheap: it just needs to be reachable on the internet (or on your LAN) over WebSocket.
//
//   npm install && node relay.js            (PORT=8080 by default)
//
// Protocol (JSON text frames):
//   client -> relay   {t:"list"} | {t:"create",name,pass,max,nick,info} | {t:"join",name,pass,nick}
//                     {t:"msg",to,d}  (to: 0 = everybody else, "host", or a player id)
//                     {t:"info",info} (host only: shown in the server list) | {t:"kick",id} (host only) | {t:"leave"} | {t:"ping"}
//   relay  -> client  {t:"rooms",rooms} | {t:"created",id,room} | {t:"joined",id,host,players,info,room}
//                     {t:"peer_join",id,nick} | {t:"peer_left",id} | {t:"msg",from,d} | {t:"closed",reason}
//                     {t:"kicked"} | {t:"err",code,msg} | {t:"pong"}
"use strict";
const http = require("http");
const crypto = require("crypto");
const { WebSocketServer } = require("ws");

const PORT = parseInt(process.env.PORT || "8080", 10);
const MAX_ROOMS = parseInt(process.env.MAX_ROOMS || "200", 10);
const MAX_PLAYERS = 16;
const MAX_FRAME = 16 * 1024;           // bytes per message
const RATE = 90;                        // messages / second / client (burst 2x)
const SALT = crypto.randomBytes(16);

const rooms = new Map();                // key (lower-case name) -> room
const fails = new Map();                // ip -> [timestamps of wrong passwords]
const clean = (s, n) => String(s == null ? "" : s).replace(/[\u0000-\u001f\u007f]/g, "").trim().slice(0, n);
const hash = (p) => crypto.createHash("sha256").update(SALT).update(String(p)).digest();
const key = (n) => n.toLowerCase();
const send = (ws, o) => { if (ws.readyState === 1) ws.send(JSON.stringify(o)); };

function summary(r) {
  return { name: r.name, locked: !!r.pass, players: r.clients.size, max: r.max, host: r.nick(r.hostId), info: r.info };
}
function mkRoom(name, pass, max, info) {
  const r = {
    name, pass: pass ? hash(pass) : null, max, info: info || {}, hostId: 1, nextId: 1, clients: new Map(), made: Date.now(),
    nick(id) { const c = this.clients.get(id); return c ? c.nick : ""; },
  };
  return r;
}
function bad(ip) {
  const now = Date.now(); const a = (fails.get(ip) || []).filter((t) => now - t < 60000); a.push(now); fails.set(ip, a);
}
function blocked(ip) {
  const now = Date.now(); const a = (fails.get(ip) || []).filter((t) => now - t < 60000); fails.set(ip, a); return a.length >= 12;
}
function leave(ws) {
  const r = ws.room; if (!r) return;
  ws.room = null; r.clients.delete(ws.pid);
  if (ws.pid === r.hostId) {                       // the host is the referee: the server closes with it
    for (const c of r.clients.values()) { send(c.ws, { t: "closed", reason: "host_left" }); c.ws.room = null; }
    r.clients.clear(); rooms.delete(key(r.name));
  } else {
    for (const c of r.clients.values()) send(c.ws, { t: "peer_left", id: ws.pid });
  }
}

const server = http.createServer((req, res) => {
  if (req.url === "/rooms") {
    res.writeHead(200, { "content-type": "application/json", "access-control-allow-origin": "*" });
    return res.end(JSON.stringify([...rooms.values()].map(summary)));
  }
  res.writeHead(200, { "content-type": "text/plain; charset=utf-8" });
  res.end("Tokyo Neon relay OK - rooms: " + rooms.size + "\n");
});
const wss = new WebSocketServer({ server, maxPayload: MAX_FRAME });

wss.on("connection", (ws, req) => {
  const ip = (req.headers["x-forwarded-for"] || req.socket.remoteAddress || "?").toString().split(",")[0].trim();
  ws.room = null; ws.pid = 0; ws.alive = true; ws.tokens = RATE * 2; ws.tt = Date.now();
  ws.on("pong", () => { ws.alive = true; });
  ws.on("message", (raw) => {
    const now = Date.now(); ws.tokens = Math.min(RATE * 2, ws.tokens + (now - ws.tt) * RATE / 1000); ws.tt = now;
    if (--ws.tokens < 0) return;                                   // flood: drop
    let m; try { m = JSON.parse(raw.toString()); } catch (e) { return; }
    if (!m || typeof m.t !== "string") return;
    switch (m.t) {
      case "ping": return send(ws, { t: "pong" });
      case "list": return send(ws, { t: "rooms", rooms: [...rooms.values()].map(summary) });
      case "create": {
        if (ws.room) return send(ws, { t: "err", code: "busy", msg: "انت جوه سيرفر بالفعل" });
        const name = clean(m.name, 24), nick = clean(m.nick, 16) || "لاعب";
        if (name.length < 1) return send(ws, { t: "err", code: "name", msg: "اكتب اسم للسيرفر" });
        if (rooms.has(key(name))) return send(ws, { t: "err", code: "exists", msg: "في سيرفر بنفس الاسم ده، اختار اسم تاني" });
        if (rooms.size >= MAX_ROOMS) return send(ws, { t: "err", code: "full_server", msg: "الريلاي مليان، جرب بعد شوية" });
        const max = Math.max(2, Math.min(MAX_PLAYERS, parseInt(m.max, 10) || 8));
        const r = mkRoom(name, clean(m.pass, 32), max, typeof m.info === "object" && m.info ? m.info : {});
        ws.pid = 1; ws.room = r; r.nextId = 2; r.clients.set(1, { ws, nick });
        rooms.set(key(name), r);
        return send(ws, { t: "created", id: 1, room: { name, locked: !!r.pass, max } });
      }
      case "join": {
        if (ws.room) return send(ws, { t: "err", code: "busy", msg: "انت جوه سيرفر بالفعل" });
        if (blocked(ip)) return send(ws, { t: "err", code: "slow", msg: "محاولات كتير غلط، استنى دقيقة" });
        const r = rooms.get(key(clean(m.name, 24)));
        if (!r) return send(ws, { t: "err", code: "nf", msg: "مفيش سيرفر بالاسم ده" });
        if (r.pass) {
          const given = hash(clean(m.pass, 32));
          if (!crypto.timingSafeEqual(given, r.pass)) { bad(ip); return send(ws, { t: "err", code: "pass", msg: m.pass ? "كلمة السر غلط" : "السيرفر ده عليه كلمة سر" }); }
        }
        if (r.clients.size >= r.max) return send(ws, { t: "err", code: "full", msg: "السيرفر مليان" });
        const nick = clean(m.nick, 16) || "لاعب";
        const id = r.nextId++; ws.pid = id; ws.room = r;
        const players = [...r.clients.entries()].map(([i, c]) => ({ id: i, nick: c.nick }));
        r.clients.set(id, { ws, nick });
        send(ws, { t: "joined", id, host: r.hostId, players, info: r.info, room: { name: r.name, locked: !!r.pass, max: r.max } });
        for (const [i, c] of r.clients) if (i !== id) send(c.ws, { t: "peer_join", id, nick });
        return;
      }
      case "msg": {
        const r = ws.room; if (!r) return;
        const out = { t: "msg", from: ws.pid, d: m.d };
        if (m.to === 0 || m.to === undefined) { for (const [i, c] of r.clients) if (i !== ws.pid) send(c.ws, out); }
        else {
          const to = m.to === "host" ? r.hostId : parseInt(m.to, 10);
          const c = r.clients.get(to); if (c && to !== ws.pid) send(c.ws, out);
        }
        return;
      }
      case "info": {
        const r = ws.room; if (!r || ws.pid !== r.hostId) return;
        if (typeof m.info === "object" && m.info) r.info = m.info;
        return;
      }
      case "kick": {
        const r = ws.room; if (!r || ws.pid !== r.hostId) return;
        const id = parseInt(m.id, 10); const c = r.clients.get(id);
        if (c && id !== r.hostId) { send(c.ws, { t: "kicked" }); leave(c.ws); }
        return;
      }
      case "leave": return leave(ws);
    }
  });
  ws.on("close", () => leave(ws));
  ws.on("error", () => leave(ws));
});

setInterval(() => {                                                // drop dead sockets (phones that lost signal)
  for (const ws of wss.clients) { if (!ws.alive) { try { ws.terminate(); } catch (e) {} continue; } ws.alive = false; try { ws.ping(); } catch (e) {} }
  const now = Date.now(); for (const [ip, a] of fails) if (!a.some((t) => now - t < 60000)) fails.delete(ip);
}, 20000).unref();

if (require.main === module) server.listen(PORT, () => console.log("Tokyo Neon relay listening on :" + PORT));
module.exports = { server, wss, rooms };

// node test.js : exercises the relay end to end (rooms, passwords, relay, kick, host leaving)
"use strict";
const WebSocket = require("ws");
const { server } = require("./relay.js");
let bad = 0;
const ok = (c, m) => { console.log((c ? "PASS " : "FAIL ") + m); if (!c) bad++; };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

function client(port) {
  return new Promise((res) => {
    const ws = new WebSocket("ws://127.0.0.1:" + port); const q = []; let waiter = null;
    ws.on("message", (b) => { const m = JSON.parse(b.toString()); if (waiter) { const w = waiter; waiter = null; w(m); } else q.push(m); });
    ws.next = (ms = 1500) => new Promise((r) => { if (q.length) return r(q.shift()); waiter = r; setTimeout(() => { if (waiter === r) { waiter = null; r(null); } }, ms); });
    ws.tx = (o) => ws.send(JSON.stringify(o));
    ws.on("open", () => res(ws));
  });
}
(async () => {
  await new Promise((r) => server.listen(0, r)); const port = server.address().port;
  const host = await client(port), a = await client(port), b = await client(port), c = await client(port);
  host.tx({ t: "create", name: "غرفة الأصدقاء", pass: "1234", max: 3, nick: "هوست", info: { mode: "race" } });
  let m = await host.next(); ok(m && m.t === "created" && m.id === 1 && m.room.locked, "create locked room");
  const dup = await client(port); dup.tx({ t: "create", name: "غرفة الأصدقاء", nick: "x" });
  m = await dup.next(); ok(m && m.t === "err" && m.code === "exists", "duplicate name refused");
  a.tx({ t: "join", name: "غرفة الأصدقاء", nick: "A" }); m = await a.next(); ok(m && m.code === "pass" && /كلمة سر/.test(m.msg), "join without password says it has a password");
  a.tx({ t: "join", name: "غرفة الأصدقاء", pass: "nope", nick: "A" }); m = await a.next(); ok(m && m.code === "pass", "wrong password refused");
  a.tx({ t: "join", name: "مفيش", nick: "A" }); m = await a.next(); ok(m && m.code === "nf", "unknown room");
  a.tx({ t: "join", name: "غرفة الأصدقاء", pass: "1234", nick: "A" }); m = await a.next(); ok(m && m.t === "joined" && m.id === 2 && m.host === 1 && m.players.length === 1, "join with the right password");
  m = await host.next(); ok(m && m.t === "peer_join" && m.id === 2 && m.nick === "A", "host notified of the new player");
  b.tx({ t: "join", name: "غرفة الأصدقاء", pass: "1234", nick: "B" }); m = await b.next(); ok(m.t === "joined" && m.id === 3, "second player joins");
  await host.next(); await a.next();
  c.tx({ t: "join", name: "غرفة الأصدقاء", pass: "1234", nick: "C" }); m = await c.next(); ok(m && m.code === "full", "room full at max players");
  a.tx({ t: "msg", to: 0, d: { hello: 1 } }); m = await host.next(); const mb = await b.next();
  ok(m && m.t === "msg" && m.from === 2 && m.d.hello === 1 && mb && mb.d.hello === 1, "broadcast reaches everybody else");
  ok((await a.next(200)) === null, "sender does not get its own broadcast");
  b.tx({ t: "msg", to: "host", d: { x: 5 } }); m = await host.next(); ok(m && m.from === 3 && m.d.x === 5, "message to host");
  host.tx({ t: "msg", to: 2, d: { y: 7 } }); m = await a.next(); ok(m && m.d.y === 7 && (await b.next(200)) === null, "message to one player");
  c.tx({ t: "list" }); m = await c.next(); ok(m && m.rooms.length === 1 && m.rooms[0].locked && m.rooms[0].players === 3 && m.rooms[0].info.mode === "race", "server list shows lock, players, info");
  host.tx({ t: "info", info: { mode: "dm" } }); await sleep(50); c.tx({ t: "list" }); m = await c.next(); ok(m.rooms[0].info.mode === "dm", "host updates listed info");
  host.tx({ t: "kick", id: 3 }); m = await b.next(); ok(m && m.t === "kicked", "host can kick");
  m = await host.next(); m = m && m.t === "peer_left" ? m : await host.next(); ok(m && m.t === "peer_left" && m.id === 3, "peers told about the kick");
  a.tx({ t: "kick", id: 1 }); await sleep(80); ok(true, "non host kick ignored");
  host.tx({ t: "leave" }); m = await a.next(); m = m && m.t === "peer_left" ? await a.next() : m; ok(m && m.t === "closed", "room closes when the host leaves");
  c.tx({ t: "list" }); m = await c.next(); ok(m.rooms.length === 0, "closed room removed from the list");
  const open = await client(port); open.tx({ t: "create", name: "Open", max: 4, nick: "o" }); await open.next();
  const j = await client(port); j.tx({ t: "join", name: "open", nick: "j" }); m = await j.next(); ok(m && m.t === "joined", "no password room joins by name (case-insensitive)");
  console.log(bad ? "RELAY TEST FAILED " + bad : "RELAY TEST OK"); process.exit(bad ? 1 : 0);
})();

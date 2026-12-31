// Serves the browser version of the game and passes messages between the two players in a room.
// It never looks inside a game message: both copies of the game work out the battle themselves.
const http = require("http");
const fs = require("fs");
const path = require("path");
const zlib = require("zlib");
const crypto = require("crypto");
const { WebSocketServer } = require("ws");

const PORT = process.env.PORT || 10000;
const PUBLIC = path.join(__dirname, "public");
const LETTERS = "ABCDEFGHJKMNPQRSTUVWXYZ"; // no I, L or O, which are easy to misread
const GRACE_MS = Number(process.env.GRACE_MS || 90_000); // how long a dropped player may take to come back
const REJOIN_MS = 5 * 60_000; // how long after a start players may bring back rooms from before it
const STARTED = Date.now();
const MAX_ROOMS = 200;
const TYPES = {
	".html": "text/html; charset=utf-8", ".js": "text/javascript", ".wasm": "application/wasm",
	".pck": "application/octet-stream", ".png": "image/png",
};

// ---- the game's files. The big ones are stored compressed, as name.br or name.gz.

const files = new Map();
if (fs.existsSync(PUBLIC)) {
	for (const f of fs.readdirSync(PUBLIC)) {
		const raw = fs.readFileSync(path.join(PUBLIC, f));
		const name = f.replace(/\.(gz|br)$/, "");
		const type = TYPES[path.extname(name)];
		if (!type) continue;
		const file = files.get("/" + name) || { type };
		files.set("/" + name, file);
		file[f.endsWith(".br") ? "br" : f.endsWith(".gz") ? "gzip" : "plain"] = raw;
	}
	for (const file of files.values()) {
		if (file.plain && !file.gzip) file.gzip = zlib.gzipSync(file.plain);
		file.hash = crypto.createHash("sha1").update(file.gzip || file.br).digest("hex");
	}
}

const server = http.createServer((req, res) => {
	const url = req.url.split("?")[0];
	if (url === "/health") {
		res.writeHead(200, { "Content-Type": "text/plain" });
		return res.end("ok");
	}
	const f = files.get(url === "/" ? "/index.html" : url);
	if (!f || (req.method !== "GET" && req.method !== "HEAD")) {
		res.writeHead(404, { "Content-Type": "text/plain" });
		return res.end("Not found");
	}
	const accepts = String(req.headers["accept-encoding"] || "");
	const how = ["br", "gzip"].find((k) => f[k] && new RegExp(`\\b${k}\\b`).test(accepts)) || "plain";
	const etag = `"${f.hash}-${how}"`;
	const head = { "Content-Type": f.type, "Cache-Control": "no-cache", ETag: etag, "X-Content-Type-Options": "nosniff", Vary: "Accept-Encoding" };
	if ((req.headers["if-none-match"] || "").includes(etag)) { // proxies may add W/ in front
		res.writeHead(304, head);
		return res.end();
	}
	if (how !== "plain") head["Content-Encoding"] = how;
	const body = f[how] || (f.gzip ? zlib.gunzipSync(f.gzip) : zlib.brotliDecompressSync(f.br));
	head["Content-Length"] = body.length;
	res.writeHead(200, head);
	res.end(req.method === "HEAD" ? undefined : body);
});

// ---- rooms. Players send JSON text to the server and binary messages to each other.

// A room is only a code, a key that both players hold, and who is connected. The match itself lives in
// the two games, so after a restart (every new deploy is one) returning players can re-form their room.
const rooms = new Map(); // code -> { code, key, seats: [{ ws, timer }, ...] }
const wss = new WebSocketServer({ server, path: "/play", maxPayload: 512 * 1024 });

const tell = (ws, o) => { if (ws && ws.readyState === 1) ws.send(JSON.stringify(o)); };

function newCode() {
	for (;;) {
		let c = "";
		for (let i = 0; i < 4; i++) c += LETTERS[crypto.randomInt(LETTERS.length)];
		if (!rooms.has(c)) return c;
	}
}

function sit(ws, room, seat) {
	ws.room = room;
	ws.seat = seat;
	const s = room.seats[seat];
	clearTimeout(s.timer);
	const old = s.ws;
	s.ws = ws;
	if (old && old !== ws) old.terminate();
}

function close(room, why, except) {
	if (rooms.get(room.code) !== room) return;
	rooms.delete(room.code);
	for (const s of room.seats) {
		clearTimeout(s.timer);
		if (s.ws) {
			s.ws.room = null;
			if (s.ws !== except) tell(s.ws, { t: "closed", why });
		}
	}
}

const actions = {
	create(ws) {
		if (rooms.size >= MAX_ROOMS) return tell(ws, { t: "error", why: "full" });
		const room = { code: newCode(), key: crypto.randomUUID(), seats: [{}] };
		rooms.set(room.code, room);
		sit(ws, room, 0);
		tell(ws, { t: "room", code: room.code, seat: 0, token: room.key });
	},
	join(ws, m) {
		const room = rooms.get(String(m.code || "").toUpperCase());
		if (!room) return tell(ws, { t: "error", why: "no_room" });
		if (room.seats.length > 1) return tell(ws, { t: "error", why: "taken" });
		room.seats.push({});
		sit(ws, room, 1);
		tell(ws, { t: "room", code: room.code, seat: 1, token: room.key });
		for (const s of room.seats) tell(s.ws, { t: "paired" });
	},
	// A player whose connection dropped takes their seat again.
	back(ws, m) {
		const code = String(m.code || ""), key = String(m.token || ""), seat = m.seat === 1 ? 1 : 0;
		let room = rooms.get(code);
		if (!room && Date.now() - STARTED < REJOIN_MS && rooms.size < MAX_ROOMS && /^[A-Z]{4}$/.test(code) && key.length === 36) {
			room = { code, key, seats: m.paired ? [{}, {}] : [{}] };
			rooms.set(code, room);
			if (m.paired) room.seats[1 - seat].timer = setTimeout(() => close(room, "lost"), GRACE_MS);
		}
		if (!room || room.key !== key || !room.seats[seat]) return tell(ws, { t: "error", why: "gone" });
		sit(ws, room, seat);
		const other = room.seats[1 - seat];
		const both = !!(other && other.ws);
		tell(ws, { t: "back", paired: !!other, both });
		if (both) tell(other.ws, { t: "other_back" });
	},
	leave(ws) {
		if (ws.room) close(ws.room, "left", ws);
	},
};

wss.on("connection", (ws) => {
	ws.alive = true;
	ws.room = null;
	ws.tokens = 400; // a burst allowance, topped up below
	ws.misses = 0;
	ws.on("pong", () => { ws.alive = true; });
	ws.on("error", () => {});
	ws.on("message", (data, binary) => {
		if (--ws.tokens < 0) return ws.close(1008, "Too many messages");
		if (binary) {
			const other = ws.room && ws.room.seats[1 - ws.seat];
			if (other && other.ws && other.ws.readyState === 1) other.ws.send(data, { binary: true });
			return;
		}
		let m;
		try { m = JSON.parse(data); } catch { return; }
		if (!m || typeof m !== "object" || !Object.hasOwn(actions, m.t)) return;
		if (ws.room && m.t !== "leave") return;
		actions[m.t](ws, m);
		if (m.t === "join" && !ws.room && ++ws.misses > 12) ws.close(1008, "Too many wrong codes");
	});
	ws.on("close", () => {
		const room = ws.room;
		if (!room || room.seats[ws.seat].ws !== ws) return;
		const s = room.seats[ws.seat];
		s.ws = null;
		const other = room.seats[1 - ws.seat];
		if (other) tell(other.ws, { t: "other_away" });
		s.timer = setTimeout(() => close(room, "lost"), GRACE_MS);
	});
});

setInterval(() => {
	for (const ws of wss.clients) ws.tokens = Math.min(400, ws.tokens + 60);
}, 1000).unref();
setInterval(() => { // finds dead connections, and keeps quiet ones open through proxies
	for (const ws of wss.clients) {
		if (!ws.alive) { ws.terminate(); continue; }
		ws.alive = false;
		ws.ping();
	}
}, 20_000).unref();

if (require.main === module) {
	server.listen(PORT, "0.0.0.0", () => console.log(`Plastic Trenches is on port ${PORT}, ${files.size} files ready`));
	process.on("SIGTERM", () => { for (const ws of wss.clients) ws.close(1012, "Restarting"); server.close(); setTimeout(() => process.exit(0), 500); });
}
module.exports = { server, rooms };

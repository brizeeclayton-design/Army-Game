process.env.GRACE_MS = "300";
const test = require("node:test");
const assert = require("node:assert");
const WebSocket = require("ws");
const { server, rooms } = require("./server.js");
let url;
test.before(() => new Promise((r) => server.listen(0, () => { url = `ws://127.0.0.1:${server.address().port}/play`; r(); })));
test.after(() => { server.close(); setTimeout(() => process.exit(), 50); });
function player() {
	const ws = new WebSocket(url), box = [], waits = [];
	ws.on("message", (d, bin) => { const m = bin ? d : JSON.parse(d); waits.length ? waits.shift()(m) : box.push(m); });
	ws.next = () => box.length ? Promise.resolve(box.shift()) : new Promise((r, j) => { waits.push(r); setTimeout(() => j(new Error("nothing came")), 1500).unref(); });
	ws.say = (o) => ws.send(Buffer.isBuffer(o) ? o : JSON.stringify(o));
	return new Promise((r) => ws.on("open", () => r(ws)));
}
async function pair() {
	const a = await player(), b = await player();
	a.say({ t: "create" });
	const ra = await a.next();
	b.say({ t: "join", code: ra.code.toLowerCase() });
	const rb = await b.next();
	assert.equal((await a.next()).t, "paired");
	assert.equal((await b.next()).t, "paired");
	return { a, b, ra, rb };
}
test("two players pair up and messages pass both ways", async () => {
	const { a, b, rb } = await pair();
	assert.equal(rb.seat, 1);
	a.say(Buffer.from([1, 2, 3]));
	assert.deepEqual([...(await b.next())], [1, 2, 3]);
	b.say(Buffer.from([9]));
	assert.deepEqual([...(await a.next())], [9]);
	a.say({ t: "leave" });
	assert.deepEqual(await b.next(), { t: "closed", why: "left" });
	assert.equal(rooms.size, 0);
});
test("wrong codes and full rooms are refused", async () => {
	const { a, ra } = await pair(), c = await player();
	c.say({ t: "join", code: "ZZZZZ" });
	assert.equal((await c.next()).why, "no_room");
	c.say({ t: "join", code: ra.code });
	assert.equal((await c.next()).why, "taken");
	c.say({ t: "back", code: ra.code, token: "guess" });
	assert.equal((await c.next()).why, "gone");
	c.say({ t: "toString" });
	a.say({ t: "leave" });
});
test("a dropped player can come back", async () => {
	const { a, b, rb } = await pair();
	b.terminate();
	assert.equal((await a.next()).t, "other_away");
	const b2 = await player();
	b2.say({ t: "back", code: rb.code, token: rb.token, seat: 1, paired: true });
	assert.deepEqual(await b2.next(), { t: "back", paired: true, both: true });
	assert.equal((await a.next()).t, "other_back");
	b2.say(Buffer.from([5]));
	assert.deepEqual([...(await a.next())], [5]);
	a.say({ t: "leave" });
});
test("players re-form their room after a server restart", async () => {
	const { a, b, ra, rb } = await pair();
	rooms.clear(); // what a restart does
	a.terminate(); b.terminate();
	const a2 = await player(), b2 = await player(), c = await player();
	a2.say({ t: "back", code: ra.code, token: ra.token, seat: 0, paired: true });
	assert.deepEqual(await a2.next(), { t: "back", paired: true, both: false });
	c.say({ t: "back", code: ra.code, token: "x".repeat(36), seat: 1, paired: true });
	assert.equal((await c.next()).why, "gone");
	b2.say({ t: "back", code: rb.code, token: rb.token, seat: 1, paired: true });
	assert.deepEqual(await b2.next(), { t: "back", paired: true, both: true });
	assert.equal((await a2.next()).t, "other_back");
	b2.say(Buffer.from([7]));
	assert.deepEqual([...(await a2.next())], [7]);
	a2.say({ t: "leave" });
	assert.deepEqual(await b2.next(), { t: "closed", why: "left" });
});
test("a player who never returns ends the room", async () => {
	const { a, b } = await pair();
	b.terminate();
	assert.equal((await a.next()).t, "other_away");
	assert.deepEqual(await a.next(), { t: "closed", why: "lost" });
	assert.equal(rooms.size, 0);
});

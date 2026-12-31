class_name Online
extends Node
## Two copies of the game playing one match. Player 1 (Green) opens the room and runs the clock.
## Both copies fight the same battle from the same seed and plans, so only plans, commands and
## clock ticks travel. That needs both copies to do the same arithmetic, hence the check in _hello.

const VERSION := 2                    ## raise this whenever the rules, map or messages change
const SAVE := "user://settings.cfg"
var g: Game
var net: Net
var on := false                       ## a match is being played online
var me := 0
var deals := 0                        ## rounds dealt since the players met
var mine := {}                        ## steps this player has finished
var theirs := {}                      ## steps the other player has finished, with what they sent
var step := ""
var then := Callable()
var feed: Array = []                  ## host: not yet sent. guest: not yet played. ints are ticks, arrays are commands
var flush := 0.0
var ticks := 0
var quiet := 0.0
var drifted := false
var starved := false

func _ready() -> void:
	g = get_parent()
	net = Net.new()
	add_child(net)
	net.in_room.connect(_room)
	net.paired.connect(_paired)
	net.got.connect(_got)
	net.status.connect(_status)
	net.ended.connect(_over)
static func web() -> bool: return OS.has_feature("web")
static func server() -> String:
	if web():
		return str(JavaScriptBridge.eval("location.origin", true))
	var f := ConfigFile.new()
	f.load(SAVE)
	return str(f.get_value("online", "server", Net.DEFAULT_SERVER))
static func invited() -> String: # someone opened an invite link, …/?room=ABCD
	if not web():
		return ""
	var c := str(JavaScriptBridge.eval("(new URLSearchParams(location.search).get('room')||'').slice(0,8)", true))
	if c:
		JavaScriptBridge.eval("history.replaceState(null,'',location.pathname)", true)
	return c
func stop() -> void:
	on = false
	net.leave()
	feed.clear()
	g.lasting = ""

# ---------------------------------------------------------------- finding each other

func menu() -> void:
	g._wipe()
	var c := Look.col(12)
	c.custom_minimum_size.x = 420
	c.add_child(Look.label("Play online", 52, Look.INK, Look.stencil))
	c.add_child(Look.label("One player creates a room and sends the code to the other. You each plan on your own screen, then watch the same battle.", 19, Look.INK, null, true))
	var where: LineEdit = null
	if not web():
		c.add_child(Look.label("Server address", 18, Look.DIM))
		where = Look.entry(server(), "https://…")
		c.add_child(where)
	var addr := func() -> String:
		if where:
			var f := ConfigFile.new()
			f.load(SAVE)
			f.set_value("online", "server", where.text.strip_edges())
			f.save(SAVE)
			return where.text
		return server()
	var ready := func() -> bool:
		if where and where.text.strip_edges() == "":
			g.say("Type the server address first.")
			return false
		return true
	c.add_child(g._gap(2))
	c.add_child(Look.primary("Create a room", func() -> void:
		if ready.call():
			net.create(addr.call())
			_wait_panel("Opening a room", "The server may need up to a minute to wake up.")))
	c.add_child(g._gap(2))
	c.add_child(Look.label("Have a code from a friend?", 18, Look.DIM))
	var r := Look.row(8)
	var box := Look.entry("", "Code")
	box.max_length = 4
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(box)
	var go := func() -> void:
		if box.text.strip_edges().length() < 4:
			g.say("The code has four letters.")
		elif ready.call():
			join(box.text, addr.call())
	box.text_submitted.connect(func(_t: String) -> void: go.call())
	r.add_child(Look.button("Join", go, 21))
	c.add_child(r)
	c.add_child(g._gap(4))
	c.add_child(Look.button("Back", g._title, 19))
	g._pin(Look.panel(c, 26, Look.PANEL, .9), Control.PRESET_CENTER_RIGHT, 56)
func join(code: String, at: String) -> void:
	net.join(at, code)
	_wait_panel("Joining room %s" % code.to_upper(), "The server may need up to a minute to wake up.")
func _wait_panel(head: String, sub: String) -> void:
	g._wipe()
	var c := Look.col(12)
	c.custom_minimum_size.x = 420
	c.add_child(Look.label(head, 40, Look.INK, Look.stencil, true))
	c.add_child(Look.label(sub, 20, Look.INK, null, true))
	c.add_child(Look.button("Cancel", g._title, 19))
	g._pin(Look.panel(c, 26, Look.PANEL, .9), Control.PRESET_CENTER_RIGHT, 56)
func _room(code: String) -> void:
	if net.seat == 1:
		return
	g._wipe()
	var c := Look.col(10)
	c.custom_minimum_size.x = 420
	c.add_child(Look.label("Your room code", 24, Look.INK, Look.bold))
	c.add_child(Look.label(code, 104, Look.GOLD, Look.stencil))
	c.add_child(Look.label("Send it to your friend. The match starts as soon as they join.", 20, Look.INK, null, true))
	c.add_child(Look.label("%s, powers from above %s. To change that, cancel and pick again on the title screen." % ["One round" if g.rounds == 1 else "Best of %d" % g.rounds, "on" if g.powers_on else "off"], 17, Look.DIM, null, true))
	c.add_child(g._gap(4))
	var copy := func() -> void:
		DisplayServer.clipboard_set("%s/?room=%s" % [server(), code] if web() else code)
		g.say("Copied. Paste it to your friend.")
	c.add_child(Look.primary("Copy invite link" if web() else "Copy the code", copy))
	c.add_child(Look.button("Cancel", g._title, 19))
	g._pin(Look.panel(c, 26, Look.PANEL, .9), Control.PRESET_CENTER_RIGHT, 56)
func _paired() -> void:
	me = net.seat
	deals = 0
	mine.clear()
	theirs.clear()
	step = ""
	drifted = false
	_wait_panel("Your friend is here", "Setting up the table.")
	net.send({k = "hello", v = VERSION, kind = _kind(), rounds = g.rounds, powers = g.powers_on})
static func _kind() -> String: return "web" if web() else OS.get_name()
func _hello(m: Dictionary) -> void:
	if m.get("v") != VERSION:
		_quit_with("You two have different versions of the game. Both get the latest one, or both play from the link.")
	elif m.get("kind") != _kind(): # different maths libraries could slowly pull the two battles apart
		_quit_with("One of you is in a browser and the other isn't. Both play from the link, or both use the PC version.")
	else:
		on = true
		g.vs_ai = false
		if me == 1:
			g.rounds = clampi(int(m.get("rounds", 3)), 1, 5)
			g.powers_on = bool(m.get("powers", true))
		else:
			g._start(false)
func _quit_with(text: String) -> void:
	await get_tree().create_timer(.6).timeout # lets the other side hear the hello and say the same
	if net.live:
		_over(text)
func _over(text: String) -> void:
	g._title()
	g.say(text)
	g.toast_t = 9.0
func _status(text: String) -> void:
	g.lasting = text

# ---------------------------------------------------------------- keeping in step

## Host only: tells the other player which round to set up.
func deal(seed_n: int, cash: int, n: int) -> void:
	net.send({k = "round", seed = seed_n, cash = cash, n = n})
	dealt()
func dealt() -> void:
	deals += 1
	step = ""
	feed.clear()
	ticks = 0
## Marks a step as done here and goes on once the other player has done it too.
func sync(name_: String, data: Variant, f: Callable, note := "") -> void:
	step = "%d %s" % [deals, name_]
	then = f
	mine[step] = true
	net.send({k = "step", n = step, d = data})
	if note and not theirs.has(step):
		_hold(note)
	_check()
func _check() -> void:
	if step and mine.has(step) and theirs.has(step):
		var d: Variant = theirs[step]
		step = ""
		then.call(d)
func _hold(note: String) -> void:
	g.state = "wait"
	g._wipe()
	g.rig.dock = 0.0
	var c := Look.col(4)
	c.add_child(Look.label("Waiting for the %s player" % Defs.SIDES[1 - me].short, 28, Defs.SIDES[1 - me].ui, Look.stencil))
	c.add_child(Look.label(note, 19, Look.INK))
	g._pin(Look.panel(c, 20), Control.PRESET_CENTER_BOTTOM, 40)
func _got(m: Dictionary) -> void:
	if not on:
		if m.get("k") == "hello":
			_hello(m)
		return
	match m.get("k"):
		"round":
			if me == 1 and m.get("seed") is int and m.get("cash") is int and m.get("n") is int:
				g.round_n = m.n
				if m.n == 1:
					g.wins = [0, 0]
				dealt()
				g._deal(m.seed, clampi(m.cash, 100, 5000))
		"step":
			if m.get("n") is String and theirs.size() < 500:
				theirs[m.n] = m.get("d")
				if step != m.n and m.n.ends_with("plan"):
					g.say("The %s player has finished planning." % Defs.SIDES[1 - me].short)
				_check()
		"stream":
			if me == 1 and m.get("i") is Array:
				feed.append_array(m.i)
				quiet = 0.0
		"ask":
			if me == 0 and g.state == "battle":
				_command(m.get("c"), 1)

## Takes the other player's plan. A plan this copy can't use ends the match rather than breaking it.
func take(d: Variant) -> bool:
	var a := Army.unpack(1 - me, g.armies[1 - me].budget, d)
	if a == null:
		_over("The other player's plan didn't arrive properly, so the match had to stop.")
		return false
	g.armies[1 - me] = a
	return true

# ---------------------------------------------------------------- the battle

func ask(c: Array) -> void: # ["power", key, x, y] or ["speed", v]
	if me == 0:
		_command(c, 0)
	else:
		net.send({k = "ask", c = c})
func _command(c: Variant, who: int) -> void: # host: checks an order, applies it and passes it on
	if not c is Array or c.is_empty() or g.sim == null or g.sim.over:
		return
	if c[0] == "speed" and c.size() == 2 and c[1] is float and Game.SPEEDS.has(c[1]):
		_apply(["speed", c[1]])
	elif c[0] == "power" and c.size() == 4 and g.powers_on and c[1] is String and Defs.POWERS.has(c[1]) and c[2] is float and c[3] is float and is_finite(c[2]) and is_finite(c[3]):
		_apply(["power", who, c[1], c[2], c[3]])
func _apply(c: Array) -> void:
	_do(c)
	feed.append(c)
	flush = 0.0
func _do(c: Array) -> void:
	match c[0]:
		"speed":
			g._show_speed(c[1])
		"power":
			g.sim.power(c[1], c[2], Vector2(c[3], c[4]))
		"sum":
			if c[1] != _sum() and not drifted:
				drifted = true
				push_warning("The two battles have drifted apart at tick %d" % ticks)
		"over":
			g.sim.over = c[1]
func _sum() -> int:
	var a := PackedFloat32Array()
	for s in 2:
		for u: BattleSim.Unit in g.sim.by_side[s]:
			a.append_array([u.id, u.p.x, u.p.y, u.hp, u.morale])
	return hash(a)
## Runs the shared battle for one frame. Returns how much battle time to show.
func run(dt: float) -> float:
	return _host(dt) if me == 0 else _guest(dt)
func _host(dt: float) -> float:
	g.owed += dt * g.speed
	var n := 0
	while g.owed >= Defs.TICK and n < 16 and not g.sim.over:
		g.owed -= Defs.TICK
		n += 1
		_tick()
		if feed and feed[-1] is int:
			feed[-1] += 1
		else:
			feed.append(1)
		if ticks % 50 == 0:
			feed.append(["sum", _sum()])
	g.owed = minf(g.owed, .5)
	if g.sim.over:
		feed.append(["over", g.sim.over])
		flush = 0.0
	flush -= dt
	if flush <= 0.0:
		flush = .1
		if feed:
			net.send({k = "stream", i = feed.duplicate()})
			feed.clear()
	return dt * g.speed
func _guest(dt: float) -> float:
	var left := 0
	for i in feed:
		if i is int:
			left += i
	quiet += dt
	var hush := quiet > 2.5 and g.speed > 0.0 and g.lasting == ""
	if hush != starved:
		starved = hush
		g.say("Waiting for the other player's game." if hush else "")
		g.toast_t = 60.0 if hush else .1
	# Stay a moment behind the host for smoothness, and hurry if a pause in the line left us further back.
	var want := g.speed * 1.5
	var rate := maxf(g.speed, 1.0) * (1.0 + clampf((left - want) / (want * 3.0 + 6.0), 0.0, 6.0)) if left else 0.0
	g.owed += dt * rate
	var n := 0
	while feed and not g.sim.over:
		if not feed[0] is int:
			var c: Variant = feed.pop_front()
			if c is Array and c.size() > 1:
				_do(c)
		elif g.owed >= Defs.TICK and n < 40:
			g.owed -= Defs.TICK
			n += 1
			_tick()
			feed[0] -= 1
			if feed[0] < 1:
				feed.pop_front()
		else:
			break
	g.owed = minf(g.owed, Defs.TICK)
	return dt * (rate if left else 0.0)
func _tick() -> void:
	ticks += 1
	g._tick()

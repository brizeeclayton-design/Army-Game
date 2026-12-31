extends SceneTree
## One player of an online match, on autopilot. Start the server, then run this twice:
## godot --path . -s tests/online.gd -- host ws://127.0.0.1:10000 /tmp/code
## godot --path . -s tests/online.gd -- guest ws://127.0.0.1:10000 /tmp/code
## Both print the same "SAME" lines if the two copies fought the same battle.
var g: Game
var args := OS.get_cmdline_user_args()
var who := args[0]
var bad := 0
func _init() -> void: _go.call_deferred()
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("FAIL ", who, " ", what)
func until(f: Callable, what: String, secs := 60.0) -> bool:
	var t := Time.get_ticks_msec()
	while not f.call():
		if Time.get_ticks_msec() - t > secs * 1000:
			ok(false, "timed out: %s, in state %s" % [what, g.state])
			return false
		await process_frame
	return true
func find(n: Node, text: String) -> Button:
	if n is Button and n.is_visible_in_tree() and n.text == text and not n.disabled:
		return n
	for c in n.get_children():
		if not c.is_queued_for_deletion():
			var b := find(c, text)
			if b:
				return b
	return null
func press(text: String) -> void:
	if await until(func() -> bool: return find(g.root, text) != null, "button " + text):
		find(g.root, text).pressed.emit()
	await process_frame
func _go() -> void:
	RenderingServer.render_loop_enabled = false
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	g.rng.seed = 7 if who == "host" else 1234
	await process_frame
	g.rounds = 3
	if who == "host":
		g.link.net.create(args[1])
		await until(func() -> bool: return g.link.net.code != "", "room")
		FileAccess.open(args[2], FileAccess.WRITE).store_string(g.link.net.code)
	else:
		await until(func() -> bool: return FileAccess.file_exists(args[2]), "code file")
		await create_timer(.3).timeout
		g.link.join(FileAccess.get_file_as_string(args[2]), args[1])
	for r in 2:
		if not await until(func() -> bool: return g.state == "brief", "briefing"):
			break
		ok(g.round_n == r + 1, "round number")
		await _round(r)
	print("DONE ", who, " failed ", bad)
	await create_timer(1.0).timeout
	if who == "host":
		g._title() # leaving tells the other player
	else:
		await until(func() -> bool: return g.state == "title", "sent home when the host leaves", 10)
		ok(g.tip.text == Net.WHY.left, "told why: " + g.tip.text)
	await create_timer(.5).timeout
	print("END ", who, " failed ", bad)
	quit()
func _round(r: int) -> void:
	await press("Start")
	ok(g.state == "shop" and g.side == g.link.me, "own shop")
	g._hire("scout", 2)
	await press("Recruit for me")
	await press("Set up")
	var a: Army = g.armies[g.link.me]
	Computer.build(g.map, a, g.rng)
	g._place_rest()
	Computer.give_plan(g.map, a, g.rng)
	ok(g.armies[1 - g.link.me].units.is_empty(), "can't see the other army")
	if who == "guest":
		await create_timer(1.0).timeout
	await press("Ready")
	if g.state == "setup":
		await press("Ready")
	await until(func() -> bool: return g.state in ["report", "muster"] or g.state == "wait" and g.link.step.ends_with("orders"), "night")
	if g.state == "report":
		await press("Ready" if find(g.root, "Ready") else "To battle")
	await until(func() -> bool: return g.state == "muster", "muster")
	await press("Fight")
	await until(func() -> bool: return g.state == "battle", "battle")
	await create_timer(1.0).timeout
	if who == "guest":
		g._set_speed(8.0)
	await until(func() -> bool: return g.speed == 8.0, "shared speed")
	await until(func() -> bool: return g.sim.t > 15.0, "15 seconds")
	g.link.ask(["power", "smoke", 2.0 + g.link.me, 1.0])
	await until(func() -> bool: return g.sim.smokes.any(func(k: Dictionary) -> bool: return k.p.x == 2.0 + g.link.me) or g.sim.over, "own smoke lands", 15)
	if (who == "guest") == (r == 0):
		g.link.net.ws.close() # drop the line mid-battle
	await until(func() -> bool: return g.state == "over", "battle ends")
	ok(not g.link.drifted, "battles stayed the same")
	print("SAME round %d: %s kills %s ticks %d sum %d" % [r + 1, g.sim.over, g.sim.kills, g.link.ticks, g.link._sum()])
	await press("Next round" if g.wins.max() < 2 else "Play again")

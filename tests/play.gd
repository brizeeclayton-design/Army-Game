extends SceneTree
## Plays a whole round through the real interface with synthetic mouse input. Run with --fixed-fps 60.
## Drawing is off except just before each picture; that switch must go if the game ever uses GPU particles.
var g: Game
var out := "/tmp/p"
var shots := {}
var checks := 0
var bad := 0
func _init() -> void:
	_go.call_deferred()
func wait(n := 3) -> void:
	for i in n:
		await process_frame
func shot(n: String) -> void:
	if OS.get_cmdline_user_args().has("fast"):
		return
	RenderingServer.render_loop_enabled = true
	await wait(3)
	root.get_texture().get_image().save_png("%s_%s.png" % [out, n])
	RenderingServer.render_loop_enabled = false
func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		bad += 1
		print("FAIL ", what)
func find(n: Node, text: String) -> Button:
	if n is Button and n.is_visible_in_tree() and not n.is_queued_for_deletion():
		if n.text == text:
			return n
		for l in n.find_children("*", "Label", true, false):
			if l.text == text:
				return n
	for c in n.get_children():
		if not c.is_queued_for_deletion():
			var b := find(c, text)
			if b:
				return b
	return null
func press(text: String) -> void:
	var b := find(g.root, text)
	ok(b != null and not b.disabled, "button " + text)
	if b and not b.disabled:
		if b.toggle_mode:
			b.button_pressed = not b.button_pressed
		b.pressed.emit()
	await wait(2)
func px(p: Vector2) -> Vector2:
	return g.rig.cam.unproject_position(g.view.at(p))
func mouse(p: Vector2, btn := 0, down := false, shift := false) -> void:
	var e: InputEventMouse
	if btn:
		var b := InputEventMouseButton.new()
		b.button_index = btn
		b.pressed = down
		b.shift_pressed = shift
		e = b
	else:
		e = InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	root.push_input(e, true)
	await wait(1)
func click(p: Vector2, btn := MOUSE_BUTTON_LEFT) -> void:
	var s := px(p)
	await mouse(s)
	await mouse(s, btn, true)
	await mouse(s, btn, false)
func drag(a: Vector2, b: Vector2, n := 14) -> void:
	await mouse(px(a))
	await mouse(px(a), 1, true)
	for i in n:
		await mouse(px(a.lerp(b, (i + 1.0) / n)))
	await mouse(px(b), 1, false)

func plan_side(s: int, full: bool) -> void:
	var d := -Defs.dir_of(s)
	var a := g.armies[s]
	ok(g.state == "shop" and g.side == s, "shop open")
	g._hire("scout", 2)
	g._hire("rifle", 4)
	g._hire("guard", 1)
	await press("Recruit for me")
	if full:
		await wait(60)
		await shot("shop")
	await press("Set up")
	ok(g.state == "setup", "setup open")
	await wait(70)
	await press("Dig and build")
	for gone: String in ["Medic station", "Sleeping quarters", "Ammo dump"]:
		ok(find(g.root, gone) == null, "no " + gone)
	await press("Trench")
	ok(g.plan.tool_ == "trench", "trench tool")
	var before := a.stamps.size()
	await drag(Vector2(d * 13, -10), Vector2(d * 14, 9), 30)
	ok(a.stamps.size() > before + 12, "trench dug %d" % a.stamps.size())
	await press("Barbed wire")
	var w := a.wire.size()
	await drag(Vector2(d * 7, -6), Vector2(d * 7, 5))
	ok(a.wire.size() > w + 4, "wire %d" % a.wire.size())
	await press("Land mine")
	await click(Vector2(d * 5, 3))
	await click(Vector2(d * 5, -3))
	ok(a.traps.size() >= 1, "mines %d" % a.traps.size())
	await press("Tunnel")
	await drag(Vector2(d * 15, 11), Vector2(d * 1, 12))
	print("tunnels ", a.tunnels.size())
	await press("Trench mortar")
	for z in [0, 5, -6, 10]:
		if a.has_guns():
			break
		await click(Vector2(d * 21, z))
	ok(a.has_guns(), "mortar placed")
	if full:
		await shot("build")
	var m := a.money
	var units := a.units.size()
	await press("Undo")
	ok(a.units.size() == units - 1 and a.money == m + 35, "undo mortar")
	await press("Place")
	await press("Rifleman")
	var r: int = a.reserve.rifle
	for z in [2, 3, 5, -4]:
		await click(Vector2(d * 18, z))
	ok(a.reserve.rifle < r, "rifle placed by hand")
	await mouse(px(Vector2(d * 18, 0)), 2, true)
	await mouse(px(Vector2(d * 18, 0)), 2, false)
	ok(g.plan.tool_ == "", "right click drops the tool")
	await press("Place the rest")
	await wait(60)
	ok(a.reserve.values().max() == 0, "all placed")
	if full:
		await shot("placed")
	var u: Dictionary = a.units[0]
	var was: Vector2 = u.p
	await drag(u.p, u.p + Vector2(d * 4, 1.5))
	ok(u.p.distance_to(was) > 1.0, "moved a piece")
	await wait(20)
	await press("Orders")
	await press("Scouts")
	ok(g.plan.selection.size() >= 1, "scouts picked")
	var spy: Dictionary = g.plan.selection.filter(func(x: Dictionary) -> bool: return x.type == "scout")[0]
	await click(Vector2(-d * 20, 4))
	ok(spy.order == Defs.Order.SNEAK and spy.points.size() == 1 and spy.points[0].distance_to(Vector2(-d * 20, 4)) < 7.0, "scouts go where you click")
	if full:
		await wait(10)
		await shot("sneak")
	var rifles := a.units.filter(func(x: Dictionary) -> bool: return x.type == "rifle")
	g.plan.selection.assign(rifles.slice(0, 2))
	g.plan.picked.emit()
	ok(find(g.root, "Patrol") == null, "no patrol order")
	await press("Attack")
	await press("Draw a route")
	await click(Vector2(d * 6, -12))
	await click(Vector2(-d * 6, 12))
	await click(Vector2(0, 0), 2)
	ok(rifles[0].order == Defs.Order.ATTACK and rifles[0].points.size() == 2, "attack route")
	g.plan.selection.assign(rifles.slice(2, 5))
	g.plan.picked.emit()
	await press("Flank left")
	await press("2nd whistle")
	ok(rifles[2].order == Defs.Order.FLANK_LEFT and rifles[2].wave == 2, "flank on second whistle")
	await click(rifles[1].p)
	ok(g.plan.selection.size() == 1, "single soldier picked")
	g.whistles[0].value = 25
	ok(a.waves[0] == 25.0, "whistle time")
	g.plan.selection.assign(rifles.slice(0, 5))
	g.plan._rings()
	g.plan.picked.emit()
	if full:
		await wait(20)
		await shot("orders")
	await press("Ready")

func _go() -> void:
	RenderingServer.render_loop_enabled = false
	root.size = Vector2i(1600, 900) # without a screen the window starts square, which puts targets under the side panel
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	g.rng.seed = 21
	await wait(120)
	await shot("title")
	var ai: bool = OS.get_cmdline_user_args().has("ai")
	ok(find(g.root, "Quit game") != null, "quit on the title")
	var was: Dictionary = g.sound.levels.duplicate()
	var bars := g.screen.find_children("*", "HSlider", true, false)
	ok(bars.size() == 2, "volume sliders on the title")
	bars[0].value = 30
	ok(AudioServer.get_bus_volume_db(0) < -15.0 and AudioServer.get_bus_volume_db(0) > -25.0, "volume turns down")
	bars[1].value = 0
	ok(AudioServer.is_bus_mute(AudioServer.get_bus_index("Battle")) and not AudioServer.is_bus_mute(0), "battle sounds off alone")
	var saved := ConfigFile.new()
	saved.load(Sound.SAVE)
	ok(is_equal_approx(saved.get_value("sound", "Master", -1.0), .3), "volume is remembered")
	bars[0].value = was.Master * 100
	bars[1].value = was.Battle * 100
	ok(not g.sound.find_children("*", "AudioStreamPlayer", true, false).any(func(p: Node) -> bool: return p.playing), "title screen is silent")
	await press("Play against the computer" if ai else "Two players")
	await wait(90)
	await shot("brief")
	await press("Start")
	if not ai:
		await press("I'm the Green player")
	await plan_side(0, true)
	if not ai:
		await shot("pass")
		ok(g.view.pieces.is_empty(), "pieces hidden while passing")
		await press("I'm the Tan player")
		await plan_side(1, false)
	for i in 2:
		if g.state == "pass":
			await press("Read the report")
		if g.state == "report":
			ok(g.plan.orders_only, "report is orders only")
			await wait(60)
			await shot("report%d" % g.side)
			await press("To battle" if find(g.root, "To battle") else "Ready")
	ok(g.state == "muster", "muster, got " + g.state)
	await wait(60)
	await shot("muster")
	await press("Fight")
	ok(g.state == "battle", "battle")
	await wait(300)
	await shot("battle5")
	ok(g.screen.find_children("*", "HSlider", true, false).size() == 1, "volume slider in battle")
	g._menu()
	await wait(3)
	await shot("menu")
	ok(find(g.root, "Quit game") != null, "quit in the menu")
	g._resume()
	await wait(3)
	await press("4×")
	await wait(60 * 9)
	await shot("battle41")
	var s := g.sim
	for gone: String in ["Smoke  20", "Rally  25"]:
		ok(find(g.root, gone) == null, "no " + gone)
	ok(not Defs.UNITS.has("medic"), "no medic")
	var who: BattleSim.Unit = s.by_side[0].filter(func(x: BattleSim.Unit) -> bool: return x.alive and not x.under)[0]; g.watched = who; g.rig.follow = who; g.rig.dist = 30; await wait(20); await press("1×"); await wait(40); await shot("follow")
	await press("Follow the action")
	await press("8×")
	await wait(60 * 5)
	await shot("action")
	var n := 0
	while g.state == "battle" and n < 4000:
		await wait(10)
		n += 10
	await wait(130)
	ok(find(g.root, "Next round") != null, "result screen")
	await wait(40)
	await shot("result")
	print(s.over)
	await press("Next round")
	ok(g.state == "brief" and g.round_n == 2, "second round")
	print("%d checks, %d failed" % [checks, bad])
	g._menu()
	await wait(3)
	find(g.root, "Quit game").pressed.emit()
	await wait(30)
	print("FAIL quit button did not close the game")
	quit()

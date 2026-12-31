extends "res://tests/play.gd"
## Undo, the Esc menu and leaving a match part way: godot --headless --path . --fixed-fps 60 -s tests/menus.gd
func _go() -> void:
	RenderingServer.render_loop_enabled = false
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	g.rng.seed = 21
	await wait(30)
	await press("Play against the computer")
	await press("Start")
	await press("Recruit for me")
	await press("Set up")
	await press("Place the rest")
	var a := g.armies[0]
	var n := a.units.size()
	# there is one command post, and placing it again moves it
	await wait(60)
	var posts := func() -> Array: return g.view.pieces.filter(func(q): return q.type == "hq" and q != g.plan.hand)
	var was := a.hq
	var money := a.money
	var spots: Array[Vector2] = []
	for x in range(-31, -12, 3):
		for z in range(-15, 16, 5):
			var p := Vector2(x, z)
			if a.is_free(g.map, p, 1.6, "hq") and not g.map.in_trench(p) and p.distance_to(was) > 4.0 and spots.size() < 3: spots.append(p)
	for p in spots:
		await press("Command post")
		await click(p)
		await wait(20)
		ok(posts.call().size() == 1 and a.hq.distance_to(p) < .5, "placing the command post moves the only one (%d on the table)" % posts.call().size())
		ok(g.plan.tool_ == "", "command post tool put away after one use")
		g.plan.set_tool("")
	ok(spots.size() == 3 and a.money == money, "three places tried, for free")
	for p in spots: await press("Undo")
	ok(posts.call().size() == 1 and a.hq == was, "undo puts the command post back")
	await press("Orders")
	await press("Whole army")
	await press("Hold")
	ok(a.units.all(func(u): return u.order == 0), "whole army holds")
	await press("Undo")
	ok(a.units.size() == n, "undoing an order keeps the army on the table")
	ok(a.units.any(func(u): return u.order == 1), "undo gives the old orders back")
	# one click on a scout, one on the table: that is where it sneaks. Another click changes it.
	var spy: Dictionary = a.units.filter(func(u): return u.type == "scout")[0]
	await press("Place")
	await click(spy.p); await wait(3)
	ok(g.tab == "orders" and g.plan.aiming_sneak() and g.hud.goal.visible, "clicking a scout asks for its destination")
	var first: Vector2 = spy.points[0]
	await click(Vector2(12, 4))
	ok(spy.points.size() == 1 and spy.points[0].distance_to(Vector2(12, 4)) < 3.0, "destination picked")
	await click(Vector2(18, -9))
	ok(spy.points.size() == 1 and spy.points[0].distance_to(Vector2(18, -9)) < 3.0, "destination changed")
	await press("Sneak")
	ok(spy.points[0].distance_to(Vector2(18, -9)) < 3.0 and g.plan.aiming_sneak(), "pressing Sneak again loses nothing")
	await click(Vector2(14, -3))
	ok(spy.points[0].distance_to(Vector2(14, -3)) < 3.0, "and the table still works")
	for i in 3: await press("Undo")
	spy = a.units.filter(func(u): return u.type == "scout")[0]
	ok(a.units.size() == n and spy.points[0] == first, "undo gives the old destination back")
	var rifle: Dictionary = a.units.filter(func(u): return u.type == "rifle").reduce(func(b, u): return u if _room(a, u) > _room(a, b) else b)
	await wait(60); await click(spy.p); await wait(3); await click(rifle.p); await wait(3)
	ok(g.plan.selection.size() == 1 and g.plan.selection[0].type == "rifle" and not g.hud.goal.visible, "clicking another soldier picks them instead")
	await click(rifle.p, 2)
	ok(g.plan.selection.is_empty(), "right click lets go")
	await press("Place")
	# start times and following, through the real buttons
	await press("Orders")
	var far := a.units.filter(func(u): return u.type == "rifle"); far.sort_custom(func(x, y): return _room(a, x) > _room(a, y))
	var r1: Dictionary = far[0]; var r2: Dictionary = far[1]
	await click(r1.p, 2); await click(r1.p); await wait(3)
	await press("Hold")
	await press("2nd whistle")
	ok(r1.order == 1 and r1.wave == 2 and g.hud.waves[1][1].button_pressed and not g.hud.waves[0][1].button_pressed, "a whistle makes a holding soldier attack, and shows as picked")
	await press("1st whistle")
	ok(r1.wave == 1 and g.hud.waves[0][1].button_pressed and not g.hud.waves[1][1].button_pressed, "back to the first")
	await press("1st whistle")
	ok(r1.wave == 1 and g.hud.waves[0][1].button_pressed, "pressing it twice changes nothing")
	var w2: float = a.waves[1]
	g.whistles[0].value = 100
	ok(a.waves[0] == 100.0 and a.waves[1] == w2 and g.whistles[1].value == w2, "one whistle doesn't push the other")
	await press("Own time")
	ok(r1.wave == 0 and r1.at == 100.0 and g.hud.at.get_parent().visible and g.hud.at.value == 100.0, "own time starts from the whistle's")
	g.hud.at.value = 40; g.hud.at.value = 41; g.hud.at.value = 42
	ok(r1.at == 42.0 and a.waves[0] == 100.0, "own time set")
	await press("Undo")
	ok(a.by_id(r1.id).at == 100.0, "one undo takes back a whole drag")
	await wait(70)
	await click(r2.p); await wait(3)
	await press("Follow")
	ok(g.plan.tool_ == "follow" and g.hud.orders[5].button_pressed and g.hud.follow.visible, "asks who to follow")
	await click(r1.p); await wait(3)
	r2 = a.by_id(r2.id)
	ok(r2.order == Defs.Order.FOLLOW and r2.follow == r1.id and g.plan.tool_ == "" and g.hud.gap.get_parent().visible, "follows the one clicked")
	g.hud.gap.value = 9
	ok(r2.gap == 9.0, "spacing set")
	await press("Whole army"); await press("2nd whistle")
	ok(a.by_id(r2.id).order == Defs.Order.FOLLOW and a.units.all(func(u): return not u.order in Defs.GOING or u.wave == 2) and a.units.any(func(u): return u.order == 0), "whole army on one whistle leaves holders and followers alone")
	g.whistles[0].value = 18
	g.plan.selection.clear(); g.plan.picked.emit()
	await press("Ready")
	if g.state == "setup": await press("Ready")
	if g.state == "report": await press("To battle")
	await press("Fight")
	await wait(60)
	ok(g.sim.structs.size() == 2, "one command post each in battle")
	# Esc opens the menu, Esc again closes it
	var esc := InputEventKey.new(); esc.keycode = KEY_ESCAPE; esc.pressed = true
	root.push_input(esc, true); await wait(3)
	ok(g.speed == 0.0, "esc pauses")
	root.push_input(esc, true); await wait(3)
	ok(not g.root.has_node("Menu"), "esc closes menu")
	ok(g.speed == 1.0, "battle goes on after Esc closes the menu")
	# the menu is open when the battle ends / other player leaves
	g._menu(); await wait(2)
	g.link._over("The other player left the game."); await wait(3)
	ok(not g.root.has_node("Menu"), "menu gone on the title screen")
	# leave in setup mid-tool
	await press("Two players"); await press("Start"); await press("I'm the Green player"); await press("Recruit for me"); await press("Set up")
	await press("Rifleman")
	g._menu(); await wait(2); await press("Quit to the main menu")
	ok(g.state == "title" and not g.plan.active, "quit from setup")
	await press("Two players"); await wait(3)
	ok(g.state == "brief" and g.round_n == 1, "fresh match")
	print("%d checks, %d failed" % [checks, bad])
	quit()
func _room(a: Army, u: Dictionary) -> float: # distance to the nearest comrade
	return a.units.reduce(func(m: float, o: Dictionary) -> float: return m if is_same(o, u) else minf(m, o.p.distance_to(u.p)), 99.0)

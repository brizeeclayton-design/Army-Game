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
	await press("Orders")
	await press("Whole army")
	await press("Hold")
	ok(a.units.all(func(u): return u.order == 0), "whole army holds")
	await press("Undo")
	ok(a.units.size() == n, "undoing an order keeps the army on the table")
	ok(a.units.any(func(u): return u.order == 1), "undo gives the old orders back")
	await press("Scouts")
	await press("Sneak")
	await click(Vector2(12, 4))
	var spy: Dictionary = g.plan.selection[0]
	ok(spy.points.size() == 1, "one point set")
	await press("Undo")
	ok(g.plan.tool_ == "" and a.units.size() == n, "undo in the middle of drawing a path")
	ok(a.units.filter(func(u): return u.type == "scout")[0].points.is_empty(), "point taken back")
	await press("Undo")
	await press("Ready")
	if g.state == "setup": await press("Ready")
	if g.state == "report": await press("To battle")
	await press("Fight")
	await wait(60)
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

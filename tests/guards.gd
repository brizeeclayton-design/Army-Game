extends SceneTree
## Guards kill scouts and snipers inside their circle and nowhere else: godot --headless --path . -s tests/guards.gd
func _init() -> void:
	var bad := 0
	var n := 0
	for type: String in ["scout", "sniper"]:
		for off: float in [0.0, 3.0, 12.0]: # how far from the guard the path passes
			for guarded: bool in [true, false]:
				var night := _night(type, off, guarded)
				var day := _day(type, off, guarded)
				var want := guarded and off < 6.0
				n += 2
				if night != want: bad += 1; print("FAIL night %s passing at %d, guard %s: killed %s" % [type, off, guarded, night])
				if day != want: bad += 1; print("FAIL battle %s passing at %d, guard %s: killed %s" % [type, off, guarded, day])
	print("guards: %d checks, %d failed" % [n, bad])
	quit()
func _armies(type: String, off: float, guarded: bool, map: BattleMap) -> Array[Army]:
	var a: Array[Army] = [Army.new(0, 999), Army.new(1, 999)]
	for s in 2: Computer.place_hq(map, a[s])
	a[0].add_unit(type, Vector2(-12, off), Defs.Order.SNEAK).points = [Vector2(28, off)]
	if guarded: a[1].add_unit("guard", Vector2(14, 0))
	else: a[1].add_unit("flamer", Vector2(14, -15), Defs.Order.HOLD)
	return a
func _map() -> BattleMap: # a bare table, so the path is a straight line
	var map := BattleMap.new(5)
	map.block.fill(0); map.water.fill(0); map.tree.fill(0); map.trees.clear()
	return map
func _night(type: String, off: float, guarded: bool) -> bool:
	var map := _map(); var a := _armies(type, off, guarded, map)
	Recon.run(map, a, 3)
	return a[0].units.is_empty()
func _day(type: String, off: float, guarded: bool) -> bool:
	var map := _map(); var a := _armies(type, off, guarded, map)
	a[0].add_unit("flamer", Vector2(-30, 18), Defs.Order.HOLD)
	var sim := BattleSim.new(map, a, 3)
	var spy: BattleSim.Unit = sim.by_side[0][0]
	if type == "sniper": spy.d = spy.d.duplicate(); spy.d.dmg = 0 # it would shoot the guard first, which is the way to beat one
	while spy.alive and not sim.over and spy.p.x < 26.0 and sim.t < 90.0: sim.tick(Defs.TICK)
	return not spy.alive

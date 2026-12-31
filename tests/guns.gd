extends SceneTree
## Guns only fire at what scouts or sneaking snipers spot: godot --headless --path . -s tests/guns.gd
func _init() -> void:
	var bad := 0
	for gun: String in Defs.GUNS:
		var x := {mortar = -12.0, fieldgun = -20.0, howitzer = -30.0}[gun] as float
		# spotter, its order, where it stands, whether the gun should fire
		for c: Array in [["", 0, 0.0, false], ["scout", Defs.Order.HOLD, 4.0, true], ["scout", Defs.Order.SNEAK, 4.0, true], ["scout", Defs.Order.HOLD, -30.0, false], ["sniper", Defs.Order.SNEAK, 8.0, true], ["sniper", Defs.Order.HOLD, 8.0, false], ["rifle", Defs.Order.HOLD, 4.0, false]]:
			var map := BattleMap.new(5)
			var a: Array[Army] = [Army.new(0, 999), Army.new(1, 999)]
			for s in 2: Computer.place_hq(map, a[s])
			a[0].add_unit(gun, Vector2(x, 0))
			if c[0]: a[0].add_unit(c[0], Vector2(c[2], 0), c[1]).points = []
			for i in 5: a[1].add_unit("flamer", Vector2(12, i * 1.3 - 2.6), Defs.Order.HOLD)
			var sim := BattleSim.new(map, a, 3)
			var fired := false
			var told := false
			for i in 200:
				sim.tick(Defs.TICK)
				for u: BattleSim.Unit in sim.by_side[0]: u.hp = 9999.0
				for e in sim.events:
					if e.k == "launch" and e.s.kind == gun: fired = true
					if e.k == "blind": told = true
				sim.events.clear()
			if fired != c[3]:
				bad += 1; print("FAIL %s with %s: fired %s" % [gun, c, fired])
			# aimed barrage still works with no spotter
			if not c[0]:
				a[0].barrage = Vector2(8, 0); a[0].barrage_t = 1.0
				sim = BattleSim.new(BattleMap.new(5), a, 3); fired = false
				for i in 600:
					sim.tick(Defs.TICK)
					for e in sim.events:
						if e.k == "launch" and e.s.kind == gun: fired = true
						if e.k == "blind": told = true
					sim.events.clear()
				if not fired or not told: bad += 1; print("FAIL barrage %s fired %s told %s" % [gun, fired, told])
	print("guns: 24 checks, %d failed" % bad)
	quit()

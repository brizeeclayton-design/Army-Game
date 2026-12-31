extends SceneTree
## Start times and following: godot --headless --path . -s tests/orders.gd
var bad := 0
var n := 0
func ok(c: bool, what: String) -> void:
	n += 1
	if not c: bad += 1; print("FAIL ", what)
func _map() -> BattleMap:
	var map := BattleMap.new(5)
	map.block.fill(0); map.water.fill(0); map.tree.fill(0); map.trees.clear()
	return map
func _pair(map: BattleMap) -> Array[Army]:
	var a: Array[Army] = [Army.new(0, 999), Army.new(1, 999)]
	for s in 2: Computer.place_hq(map, a[s])
	a[1].add_unit("flamer", Vector2(33, 19), Defs.Order.HOLD)
	return a
func _init() -> void:
	# whistles are independent, and may come in either order; own times are kept to the second
	for w: Array in [[10.0, 30.0], [30.0, 10.0], [0.0, 170.0], [20.0, 20.0]]:
		var map := _map(); var a := _pair(map)
		a[0].waves.assign(w)
		var us := [a[0].add_unit("rifle", Vector2(-15, -12), 1, 1), a[0].add_unit("rifle", Vector2(-15, 0), 1, 2), a[0].add_unit("rifle", Vector2(-15, 12), 1, 0), a[0].add_unit("rifle", Vector2(-15, 16), 2, 0)]
		us[2].at = 7.0; us[3].at = 42.0
		var want := [w[0], w[1], 7.0, 42.0]
		var sim := BattleSim.new(map, a, 3); var left := {}
		while sim.t < 60.0 and not sim.over:
			sim.tick(Defs.TICK)
			for u: BattleSim.Unit in sim.by_side[0]:
				if u.moving > .1 and not left.has(u.id): left[u.id] = sim.t
		var ids: Array = sim.by_side[0].map(func(u: BattleSim.Unit) -> int: return u.id)
		for i in 4:
			if want[i] < 60.0: ok(ids.size() == 4 and left.has(ids[i]) and left[ids[i]] >= want[i] and left[ids[i]] < want[i] + 1.2, "whistles %s: soldier %d wanted %s, left %s" % [w, i, want[i], left.get(ids[i])])
			else: ok(not left.has(ids[i]), "waits for a late whistle")
	# spacing: single file distance matches, and it grows with the slider
	for lead: String in ["rifle", "tank"]:
		for gap: float in [3.0, 6.0, 12.0]:
			var map := _map(); var a := _pair(map)
			var l := a[0].add_unit(lead, Vector2(-14, 0), 1, 0); l.at = 5.0
			var f: Array = []
			for i in 5:
				var u := a[0].add_unit("rifle", Vector2(-17, i * 1.5 - 3), Defs.Order.FOLLOW)
				u.follow = l.id; u.gap = gap; f.append(u)
			var sim := BattleSim.new(map, a, 3); var early := false; var sum := 0.0; var k := 0
			while sim.t < 22.0:
				sim.tick(Defs.TICK)
				var us: Array = sim.by_side[0]
				if sim.t < 4.9 and us.any(func(u: BattleSim.Unit) -> bool: return u.moving > .1): early = true
				if sim.t > 17.0: sum += us[0].p.distance_to(us[1].p); k += 1
			ok(not early, "nobody moves before the leader")
			ok(absf(sum / k - gap) < 1.3, "%s leads at %d: really %.1f behind" % [lead, gap, sum / k])
			# the leader falls: they attack
			var us: Array = sim.by_side[0]; us[0].alive = false
			var x: float = us[1].p.x
			for i in 100: sim.tick(Defs.TICK)
			ok(us[1].p.x > x + 4.0 and us[1].state == "advance", "followers attack when the leader falls")
	# no circles, no following things that stay or sneak, and a plan survives the trip to the other player
	var a := Army.new(0, 999)
	var r1 := a.add_unit("rifle", Vector2(-12, 0)); var r2 := a.add_unit("rifle", Vector2(-14, 0)); var s := a.add_unit("scout", Vector2(-16, 0)); var g := a.add_unit("mortar", Vector2(-20, 0)); var w := a.add_unit("guard", Vector2(-20, 5))
	a.hq = Vector2(-30, 0)
	ok(a.can_follow(r2, r1), "can follow"); r2.order = Defs.Order.FOLLOW; r2.follow = r1.id; r2.gap = 9.0
	ok(not a.can_follow(r1, r2) and not a.can_follow(r1, r1), "no circles")
	ok(not a.can_follow(r1, s) and not a.can_follow(r1, g) and not a.can_follow(r1, w) and not a.can_follow(g, r1) and not a.can_follow(w, r1), "not guns, guards or sneaks")
	r1.wave = 0; r1.at = 33.0
	var b := Army.unpack(0, 999, bytes_to_var(var_to_bytes(a.pack())))
	ok(b != null and b.units[1].order == Defs.Order.FOLLOW and b.units[1].gap == 9.0 and b.units[1].follow == r1.id and b.units[0].wave == 0 and b.units[0].at == 33.0, "plan arrives whole")
	r1.order = Defs.Order.FOLLOW; r1.follow = r2.id
	b = Army.unpack(0, 999, bytes_to_var(var_to_bytes(a.pack())))
	ok(b != null and not (b.units[0].order == Defs.Order.FOLLOW and b.units[1].order == Defs.Order.FOLLOW), "a circle from outside is broken")
	print("orders: %d checks, %d failed" % [n, bad]); quit()

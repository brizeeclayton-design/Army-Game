class_name Computer
extends RefCounted
## The computer general. The same code fills in for a player who presses "Recruit for me" or "Place the rest".

static func shop(cash: int, rng: RandomNumberGenerator, keep := .4) -> Dictionary:
	var buy := {}
	var left := [int(cash * (1.0 - keep))]
	var add := func(type: String, n := 1) -> void:
		for i in n:
			if left[0] >= Defs.UNITS[type].cost:
				buy[type] = buy.get(type, 0) + 1
				left[0] -= Defs.UNITS[type].cost
	add.call("mg")
	add.call("rifle", 6)
	add.call("scout")
	add.call("officer")
	match ["line", "storm", "armour", "horse"][rng.randi() % 4]:
		"armour":
			add.call("tank" if left[0] > 160 else "lighttank")
		"horse":
			add.call("cavalry", 3)
		"storm":
			add.call("raider", 4)
		"line":
			add.call("mg")
	var bag := ["rifle", "rifle", "rifle", "rifle", "rifle", "raider", "raider", "grenadier", "lmg", "engineer", "medic", "sniper", "mg", "flamer", "antitank", "cavalry"]
	for i in 80:
		if left[0] < 10:
			break
		add.call(bag[rng.randi() % bag.size()])
	return buy

static func place_hq(map: BattleMap, a: Army) -> void:
	a.hq = Vector2.INF
	var s := -Defs.dir_of(a.side)
	var dry := func(p: Vector2) -> bool: return map.sample(map.rock, p) < .2 and map.sample(map.wet, p) < .2
	for x: float in [31.0, 28.0, 33.0, 25.0, 20.0]:
		var p := a.find_spot(map, Vector2(s * x, 0), 1.9, dry)
		if p != Vector2.INF:
			a.hq = p
			return
	a.hq = map.nearest_open(Vector2(s * 30.0, 0))

static func place_troops(map: BattleMap, a: Army, trenches: Array, rng: RandomNumberGenerator, with_orders := false) -> Array[Dictionary]:
	var s := -Defs.dir_of(a.side); var front: Array = trenches.filter(func(p: Vector2) -> bool: return p.x * s > Defs.ZONE + .5); var made: Array[Dictionary] = []
	for type: String in ["mg", "sniper", "antitank", "officer", "rifle", "lmg", "engineer", "grenadier", "flamer", "raider", "scout", "medic", "cavalry", "lighttank", "tank"]:
		while a.reserve.get(type, 0) > 0:
			var d: Dictionary = Defs.UNITS[type]
			var p := Vector2.INF
			for k in 12:
				var at: Vector2 = front[rng.randi() % front.size()] if front else Vector2(s * rng.randf_range(12, 16), rng.randf_range(-16, 16))
				if d.has("vehicle") or d.has("mounted"): p = a.find_spot(map, Vector2(s * rng.randf_range(17, 23), rng.randf_range(-14, 14)), d.r, func(q: Vector2) -> bool: return not map.in_trench(q))
				elif type == "medic" or type == "officer":
					p = a.find_spot(map, at + Vector2(s * 2.5, 0), d.r)
				else:
					var dug: bool = front.size() > 0 and k < 9
					p = a.find_spot(map, at, d.r, func(q: Vector2) -> bool: return not dug or map.in_trench(q))
					if p != Vector2.INF and absf(p.x - at.x) > 6.0:
						p = Vector2.INF
				if p != Vector2.INF:
					break
			if p == Vector2.INF:
				p = a.find_spot(map, Vector2(s * 20.0, 0), d.r)
			if p == Vector2.INF:
				return made
			var u := a.add_unit(type, p)
			a.reserve[type] -= 1
			made.append(u)
			if with_orders and u.order == Defs.Order.ATTACK:
				var q := rng.randf()
				if q < .25 and type == "rifle":
					u.order = Defs.Order.HOLD
				elif q < .5:
					u.wave = 2
				elif q < .62:
					u.order = Defs.Order.FLANK_LEFT if p.y * s > 0 else Defs.Order.FLANK_RIGHT
	return made

static func build(map: BattleMap, a: Army, rng: RandomNumberGenerator) -> void:
	var s := -Defs.dir_of(a.side)
	var cash := a.money
	place_hq(map, a)
	var p := Vector2(s * rng.randf_range(13, 16), rng.randf_range(-13, -9))
	for n in mini(44, int(cash * .3)):
		if map.can_dig(p) and not map.in_trench(p) and a.money > 0:
			a.stamps.append(p)
			a.money -= 1
			map.stamp(p)
		p.y += .56
		p.x += sin(p.y * 1.1) * .34 + rng.randf_range(-.08, .08)
		if p.y > 19.0:
			break
	var flat := func(q: Vector2) -> bool: return not map.in_trench(q)
	var gun := func(type: String, x: float) -> void:
		if a.money < Defs.UNITS[type].cost + 6:
			return
		var q := a.find_spot(map, Vector2(s * x, rng.randf_range(-12, 12)), Defs.UNITS[type].r, flat)
		if q != Vector2.INF:
			a.add_unit(type, q)
			a.money -= Defs.UNITS[type].cost
	gun.call(["howitzer", "fieldgun", "mortar"][rng.randi() % 3], 25.0)
	for i in 12:
		var q := Vector2(s * (10.4 + sin(i) * .3), -9.0 + i)
		if a.money > 20 and a.is_free(map, q, .4):
			a.wire.append({p = q, a = 0.0})
			a.money -= 3
	if cash > 260:
		gun.call("mortar", 20.0)
	for i in 6:
		var q := Vector2(s * rng.randf_range(2.5, 8.5), rng.randf_range(-14, 14))
		if a.money >= 6 and map.is_open(q):
			a.traps.append({type = "mine" if rng.randf() < .7 else "pit", p = q})
			a.money -= 6

static func give_plan(map: BattleMap, a: Army, rng: RandomNumberGenerator) -> void:
	var s := -Defs.dir_of(a.side)
	var walkers := 0
	a.waves.assign([roundf(rng.randf_range(10, 32)), roundf(rng.randf_range(55, 95))])
	for u in a.units:
		if u.order == Defs.Order.SNEAK:
			u.points = [map.nearest_open(Vector2(-s * rng.randf_range(16, 25), rng.randf_range(-15, 15)))]
		elif u.type == "rifle" and walkers < 2:
			walkers += 1
			u.order = Defs.Order.PATROL
			u.points = [map.nearest_open(Vector2(s * rng.randf_range(12, 24), -14.0 if walkers == 1 else 14.0)), map.nearest_open(Vector2(s * rng.randf_range(12, 24), 0.0))]
	aim(a, rng)

static func aim(a: Army, rng: RandomNumberGenerator) -> void:
	if not a.has_guns():
		return
	var s := -Defs.dir_of(a.side)
	a.barrage = Vector2(-s * rng.randf_range(12, 17), rng.randf_range(-8, 8))
	a.barrage_t = maxf(3.0, a.waves[0] - 20.0)
	var known: Array = a.intel.units
	if known.size() > 0:
		var best := -1.0
		for u in known:
			var n := 0.0
			for o in known:
				n += Defs.UNITS[o.type].cost if o.p.distance_to(u.p) < 4.0 else 0.0
			if n > best:
				best = n
				a.barrage = u.p

static func think(sim: BattleSim, side: int, mem: Dictionary, rng: RandomNumberGenerator) -> void:
	if sim.t < mem.get("next", 6.0):
		return
	mem.next = sim.t + 1.5 + rng.randf() * 2.0
	var f: float = sim.favor[side]
	var crowd := func(s: int, r: float, test: Callable) -> Array:
		var best: BattleSim.Unit = null
		var n := 0.0
		for u: BattleSim.Unit in sim.by_side[s]:
			if not u.alive or u.under or u.hidden or not test.call(u):
				continue
			var v := 0.0
			for o in sim.near(u.p, r):
				v += (4.0 if o.d.cost > 60 else 1.0) if o.side == s else -1.5
			if v > n:
				n = v
				best = u
		return [n, best]
	var any := func(_u: BattleSim.Unit) -> bool: return true
	if f > 70.0 and rng.randf() < .4:
		var c: Array = crowd.call(1 - side, 2.8, any)
		if c[0] >= 4.0:
			sim.power(side, "wrath", c[1].p)
			return
	if f > 30.0:
		var c: Array = crowd.call(side, 6.0, func(u: BattleSim.Unit) -> bool: return u.hp < u.maxhp * .6 or u.state == "rout")
		if c[0] >= 3.0:
			sim.power(side, "rally", c[1].p)
			return
	if f > 25.0:
		var c: Array = crowd.call(side, 6.0, func(u: BattleSim.Unit) -> bool: return u.state == "advance" and absf(u.p.x) < 9.0 and u.supp > .3)
		if c[0] >= 3.0:
			sim.power(side, "smoke", c[1].p + Vector2(4.0 * Defs.dir_of(side), 0))

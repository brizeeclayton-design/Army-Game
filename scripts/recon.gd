class_name Recon
extends RefCounted
## The night before the battle. Scouts and snipers ordered to sneak creep toward their goal,
## sentries and patrols try to catch them, and whatever they saw goes into their army's intel.

static func run(map: BattleMap, armies: Array[Army], s: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = s ^ 0x77aa
	var grid := map.make_grid(true)
	var spies: Array[Dictionary] = []
	var watch: Array = [[], []]
	for a in armies:
		for u in a.units:
			if u.order == Defs.Order.SNEAK and u.points.size() > 0:
				if not u.has("name"):
					u.name = BattleSim.make_name(u.type, rng)
				spies.append({u = u, army = a, foe = armies[1 - a.side], path = _path(map, grid, u.p, u.points), at = 0.0, live = true, trail = [u.p]})
			else:
				var beat := PackedVector2Array()
				if u.order == Defs.Order.PATROL and u.points.size() > 0:
					var pts: Array = u.points.duplicate()
					pts.append(u.p)
					beat = _path(map, grid, u.p, pts)
				watch[a.side].append({u = u, beat = beat, off = rng.randf() * 60.0})
	for step in 90:
		for y in spies:
			if not y.live:
				continue
			var d: Dictionary = Defs.UNITS[y.u.type]
			y.at += d.spd * .55
			var p := _along(y.path, y.at)
			y.p = p
			y.trail.append(p)
			_look(map, y, p)
			var hide: float = d.stealth * (.6 if map.tree[map.cell(p)] or map.in_trench(p) else 1.0)
			for w in watch[1 - y.army.side]:
				var q: Vector2 = w.u.p if w.beat.is_empty() else _along(w.beat, fmod(w.off + step * 1.0, maxf(1.0, _length(w.beat))))
				var reach := BattleSim.watch_range(w.u.type, not w.beat.is_empty())
				if p.distance_to(q) < reach and rng.randf() < hide * (.034 if not w.beat.is_empty() else .008):
					y.live = false
					var foe: Army = y.foe
					var who: String = y.u.name
					var by: String = "a patrol" if not w.beat.is_empty() else "a sentry"
					foe.intel.lines.append("Our %s caught an enemy %s in the dark." % [by.trim_prefix("a "), d.name.to_lower()])
					if rng.randf() < .5:
						y.army.intel.lines.append("%s was killed by %s." % [who, by])
						y.army.units.erase(y.u)
						y.dead = true
					else:
						y.army.intel.lines.append("%s was spotted by %s and slipped back to our lines." % [who, by])
						y.u.order = Defs.Order.HOLD
						y.u.points = []
					break
	for y in spies:
		y.army.intel.paths.append({pts = y.trail, ok = y.live, dead = y.has("dead")})
		if y.live:
			y.u.start = y.trail[-1]
	for a in armies:
		var i: Dictionary = a.intel
		var n: int = i.units.size() + i.structs.size()
		if spies.any(func(y: Dictionary) -> bool: return y.army == a):
			var guns: int = i.units.filter(func(u: Dictionary) -> bool: return Defs.UNITS[u.type].has("gun")).size()
			var mgs: int = i.units.filter(func(u: Dictionary) -> bool: return u.type == "mg").size()
			i.lines.append("Spotted %d enemy pieces%s%s." % [n, ", %d machine gun%s" % [mgs, "" if mgs == 1 else "s"] if mgs else "", ", %d artillery" % guns if guns else ""] if n else "Nothing seen of the enemy.")

static func _look(map: BattleMap, y: Dictionary, p: Vector2) -> void:
	var i: Dictionary = y.army.intel
	var foe: Army = y.foe
	var sight: float = Defs.UNITS[y.u.type].sight
	for u in foe.units:
		if u.order != Defs.Order.SNEAK and p.distance_to(u.p) < sight and not _has(i.units, u):
			i.units.append(u)
	for s in foe.structs:
		if p.distance_to(s.p) < sight + 1.0 and not _has(i.structs, s):
			i.structs.append(s)
	if p.distance_to(foe.hq) < sight + 1.0 and not i.has("hq"):
		i.hq = foe.hq
	for q in foe.stamps:
		if p.distance_to(q) < sight and not i.stamps.has(q):
			i.stamps.append(q)
	for w in foe.wire:
		if p.distance_to(w.p) < sight and not _has(i.wire, w):
			i.wire.append(w)
	for k in foe.traps:
		if y.u.type == "scout" and p.distance_to(k.p) < 4.5 and not _has(i.traps, k):
			i.traps.append(k)

static func _has(list: Array, o: Dictionary) -> bool:
	for e in list:
		if is_same(e, o):
			return true
	return false

static func _path(map: BattleMap, grid: AStarGrid2D, from: Vector2, goals: Array) -> PackedVector2Array:
	var out := PackedVector2Array([from])
	var a := map.nearest_open(from)
	for g: Vector2 in goals:
		var b := map.nearest_open(g)
		var ca := map.cell(a)
		var cb := map.cell(b)
		out.append_array(grid.get_point_path(Vector2i(ca % BattleMap.CW, ca / BattleMap.CW), Vector2i(cb % BattleMap.CW, cb / BattleMap.CW), true))
		a = b
	return out

static func _length(p: PackedVector2Array) -> float:
	var l := 0.0
	for i in range(1, p.size()):
		l += p[i].distance_to(p[i - 1])
	return l

static func _along(p: PackedVector2Array, d: float) -> Vector2:
	for i in range(1, p.size()):
		var l := p[i].distance_to(p[i - 1])
		if d <= l:
			return p[i - 1].lerp(p[i], d / maxf(l, .001))
		d -= l
	return p[-1]

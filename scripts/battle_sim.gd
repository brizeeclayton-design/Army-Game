class_name BattleSim
extends RefCounted
## The battle: rules and numbers only. It emits events that the table view turns into motion, light and sound.

class Unit:
	var id := 0
	var type := ""
	var side := 0
	var d: Dictionary
	var p := Vector2.ZERO
	var y := 0.0            # resting height
	var g := 0.0            # ground height, ignoring trenches
	var yaw := 0.0
	var hp := 0.0
	var maxhp := 0.0
	var alive := true
	var order := 0
	var wave := 1
	var at := 0.0          # when a unit with wave 0 sets off, in seconds
	var lead: Unit = null  # who to follow
	var gap := 4.0         # how far behind
	var slot := 0          # place among the followers
	var head := Vector2.ZERO # the way it has been walking
	var points: Array = []
	var state := "hold"     # hold, advance, to_tunnel, sneak, lurk, follow, rout, dead
	var home_state := "hold"
	var go := false
	var cd := 0.0
	var think := 0.0
	var gren := 0.0
	var target: Object = null
	var vis := 1.0
	var supp := 0.0
	var morale := .8
	var led := false
	var trench := false
	var crater := false
	var in_wire := false
	var c := 0
	var moving := 0.0
	var bound := 0.0
	var kills := 0
	var name := ""
	var burst := 0
	var under := false
	var tunnel := {}
	var prog := 0.0
	var legs: Array[Vector2] = []
	var path := PackedVector2Array()
	var pi := 0
	var leg := 0
	var repath := 0.0
	var rout_t := 0.0
	var hidden := false     # sneaking and not yet spotted
	var seen_until := 0.0   # spotted by an enemy guard or sentry
	var marked_until := 0.0 # reported by an enemy scout
	var how := ""
	var src := {}
	var gun := false
	var armor := false
	var mounted := false
	var vehicle := false
	var r := .55
	var strayed := 0.0

class Struct:
	var id := 0
	var type := ""
	var side := 0
	var d: Dictionary
	var p := Vector2.ZERO
	var y := 0.0
	var g := 0.0
	var hp := 0.0
	var maxhp := 0.0
	var alive := true
	var t := 0.0
	var cap := 0.0
	var r := 1.0
	var trench := false

const BUCKET := 4
const BW := 18
const BD := 11

var map: BattleMap
var rng := RandomNumberGenerator.new()
var t := 0.0
var events: Array[Dictionary] = []
var units: Array[Unit] = []
var by_side: Array = [[], []]
var structs: Array[Struct] = []
var hq: Array[Struct] = [null, null]
var wire: Array[Dictionary] = []
var wire_at := {}
var bag_at := {}
var bags: Array[Dictionary] = []
var traps: Array[Dictionary] = []
var tunnels: Array[Dictionary] = []
var shells: Array[Dictionary] = []
var pending: Array[Dictionary] = []
var armies: Array[Army]
var blind := [false, false] ## has a side with guns lost everyone who could guide them?
var blown := [[false, false], [false, false]] ## which whistles have gone, for each side
var lost := [0.0, 0.0]
var kills := [0, 0]
var over := {}
var grids := {}
var buckets: Array = []
var next_id := 1

func _init(m: BattleMap, a: Array[Army], s: int) -> void:
	map = m
	armies = a
	rng.seed = s ^ 0x5bd1e995
	var all: Array = []
	all.append_array(map.old_stamps)
	for army in a:
		all.append_array(army.stamps)
	map.set_stamps(all)
	buckets.resize(BW * BD)
	for i in buckets.size():
		buckets[i] = []
	for army in a:
		hq[army.side] = add_struct("hq", army.side, army.hq)
		for w in army.wire:
			var o := {p = w.p, a = w.a, side = army.side, hp = 1.0}
			wire.append(o)
			wire_at[map.cell(w.p)] = o
		for b in army.bags:
			bags.append(b)
			for dz in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					bag_at[map.cell(b.p + Vector2(dx, dz) * .8)] = true
		for k in army.traps:
			traps.append({type = k.type, p = k.p, side = army.side, uses = 2 if k.type == "pit" else 1})
		for k in army.tunnels:
			tunnels.append({a = k.a, b = k.b, side = army.side, len = k.a.distance_to(k.b), used = 0, last = -9.0})
	for side in 2:
		for kind in ["foot", "vehicle", "horse"]:
			var g := map.make_grid(kind != "foot")
			if kind != "vehicle":
				for w in wire:
					if w.side != side:
						g.set_point_weight_scale(_id(w.p), 30.0 if kind == "horse" else 6.0)
			grids[str(side) + kind] = g
	for army in a:
		var ids := {}
		for u in army.units:
			ids[u.id] = _enlist(u, army.side)
		var count := {}
		for u in army.units:
			if u.order == Defs.Order.FOLLOW:
				var n: Unit = ids[u.id]
				n.lead = ids.get(u.follow)
				n.slot = count.get(u.follow, 0)
				count[u.follow] = n.slot + 1

func _enlist(u: Dictionary, side: int) -> Unit:
	var n := add_unit(u.type, side, u.get("start", u.p), u.order)
	n.wave = u.wave
	n.at = u.at
	n.gap = u.gap
	n.points = u.points
	n.src = u
	if u.has("name"):
		n.name = u.name
	match u.order:
		Defs.Order.SNEAK:
			n.hidden = true
			n.state = "sneak"
			n.legs.assign(n.points)
			if n.legs.is_empty():
				n.state = "lurk"
		Defs.Order.FOLLOW:
			n.state = "follow"
	n.home_state = n.state
	return n

func ev(k: String, o := {}) -> void:
	o.k = k
	events.append(o)

func add_struct(type: String, side: int, p: Vector2) -> Struct:
	var s := Struct.new()
	s.id = next_id
	next_id += 1
	s.type = type
	s.side = side
	s.p = p
	s.d = Defs.STRUCTS[type]
	s.hp = s.d.hp
	s.maxhp = s.hp
	s.r = s.d.r
	s.y = map.height(p)
	s.g = s.y
	structs.append(s)
	return s

func add_unit(type: String, side: int, p: Vector2, order: int) -> Unit:
	var u := Unit.new()
	u.id = next_id
	next_id += 1
	u.type = type
	u.side = side
	u.p = p
	u.d = Defs.UNITS[type]
	u.hp = u.d.hp
	u.maxhp = u.hp
	u.order = order
	u.r = u.d.r
	u.gun = u.d.has("gun")
	u.armor = u.d.has("armor")
	u.mounted = u.d.has("mounted")
	u.vehicle = u.d.has("vehicle")
	u.cd = rng.randf() * u.d.cd + .3
	u.think = rng.randf() * .5
	u.gren = 3.0 + rng.randf() * 4.0
	u.bound = rng.randf() * 3.0
	u.yaw = PI / 2 * Defs.dir_of(side)
	u.name = make_name(type, rng)
	refresh(u)
	units.append(u)
	by_side[side].append(u)
	return u

static func make_name(type: String, r: RandomNumberGenerator) -> String:
	return "%s %s %s" % [Defs.UNITS[type].rank, Defs.FIRST[r.randi() % Defs.FIRST.size()], Defs.LAST[r.randi() % Defs.LAST.size()]]

func refresh(u: Unit) -> void:
	u.c = map.cell(u.p)
	u.g = map.ground(u.p)
	var tr := map.sample(map.trench, u.p)
	u.trench = tr > .55
	u.y = u.g - tr * BattleMap.TRENCH_DEPTH
	u.in_wire = wire_at.has(u.c)
	u.crater = map.sample(map.crater, u.p) > .28

func _id(p: Vector2) -> Vector2i:
	var c := map.cell(p)
	return Vector2i(c % BattleMap.CW, c / BattleMap.CW)
func _bucket(p: Vector2) -> int:
	return clampi(int((p.y + 22.0) / BUCKET), 0, BD - 1) * BW + clampi(int((p.x + 36.0) / BUCKET), 0, BW - 1)

## Everyone alive and above ground within r of p.
func near(p: Vector2, r: float) -> Array[Unit]:
	var out: Array[Unit] = []
	var x0 := clampi(int((p.x - r + 36.0) / BUCKET), 0, BW - 1)
	var x1 := clampi(int((p.x + r + 36.0) / BUCKET), 0, BW - 1)
	var z0 := clampi(int((p.y - r + 22.0) / BUCKET), 0, BD - 1)
	var z1 := clampi(int((p.y + r + 22.0) / BUCKET), 0, BD - 1)
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			for u: Unit in buckets[z * BW + x]:
				if u.alive and p.distance_squared_to(u.p) < r * r:
					out.append(u)
	return out

func tick(dt: float) -> void:
	if over:
		return
	t += dt
	for b: Array in buckets:
		b.clear()
	for s in 2:
		by_side[s] = by_side[s].filter(func(u: Unit) -> bool: return u.alive)
		for u: Unit in by_side[s]:
			if not u.under:
				buckets[_bucket(u.p)].append(u)
		for w in 2:
			if not blown[s][w] and t >= armies[s].waves[w]:
				blown[s][w] = true
				_send_off(s, w + 1)
		_send_off(s, 0)
	var i := pending.size()
	while i > 0:
		i -= 1
		if t >= pending[i].t:
			var f: Callable = pending[i].f
			pending.remove_at(i)
			f.call()
	for k in range(shells.size() - 1, -1, -1):
		var s := shells[k]
		if t >= s.land:
			shells.remove_at(k)
			explode(s.p, s.r, s.dmg, s.side, "big" if s.big else s.kind, s.src)
	for s in 2:
		for u: Unit in by_side[s].duplicate():
			if u.alive:
				_step_unit(u, dt)
	for s in structs.duplicate():
		if s.alive:
			_step_struct(s, dt)
	if over:
		return
	var men := [0, 0]
	for s in 2:
		for u: Unit in by_side[s]:
			if u.alive:
				men[s] += 1
	if men[0] == 0 or men[1] == 0:
		finish(-1 if men[0] == men[1] else (0 if men[0] else 1), "The other army was wiped out")
	elif t >= Defs.BATTLE_TIME:
		var a := score(0)
		var b := score(1)
		finish(-1 if absi(a - b) < 5 else (0 if a > b else 1), "Time ran out")

func score(s: int) -> int:
	var land := 0.0
	for u: Unit in by_side[s]:
		if u.alive and not u.gun and u.order != Defs.Order.SNEAK:
			var x := u.p.x * Defs.dir_of(s)
			if x > 0:
				land += 8.0 if x > Defs.ZONE else 4.0
	return roundi(lost[1 - s] + land)

func finish(winner: int, why: String) -> void:
	if over:
		return
	over = {winner = winner, why = why, score = [score(0), score(1)]}
	ev("over")

func later(delay: float, f: Callable) -> void:
	pending.append({t = t + delay, f = f})

## Starts everyone waiting for this whistle, or (wave 0) everyone whose own time has come.
func _send_off(s: int, wave: int) -> void:
	var n := 0
	for u: Unit in by_side[s]:
		if u.alive and u.wave == wave and not u.go and not u.gun and u.order in Defs.GOING and (wave or t >= u.at):
			u.go = true
			n += 1
			u.morale = minf(1.0, u.morale + .15)
			later(rng.randf() * .5, func() -> void:
				if u.alive:
					_set_off(u))
	if n:
		ev("whistle", {side = s, wave = wave, n = n})

func _set_off(u: Unit) -> void:
	var dir := Defs.dir_of(u.side)
	var foe := hq[1 - u.side].p
	u.legs.clear()
	u.leg = 0
	u.path = PackedVector2Array()
	u.state = "advance"
	if u.order == Defs.Order.FLANK_LEFT or u.order == Defs.Order.FLANK_RIGHT:
		var z := (-17.5 if (u.order == Defs.Order.FLANK_LEFT) == (u.side == 0) else 17.5) + rng.randf_range(-1.8, 1.8)
		u.legs.append(Vector2(-dir * 7.0, z))
		u.legs.append(Vector2(dir * 16.0, z * .92))
	elif u.points.size() > 0:
		u.legs.assign(u.points)
	elif u.p.x * dir < Defs.ZONE:
		u.legs.append(Vector2(dir * (Defs.ZONE + rng.randf_range(3.0, 6.0)), clampf(lerpf(u.p.y, foe.y, .15) + rng.randf_range(-3, 3), -19, 19)))
		if not u.vehicle and not u.mounted:
			var bd := 11.0
			for k in tunnels:
				if k.side == u.side and k.used < 16 and u.p.distance_to(k.a) < bd:
					bd = u.p.distance_to(k.a)
					u.tunnel = k
			if u.tunnel:
				u.tunnel.used += 1
				u.state = "to_tunnel"
				u.legs.insert(0, u.tunnel.a)
	u.legs.append(foe + Vector2(rng.randf_range(-1.2, 1.2), rng.randf_range(-1.2, 1.2)))
	u.home_state = "advance"

## 0 = blocked, 1 = clear view
func sees(a: Unit, b: Object) -> float:
	var d := a.p.distance_to(b.p)
	var n := ceili(d / 1.2)
	var ya := a.g + (.45 if a.trench else 1.35)
	var yb: float = b.g + (.45 if b.trench else 1.2)
	var clear := 1.0
	var bp: Vector2 = b.p
	for i in range(1, n):
		var f := float(i) / n
		var p := a.p.lerp(bp, f)
		var c := map.cell(p)
		if map.cell_ground[c] > lerpf(ya, yb, f) + .15:
			return 0.0
		if map.tree[c]:
			clear *= .88
	return clear

func cover(u: Unit, from: Vector2) -> float:
	var c := 1.0
	if u.trench:
		c = .75 if u.p.distance_to(from) < 2.6 else .24
	elif bag_at.has(u.c):
		c = .45
	elif u.crater:
		c = .55
	elif map.tree[u.c]:
		c = .65
	return c * 1.35 if u.in_wire else c

func _find_target(u: Unit) -> Object:
	var reach: float = u.d.rng
	var r2 := reach * reach
	var cand: Array = []
	for e: Unit in by_side[1 - u.side]:
		if not e.alive or e.under or e.hidden:
			continue
		var q := u.p.distance_squared_to(e.p)
		if q > r2:
			continue
		var s := sqrt(q) + (5.0 if e.trench and not u.d.has("lob") else 0.0)
		if e.armor:
			s += -20.0 if u.d.has("at") else (-4.0 if u.armor else 14.0)
		elif u.d.has("at"):
			s += 4.0
		if u.type == "sniper":
			s += -16.0 if e.type == "officer" else (-13.0 if e.type == "mg" or e.type == "sniper" else (-6.0 if e.gun else 0.0))
		cand.append([s, e])
	if cand.size() > 1: cand.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in mini(3, cand.size()):
		var v := sees(u, cand[i][1])
		if v > .25:
			u.vis = v
			return cand[i][1]
	u.vis = 1.0
	if not u.mounted and u.d.dmg:
		for s in structs:
			if s.alive and s.side != u.side and u.p.distance_to(s.p) < minf(reach, 7.0):
				return s
	return null

func _step_unit(u: Unit, dt: float) -> void:
	u.supp = maxf(0.0, u.supp - dt * .28)
	u.cd -= dt * (.55 if u.supp > .6 else 1.0)
	u.moving = 0.0
	u.gren -= dt
	u.think -= dt
	if u.gun:
		_step_gun(u)
		return
	if u.under:
		_step_under(u, dt)
		return
	if u.think <= 0.0:
		_think(u)
	if u.state == "rout":
		_walk(u, Vector2(-Defs.dir_of(u.side), clampf(-u.p.y * .02, -.4, .4)).normalized(), u.d.spd * 1.15, dt, true)
		u.rout_t -= dt
		if u.rout_t < 0.0 or absf(u.p.x) > 33.5:
			u.morale = .5
			u.state = u.home_state
			u.path = PackedVector2Array()
		return
	var tgt := u.target
	if tgt and not tgt.alive:
		tgt = null
		u.target = null
	var td := 99.0
	if tgt:
		var to: Vector2 = tgt.p - u.p
		td = to.length()
		u.yaw = lerp_angle(u.yaw, atan2(to.x, to.y), minf(1.0, dt * 7.0))
		if u.cd <= 0.0 and not (u.hidden and u.type == "scout"):
			_shoot(u, tgt, td)
	match u.state:
		"to_tunnel":
			if u.p.distance_to(u.tunnel.a) < 1.1:
				if t - u.tunnel.last > .7:
					u.tunnel.last = t
					u.under = true
					u.prog = 0.0
					u.leg = 1
					u.path = PackedVector2Array()
					ev("enter", {u = u})
			else:
				_follow(u, u.d.spd, dt, true)
		"sneak":
			if not (tgt and u.type == "sniper" and td < 20.0 and absf(u.p.x) < Defs.ZONE + 14.0 and u.p.x * Defs.dir_of(u.side) > 2.0):
				_follow(u, u.d.spd * .62, dt, true)
		"follow":
			_step_follow(u, dt, tgt, td)
		"advance":
			u.bound -= dt
			if u.bound < -1.1:
				u.bound = 2.0 + rng.randf() * 2.2
			var close := tgt is Unit and td < 2.2
			var want: float = u.d.spd
			if u.vehicle:
				want *= 0.0 if tgt is Struct and td < 9.0 else 1.0
			elif u.mounted:
				var b: Unit = null
				var bq := 81.0
				for e in near(u.p, 9.0):
					if e.side != u.side and not e.armor and not e.hidden and e.p.distance_squared_to(u.p) < bq:
						bq = e.p.distance_squared_to(u.p)
						b = e
				if b:
					if bq > 2.0:
						_walk(u, (b.p - u.p).normalized(), want, dt, true)
					return
				if close:
					want = 0.0
			elif tgt and td < u.d.rng * .95:
				if u.type == "raider" or u.type == "flamer":
					want *= .45 if td < u.d.rng * .55 else 1.0
				elif u.bound < 0.0 or u.trench and td < 12.0 and u.bound < 1.2:
					want = 0.0
			if close and not u.armor:
				want = 0.0
			if want > 0.0:
				_follow(u, want, dt, not tgt)

## Keeps its place behind the leader: three abreast, each row one gap further back.
func _step_follow(u: Unit, dt: float, tgt: Object, td: float) -> void:
	var l := u.lead
	if not l or not l.alive: # nobody left to follow, so carry on with the attack
		u.lead = null
		u.order = Defs.Order.ATTACK
		u.go = true
		_set_off(u)
		return
	if l.state == "rout":
		return
	if u.mounted and tgt and td < 6.0: # no gun, so it has to reach them
		if td > 1.4:
			_walk(u, (tgt.p - u.p).normalized(), u.d.spd, dt, false)
		return
	if not l.head: # hasn't moved yet, and neither do we
		return
	var h := l.head.normalized()
	var col: int = [0, 1, -1][u.slot % 3]
	var goal := l.p - h * (u.gap + (u.slot / 3) * maxf(1.6, u.gap * .5)) + h.orthogonal() * col * maxf(1.5, u.r * 2.4)
	var q := u.p.distance_to(goal)
	if q < .3 or l.moving < .1 and u.p.distance_to(l.p) <= u.gap + .4 and q < 2.0:
		return
	var spd := minf(u.d.spd * 1.25, l.moving + q * 1.2) # hurries a little to keep up
	if q < 4.0:
		u.path = PackedVector2Array()
		_walk(u, (goal - u.p).normalized(), spd, dt, not tgt)
		return
	if u.legs.is_empty() or u.legs[0].distance_to(goal) > 3.0 or u.leg > 0:
		u.legs.assign([goal])
		u.leg = 0
		u.path = PackedVector2Array()
	_follow(u, spd, dt, not tgt)

func _think(u: Unit) -> void:
	u.think = .45 + rng.randf() * .35
	refresh(u)
	u.target = _find_target(u) if u.d.dmg else null
	if u.d.has("guard"):
		_watch(u)
	u.led = u.type == "officer"
	if not u.led:
		for o: Unit in by_side[u.side]:
			if o.type == "officer" and o.alive and o.p.distance_squared_to(u.p) < 49.0:
				u.led = true
				break
	u.morale = clampf(u.morale + .6 * (.012 + (.035 if u.led else 0.0) + (.015 if u.trench else 0.0)), 0.0, 1.0)
	if u.morale < .1 and not u.trench and not u.armor and u.state != "rout":
		u.state = "rout"
		u.rout_t = 5.0 + rng.randf() * 3.0
		u.hidden = false
		ev("rout", {u = u})
	if u.d.has("stealth"):
		_spy(u)

## Scouts and sneaking snipers report what is near them, and sneaking units may be spotted by anyone they pass close to.
func _spy(u: Unit) -> void:
	var sneaking := u.state == "sneak" or u.state == "lurk"
	var sight: float = u.d.sight
	if sneaking or u.type == "scout" and u.state != "rout": # scouts guide the guns whatever their orders are
		for e in near(u.p, sight):
			if e.side != u.side and not e.hidden and not e.under and e.p.distance_to(u.p) < sight:
				e.marked_until = t + 5.0
	if not sneaking:
		return
	var hide: float = u.d.stealth
	if map.tree[u.c] or u.crater or u.trench:
		hide *= .6
	if u.state == "lurk":
		hide *= .7
	for e in near(u.p, 9.0):
		if e.side == u.side:
			continue
		var q := e.p.distance_to(u.p)
		var spot := watch_range(e.type)
		if q < spot and rng.randf() < hide * .55 * (1.0 - .5 * q / spot):
			u.seen_until = t + 7.0
	var was := u.hidden
	u.hidden = u.seen_until < t
	if was and not u.hidden:
		ev("spotted", {u = u})

## A guard uncovers every enemy scout and sniper inside its circle and goes for the nearest.
func _watch(u: Unit) -> void:
	if u.state == "rout":
		return
	var best: float = u.d.guard
	for e in near(u.p, u.d.guard):
		if e.side == u.side or not e.d.has("stealth"):
			continue
		e.seen_until = t + 3.0
		if e.hidden:
			e.hidden = false
			ev("spotted", {u = e})
		var q := e.p.distance_to(u.p)
		if q < best:
			best = q
			u.target = e

static func watch_range(type: String) -> float:
	return 5.0 if type == "scout" or type == "officer" else 2.6

## Walks along the unit's legs, finding a path for each one.
func _follow(u: Unit, spd: float, dt: float, face: bool) -> void:
	if u.leg >= u.legs.size():
		if u.state == "sneak":
			u.state = "lurk"
			return
		else:
			return
	if u.path.is_empty() or t > u.repath:
		var g: AStarGrid2D = grids[str(u.side) + ("vehicle" if u.vehicle else "horse" if u.mounted else "foot")]
		var a := map.nearest_open(u.p, u.vehicle or u.mounted)
		var b := map.nearest_open(u.legs[u.leg], u.vehicle or u.mounted)
		u.path = g.get_point_path(_id(a), _id(b), true)
		u.pi = 1
		u.repath = t + 9.0 + rng.randf() * 4.0
		if u.path.size() < 2:
			u.leg += 1
			u.path = PackedVector2Array()
			return
		u.strayed = rng.randf_range(-.8, .8)
	while u.pi < u.path.size() and u.p.distance_squared_to(u.path[u.pi]) < 1.7:
		u.pi += 1
	if u.pi >= u.path.size():
		u.leg += 1
		u.path = PackedVector2Array()
		return
	var look := mini(u.pi + 1, u.path.size() - 1)
	var to := (u.path[look] - u.p).normalized()
	_walk(u, (to + to.orthogonal() * u.strayed * .22).normalized(), spd, dt, face)

func _walk(u: Unit, v: Vector2, spd: float, dt: float, face: bool) -> void:
	var s := spd * (1.0 - u.supp * (0.0 if u.armor else .72))
	if wire_at.has(u.c):
		var w: Dictionary = wire_at[u.c]
		if u.vehicle:
			cut_wire(w)
		elif w.side != u.side:
			if u.d.has("cuts"):
				w.hp -= dt / 2.2
				s = 0.0
			elif u.state == "sneak":
				w.hp -= dt * .1
				s *= .3
			else:
				s *= .06 if u.mounted else .15
				w.hp -= dt * .035
			if w.hp <= 0.0:
				cut_wire(w)
	if map.tree[u.c]:
		if u.vehicle:
			fell_tree(u.c, v)
		else:
			s *= .72
	if map.water[u.c]:
		s *= .3
	if u.trench and not u.vehicle:
		s *= .5 if u.mounted else .75
	s *= clampf(1.0 - (map.ground(u.p + v * .6) - u.g) * .75, .4, 1.15)
	var push := Vector2.ZERO
	for o: Unit in near(u.p, 2.0 + u.r):
		if o == u:
			continue
		var df := u.p - o.p
		var q := maxf(df.length(), .01)
		var m := u.r + o.r + .12
		if q < m:
			push += df / q * (m - q) / m
	var step := (v * s + push * 2.6) * dt
	var n := (u.p + step).clamp(Vector2(-35.1, -21.1), Vector2(35.1, 21.1))
	if _bad(u, n) and not _bad(u, u.p):
		if not _bad(u, Vector2(n.x, u.p.y)):
			n.y = u.p.y
		elif not _bad(u, Vector2(u.p.x, n.y)):
			n.x = u.p.x
		else:
			n = u.p
			u.repath = minf(u.repath, t + .5)
	u.moving = n.distance_to(u.p) / dt
	if u.moving > .1:
		u.head = u.head.lerp(n - u.p, minf(1.0, dt * 1.5)) if u.head else n - u.p
	u.p = n
	refresh(u)
	if face and v:
		u.yaw = lerp_angle(u.yaw, atan2(v.x, v.y), minf(1.0, dt * (2.5 if u.vehicle else 8.0)))
	_check_traps(u)

func _bad(u: Unit, p: Vector2) -> bool:
	var c := map.cell(p)
	return map.block[c] == 1 or map.water[c] == 1 and (u.vehicle or u.mounted)

func _check_traps(u: Unit) -> void:
	for k in traps:
		if k.uses <= 0 or k.side == u.side or absf(k.p.x - u.p.x) > 2.5:
			continue
		if k.p.distance_to(u.p) > .75 + (.9 if u.vehicle else 0.0):
			continue
		if (u.d.has("cuts") or u.type == "scout") and rng.randf() < .85:
			k.uses = 0
			ev("defuse", {trap = k})
		elif k.type == "mine":
			k.uses = 0
			explode(k.p, 2.0, 130.0, k.side, "mine", null)
		elif not u.vehicle:
			k.uses -= 2 if u.mounted else 1
			ev("pit", {trap = k})
			hurt(u, 95.0, null, "pit", k.side, k.p)
		if not u.alive:
			return

func cut_wire(w: Dictionary) -> void:
	w.hp = 0.0
	var c := map.cell(w.p)
	if wire_at.get(c) == w:
		wire_at.erase(c)
		for g in ["0foot", "1foot", "0horse", "1horse"]:
			grids[g].set_point_weight_scale(_id(w.p), 1.0)
	ev("wirecut", {w = w})

func fell_tree(c: int, v: Vector2) -> void:
	map.tree[c] = 0
	for k in map.trees:
		if k.alive and k.cell == c:
			k.alive = false
			ev("tree", {tree = k, v = v})

func _step_under(u: Unit, dt: float) -> void:
	u.prog += dt * 1.7
	var f: float = minf(1.0, u.prog / u.tunnel.len)
	u.p = u.tunnel.a.lerp(u.tunnel.b, f)
	u.supp = 0.0
	if f >= 1.0:
		u.under = false
		u.tunnel = {}
		u.state = "advance"
		u.morale = 1.0
		u.p += Vector2(rng.randf() - .5, rng.randf() - .5) * 1.6
		ev("emerge", {u = u})
	refresh(u)

func _shoot(u: Unit, e: Object, q: float) -> void:
	var d := u.d
	var is_s := e is Struct
	if d.has("flame"):
		u.cd += d.cd
		ev("flame", {u = u, e = e})
		if is_s:
			hurt_struct(e, d.dmg * .9, u, u.side)
		else:
			hurt(e, d.dmg * (.35 if e.armor else 1.0), u, "flame", u.side, u.p)
			e.morale -= .015
		return
	if u.mounted:
		if q > 2.0 + e.r:
			return
		u.cd = d.cd
		ev("melee", {u = u, e = e})
		if rng.randf() < d.acc:
			if is_s:
				hurt_struct(e, 30.0, u, u.side)
			else:
				hurt(e, d.dmg * (.1 if e.armor else 1.0), u, "blade", u.side, u.p)
		return
	if u.armor:
		u.cd = d.cd
		var at: Vector2 = e.p + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * 1.3
		ev("cannon", {u = u, p = at}); later(.15, func() -> void: explode(at, 1.7, d.dmg, u.side, "small", u)); return
	if d.has("guard") and not is_s and e.d.has("stealth") and q <= d.guard:
		u.cd = d.cd
		ev("shot", {u = u, e = e, hit = true})
		hurt(e, 200.0, u, "bullet", u.side, u.p)
		return
	if not is_s and not e.armor and q < 1.9 and u.type != "mg":
		u.cd = 1.0
		ev("melee", {u = u, e = e})
		if rng.randf() < .6:
			hurt(e, 80.0 if u.type == "raider" else 50.0, u, "blade", u.side, u.p)
		return
	if d.has("lob"):
		if q < 3.0:
			u.cd = 1.5
			ev("shot", {u = u, e = e, hit = true})
			if is_s:
				hurt_struct(e, 12.0, u, u.side)
			else:
				hurt(e, 28.0, u, "bullet", u.side, u.p)
		else:
			u.cd = d.cd * rng.randf_range(.85, 1.2)
			lob(u, u.p, e.p + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * (.4 + q * .11), 1.0, 1.9, d.dmg, "grenade", 3.2)
		return
	if d.has("grenade") and u.gren < 0.0 and q < 7.0 and (is_s or e.trench or rng.randf() < .4):
		u.gren = 6.0 + rng.randf() * 2.0
		u.cd = .9
		lob(u, u.p, e.p + Vector2(rng.randf() - .5, rng.randf() - .5), .8, 1.8, 90.0, "grenade", 1.8)
		return
	if d.cd < .3:
		u.cd = maxf(u.cd, -.1) + d.cd
		u.burst += 1
		if u.burst % 28 == 0:
			u.cd = 1.6
	else:
		u.cd = d.cd * (.85 + rng.randf() * .3)
	if is_s:
		ev("shot", {u = u, e = e, hit = true})
		hurt_struct(e, d.dmg * .12, u, u.side)
		return
	var p: float = d.acc * (1.0 - .55 * pow(q / d.rng, 1.5)) * cover(e, u.p) * u.vis * (1.0 + clampf((u.g - e.g) * .06, -.1, .22)) * (1.22 if u.led else 1.0) * (1.2 if e.marked_until > t else 1.0) * (1.0 - u.supp * .65) * (.5 if u.moving > .3 else 1.0) * (.75 if e.moving > 2.6 else 1.0)
	if e.armor:
		p = d.acc
	var hit := rng.randf() < p
	ev("shot", {u = u, e = e, hit = hit})
	if u.hidden and rng.randf() < .3 and near(u.p, 13.0).any(func(o: Unit) -> bool: return o.side != u.side): u.seen_until = t + 8.0; u.hidden = false; ev("spotted", {u = u})
	if not e.armor:
		e.supp = minf(1.0, e.supp + d.get("supp", .06) * (.5 if e.trench else 1.0))
		e.morale -= .004
	if hit:
		hurt(e, d.dmg * rng.randf_range(.8, 1.2) * ((1.0 if d.has("at") else .03) if e.armor else (.5 if e.gun else (.6 if d.has("at") else 1.0))), u, "bullet", u.side, u.p)

func lob(src: Unit, from: Vector2, to: Vector2, time: float, r: float, dmg: float, kind: String, arc: float, side := -1, y0 := INF) -> void:
	to = to.clamp(Vector2(-35, -21), Vector2(35, 21))
	var s := {from = from, y0 = (src.y + 1.4 if src else 14.0) if y0 == INF else y0, p = to, t0 = t, land = t + time, r = r, dmg = dmg, side = src.side if src else side, src = src, kind = kind, big = kind == "howitzer", arc = arc}
	shells.append(s)
	ev("launch", {s = s, u = src})

func _step_gun(u: Unit) -> void:
	if u.cd > 0.0:
		return
	var d := u.d
	var army := armies[u.side]
	var at := Vector2.INF
	var rush := 1.0
	var spread := 1.3
	var reaches := func(p: Vector2) -> bool: var q := u.p.distance_to(p); return q >= d.minr and q <= d.rng
	if army.barrage != Vector2.INF and t >= army.barrage_t and t < army.barrage_t + 32.0 and reaches.call(army.barrage):
		at = army.barrage
		spread = 3.4
		rush = .62
	elif by_side[1 - u.side].size() > 0:
		# the crew can only fire at what a scout or sneaking sniper is reporting, and picks the thickest crowd of it
		var best := 0.0
		var pick: Unit = null
		for e: Unit in by_side[1 - u.side]:
			if e.marked_until <= t or not e.alive or e.under or e.hidden or not reaches.call(e.p):
				continue
			var n := rng.randf() * 2.0 + 3.0
			for o in near(e.p, 3.5):
				n += -3.0 if o.side == u.side else (4.0 if o.armor else 1.0)
			if u.type == "fieldgun" and e.armor:
				n += 8.0
			if n > best:
				best = n
				pick = e
		if not pick:
			u.cd = .5
			if not blind[u.side] and t > army.barrage_t + 32.0 and not by_side[u.side].any(func(o: Unit) -> bool: return o.alive and o.d.has("sight") and (o.type == "scout" or o.home_state == "sneak" or o.home_state == "lurk")):
				blind[u.side] = true
				ev("blind", {s = u.side})
			return
		at = pick.p + Vector2(sin(pick.yaw), cos(pick.yaw)) * pick.moving * d.flight * .7
		spread = 1.2 + u.p.distance_to(at) * .05
	at += Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * spread
	u.cd = d.cd * rush * rng.randf_range(.9, 1.15)
	u.yaw = atan2(at.x - u.p.x, at.y - u.p.y)
	lob(u, u.p, at, d.flight, d.blast, d.dmg, u.type, d.arc)

func explode(p: Vector2, r: float, dmg: float, side: int, kind: String, src: Unit) -> void:
	var in_t := map.in_trench(p)
	if kind != "grenade" and map.sample(map.wet, p) < .5:
		map.add_crater(p, r * .52)
	ev("boom", {p = p, r = r, kind = kind, wet = map.water[map.cell(p)] == 1})
	for u in near(p, r * 2.4 + 1.0):
		var q := maxf(0.0, p.distance_to(u.p) - (.8 if u.vehicle else 0.0))
		if q > r * 2.4:
			continue
		if not u.armor:
			var k := 1.0 - q / (r * 2.4)
			u.supp = minf(1.0, u.supp + .5 * k)
			u.morale -= .07 * k
		if q < r:
			var f := 1.0 - .75 * pow(q / r, 1.4)
			if u.trench and not in_t:
				f *= .28
			elif u.crater and q > r * .5:
				f *= .7
			if u.armor:
				f *= 1.6 if kind == "mine" or kind == "fieldgun" else 1.15
			if u.side == side:
				f *= .5
			hurt(u, dmg * f, src, "blast", side, p)
	for s in structs:
		if s.alive and p.distance_to(s.p) < r + s.r * .6:
			hurt_struct(s, dmg * (.3 if s.side == side else .75), src, side)
	for w in wire:
		if w.hp > 0.0 and p.distance_to(w.p) < r * .75:
			cut_wire(w)
	for k in traps:
		if k.uses > 0 and p.distance_to(k.p) < r * .7:
			k.uses = 0
			if k.type == "mine": later(.12, func() -> void: explode(k.p, 2.0, 130.0, k.side, "mine", null))
			else:
				ev("defuse", {trap = k})
	for k in map.trees:
		if k.alive and p.distance_to(k.p) < r * .7:
			fell_tree(k.cell, k.p - p)

func hurt(u: Unit, dmg: float, src: Unit, how: String, side: int, from: Vector2) -> void:
	if not u.alive:
		return
	u.hp -= dmg * .85
	ev("hurt", {u = u, how = how, dmg = dmg})
	if u.hp > 0.0:
		return
	u.alive = false
	u.state = "dead"
	u.how = how
	var foe := 1 - u.side
	lost[u.side] += float(u.d.cost)
	if side == foe:
		kills[foe] += 1
		if src and src.side == foe:
			src.kills += 1
	ev("die", {u = u, src = src, how = how, from = from})
	for o in near(u.p, 4.5):
		if o.side == u.side and not o.armor:
			o.morale -= (.3 if u.type == "officer" else .085) * (.6 if o.led else 1.0)
	if u.type == "flamer" or u.armor: later(.1, func() -> void: explode(u.p, 2.4 if u.armor else 1.7, 80.0, foe, "big" if u.armor else "fire", null))

func hurt_struct(s: Struct, dmg: float, src: Unit, side: int) -> void:
	if not s.alive:
		return
	s.hp -= dmg
	if s.hp > 0.0:
		return
	s.alive = false
	lost[s.side] += 100.0 if s.type == "hq" else float(s.d.cost)
	ev("ruin", {s = s})
	if s.type == "hq":
		finish(1 - s.side, "The command post was destroyed")

func _step_struct(s: Struct, dt: float) -> void:
	match s.type:
		"hq":
			var a := 0
			var d := 0
			for u in near(s.p, 3.4):
				if u.gun or u.hidden:
					continue
				if u.side == s.side:
					d += 1
				else:
					a += 1
			s.cap = clampf(s.cap + dt * ((a - d) * .05 if a > d else -.08), 0.0, 1.0)
			if s.cap >= 1.0:
				ev("captured", {s = s})
				finish(1 - s.side, "The command post was captured")

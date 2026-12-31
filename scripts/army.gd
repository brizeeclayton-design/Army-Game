class_name Army
extends RefCounted
## One player's plan for a round: what they own, where it stands and what it has been told to do.

var side := 0
var money := 0
var budget := 0
var reserve := {}                    ## type -> how many are bought but not yet on the table
var hq := Vector2.INF               ## the one command post
var units: Array[Dictionary] = []    ## {id, type, p, order, wave, at, follow, gap, points}. wave 0: sets off at its own time
var next_id := 1
var stamps: Array[Vector2] = []
var wire: Array[Dictionary] = []     ## {p, a}
var bags: Array[Dictionary] = []     ## {p, a}
var traps: Array[Dictionary] = []    ## {type, p}
var tunnels: Array[Dictionary] = []  ## {a, b, cost}
var waves: Array[float] = [18.0, 65.0]
var barrage := Vector2.INF
var barrage_t := 6.0
var intel := {units = [], stamps = [], wire = [], traps = [], lines = [], paths = []}

func _init(s: int, cash: int) -> void:
	side = s
	money = cash
	budget = cash

func add_unit(type: String, p: Vector2, order := -1, wave := 1) -> Dictionary:
	var o: int = Defs.UNITS[type].order if order < 0 else order
	var u := {type = type, p = p, order = o, wave = wave, points = [], id = next_id, at = waves[0], follow = 0, gap = 4.0}
	next_id += 1
	if o == Defs.Order.SNEAK:
		u.points = [sneak_to(p)]
	units.append(u)
	return u

func by_id(id: int) -> Dictionary:
	for u in units:
		if u.id == id:
			return u
	return {}
## Can u follow o? Not something that stays put or sneaks off, and not in a circle.
func can_follow(u: Dictionary, o: Dictionary) -> bool:
	if u.type in Defs.GUNS or u.type == "guard" or o.is_empty() or o.type in Defs.GUNS or o.type == "guard" or o.order == Defs.Order.SNEAK:
		return false
	for i in units.size() + 1:
		if o.is_empty() or o.id == u.id:
			return o.is_empty()
		if o.order != Defs.Order.FOLLOW:
			return true
		o = by_id(o.follow)
	return false
## Anyone whose leader is gone or can't be followed any more attacks instead.
func fix_follows() -> void:
	for u in units:
		if u.order == Defs.Order.FOLLOW and not can_follow(u, by_id(u.follow)):
			u.order = Defs.Order.ATTACK
			u.follow = 0

static func sneak_to(p: Vector2) -> Vector2: # where someone at p sneaks until told otherwise
	return Vector2(-p.x * .72, clampf(p.y, -17, 17))

## Everything the battle needs from this plan, ready to send to the other player.
func pack() -> Dictionary:
	return {hq = hq, units = units, stamps = stamps, wire = wire, bags = bags, traps = traps, tunnels = tunnels, waves = waves, barrage = barrage, barrage_t = barrage_t}
## Rebuilds a plan that arrived from the other player, or returns null if it makes no sense.
static func unpack(s: int, cash: int, d: Variant) -> Army:
	if not d is Dictionary or not _spot(d.get("hq")) or not d.get("barrage") is Vector2 or not d.get("barrage_t") is float:
		return null
	for k: String in ["units", "stamps", "wire", "bags", "traps", "tunnels", "waves"]:
		if not d.get(k) is Array or d[k].size() > 1500:
			return null
	var a := Army.new(s, cash)
	a.hq = d.hq
	a.barrage = d.barrage
	a.barrage_t = d.barrage_t
	var spent := 0
	for u: Variant in d.units:
		if not u is Dictionary or not Defs.UNITS.has(u.get("type")) or not _spot(u.get("p")) or not u.get("order") is int or not u.get("wave") is int or not u.get("id") is int or not u.get("follow") is int or not u.get("at") is float or not is_finite(u.at) or not u.get("gap") is float or not is_finite(u.gap) or not u.get("points") is Array or not u.points.all(_spot):
			return null
		spent += Defs.UNITS[u.type].cost
		var n := {type = u.type, p = u.p, order = clampi(u.order, 0, Defs.ORDER_NAMES.size() - 1), wave = clampi(u.wave, 0, 2), points = u.points, id = u.id, at = clampf(u.at, 0.0, Defs.BATTLE_TIME), follow = u.follow, gap = clampf(u.gap, 2.0, 15.0)}
		if u.get("name") is String:
			n.name = u.name.left(60)
		if _spot(u.get("start")):
			n.start = u.start
		a.units.append(n)
	if spent > cash or not d.stamps.all(_spot) or d.waves.size() != 2:
		return null
	a.stamps.assign(d.stamps)
	for w: Variant in d.waves:
		if not w is float:
			return null
	a.waves.assign(d.waves)
	for k: String in ["wire", "bags"]:
		for o: Variant in d[k]:
			if not o is Dictionary or not _spot(o.get("p")) or not o.get("a") is float:
				return null
			a.get(k).append({p = o.p, a = o.a})
	for o: Variant in d.traps:
		if not o is Dictionary or not o.get("type") in ["mine", "pit"] or not _spot(o.get("p")):
			return null
		a.traps.append({type = o.type, p = o.p})
	for o: Variant in d.tunnels:
		if not o is Dictionary or not _spot(o.get("a")) or not _spot(o.get("b")):
			return null
		a.tunnels.append({a = o.a, b = o.b})
	a.fix_follows()
	return a
static func _spot(p: Variant) -> bool: # a point on the table
	return p is Vector2 and absf(p.x) <= 40.0 and absf(p.y) <= 26.0

func in_zone(p: Vector2, m := 0.0) -> bool:
	return -p.x * Defs.dir_of(side) > Defs.ZONE + m

func has_guns() -> bool:
	return units.any(func(u: Dictionary) -> bool: return Defs.UNITS[u.type].has("gun"))

func has_sneaks() -> bool:
	return units.any(func(u: Dictionary) -> bool: return u.order == Defs.Order.SNEAK)

## Can something of radius r stand at p?
func is_free(map: BattleMap, p: Vector2, r: float, ignore: Variant = null) -> bool:
	if not in_zone(p, r * .4) or not map.in_bounds(p, r + .3) or not map.is_open(p):
		return false
	for u in units:
		if not is_same(u, ignore) and p.distance_to(u.p) < Defs.UNITS[u.type].r + r + .05:
			return false
	return ignore is String or hq == Vector2.INF or p.distance_to(hq) > 1.5 + r + .05

func find_spot(map: BattleMap, near: Vector2, r: float, test := Callable()) -> Vector2:
	for i in 260:
		var p := near + Vector2.from_angle(i * 2.4) * .33 * sqrt(i) * (1.6 if r > 1.0 else 1.1)
		if is_free(map, p, r) and (not test.is_valid() or test.call(p)):
			return p
	return Vector2.INF

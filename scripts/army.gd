class_name Army
extends RefCounted
## One player's plan for a round: what they own, where it stands and what it has been told to do.

var side := 0
var money := 0
var budget := 0
var reserve := {}                    ## type -> how many are bought but not yet on the table
var hq := Vector2.INF
var units: Array[Dictionary] = []    ## {type, p, order, wave, points}
var structs: Array[Dictionary] = []  ## {type, p}
var stamps: Array[Vector2] = []
var wire: Array[Dictionary] = []     ## {p, a}
var bags: Array[Dictionary] = []     ## {p, a}
var traps: Array[Dictionary] = []    ## {type, p}
var tunnels: Array[Dictionary] = []  ## {a, b, cost}
var waves: Array[float] = [18.0, 65.0]
var barrage := Vector2.INF
var barrage_t := 6.0
var intel := {units = [], structs = [], stamps = [], wire = [], traps = [], lines = [], paths = []}

func _init(s: int, cash: int) -> void:
	side = s
	money = cash
	budget = cash

func add_unit(type: String, p: Vector2, order := -1, wave := 1) -> Dictionary:
	var o: int = Defs.UNITS[type].order if order < 0 else order
	var u := {type = type, p = p, order = o, wave = wave, points = []}
	if o == Defs.Order.SNEAK:
		u.points = [Vector2(-p.x * .72, clampf(p.y, -17, 17))]
	units.append(u)
	return u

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
	for s in structs:
		if not is_same(s, ignore) and p.distance_to(s.p) < Defs.STRUCTS[s.type].r + r + .05:
			return false
	return ignore is String or hq == Vector2.INF or p.distance_to(hq) > 1.5 + r + .05

func find_spot(map: BattleMap, near: Vector2, r: float, test := Callable()) -> Vector2:
	for i in 260:
		var p := near + Vector2.from_angle(i * 2.4) * .33 * sqrt(i) * (1.6 if r > 1.0 else 1.1)
		if is_free(map, p, r) and (not test.is_valid() or test.call(p)):
			return p
	return Vector2.INF

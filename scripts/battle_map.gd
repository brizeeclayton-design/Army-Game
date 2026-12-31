class_name BattleMap
extends RefCounted
## The battlefield as data: heights, trenches, craters, ponds, trees. No drawing here.
## Ground positions are Vector2(x, z).

const RES := 4
const NX := Defs.MAP_W * RES + 1
const NZ := Defs.MAP_D * RES + 1
const CW := Defs.MAP_W
const CD := Defs.MAP_D
const TRENCH_DEPTH := 1.35
const WATER_Y := -.34
const BIOMES := [
	{name = "Summer meadow", grass = Color(.27, .285, .145), grass2 = Color(.40, .385, .205), mud = Color(.27, .185, .115), rock = Color(.40, .38, .35), leaf = [Color("4c6b2a"), Color("5d7a30"), Color("3f5c28")], bare = 0.0},
	{name = "Autumn fields", grass = Color(.38, .31, .12), grass2 = Color(.50, .38, .16), mud = Color(.26, .17, .105), rock = Color(.39, .36, .33), leaf = [Color("a5562a"), Color("b9782c"), Color("7e3f24")], bare = .15},
	{name = "Winter front", grass = Color(.50, .53, .57), grass2 = Color(.63, .66, .70), mud = Color(.29, .22, .165), rock = Color(.40, .41, .44), leaf = [Color("52604f"), Color("6b7a6c"), Color("d5dde0")], bare = .3},
	{name = "Churned mud", grass = Color(.29, .25, .13), grass2 = Color(.36, .32, .15), mud = Color(.23, .16, .105), rock = Color(.34, .32, .30), leaf = [Color("5a5a30"), Color("4a4d2a"), Color("6b6238")], bare = .6},
]

var seed_used := 0
var biome: Dictionary
var base := PackedFloat32Array()
var trench := PackedFloat32Array()
var crater := PackedFloat32Array()
var scorch := PackedFloat32Array()
var rock := PackedFloat32Array()
var wet := PackedFloat32Array()
var cell_ground := PackedFloat32Array()
var block := PackedByteArray()
var water := PackedByteArray()
var tree := PackedByteArray()
var hills: Array[Dictionary] = []
var mountains: Array[Dictionary] = []
var ponds: Array[Dictionary] = []
var trees: Array[Dictionary] = []
var rocks: Array[Dictionary] = []
var old_stamps: Array[Vector2] = []
var dirty := true
## Which squares of the board changed since it was last drawn. Only the table view reads this.
const TILE := 16
const TX := (NX + TILE - 1) / TILE
const TZ := (NZ + TILE - 1) / TILE
var tiles := PackedByteArray()
var dug := PackedByteArray()         ## squares that hold any trench
var rng := RandomNumberGenerator.new()

func _init(s: int) -> void:
	tiles.resize(TX * TZ)
	dug.resize(TX * TZ)
	for k in 40:
		_generate(s + k * 7919)
		if _playable():
			break
	seed_used = s

func _generate(s: int) -> void:
	rng.seed = s
	var n := FastNoiseLite.new()
	n.seed = s
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 1.0
	n.fractal_type = FastNoiseLite.FRACTAL_NONE
	biome = BIOMES[rng.randi() % BIOMES.size()]
	for a: PackedFloat32Array in [base, trench, crater, scorch, rock, wet]:
		a.resize(NX * NZ)
		a.fill(0.0)
	hills.clear()
	mountains.clear()
	ponds.clear()
	trees.clear()
	rocks.clear()
	old_stamps.clear()
	var spots: Array[Dictionary] = []
	_scatter(spots, mountains, rng.randi_range(1, 3), 4.5, 7.0, 30.0, 1.0)
	_scatter(spots, ponds, rng.randi_range(1, 4), 2.6, 5.0, 31.0, 1.0)
	_scatter(spots, hills, rng.randi_range(4, 7), 4.5, 8.5, 33.0, -3.0)
	for j in NZ:
		for i in NX:
			var x := float(i) / RES - CW * .5
			var z := float(j) / RES - CD * .5
			base[j * NX + i] = n.get_noise_2d(x * .045, z * .045) * .6 + n.get_noise_2d(x * .1, z * .1 + 50.0) * .3 + n.get_noise_2d(x * .35, z * .35) * .07
	for h in hills:
		var hh := rng.randf_range(1.4, 3.3)
		var hr: float = h.r
		_disc(h.p, hr * 1.9, func(k: int, d: float, _p: Vector2) -> void: base[k] += hh * exp(-d * d / (hr * hr) * 1.9))
	for m in mountains:
		var mh := rng.randf_range(5.0, 8.5)
		var mr: float = m.r
		_disc(m.p, mr * 1.6, func(k: int, dd: float, p: Vector2) -> void:
			var d := dd / mr * (1.0 + .28 * n.get_noise_2d(p.x * .22 + 5.0, p.y * .22))
			if d < 1.15:
				var c := 1.0 - smoothstep(.05, 1.1, d)
				var ridge := 1.0 - absf(n.get_noise_2d(p.x * .3, p.y * .3 + 40.0))
				base[k] += mh * pow(c, 1.25) * (.6 + .5 * ridge * ridge)
				rock[k] = maxf(rock[k], smoothstep(1.05, .7, d)))
	for q in ponds:
		var ph := rng.randf_range(0.0, 9.0)
		var pr: float = q.r
		var pp: Vector2 = q.p
		_disc(pp, pr * 2.4, func(k: int, dd: float, p: Vector2) -> void:
			var a := (p - pp).angle()
			var d := dd / (pr * (1.0 + .16 * sin(a * 2.0 + ph) + .09 * sin(a * 5.0 - ph)))
			if d < 1.9:
				var h := lerpf(base[k], .12, 1.0 - smoothstep(1.15, 1.9, d))
				base[k] = h - 1.25 * (1.0 - smoothstep(.45, 1.08, d))
				wet[k] = maxf(wet[k], 1.0 - smoothstep(1.0, 1.45, d)))
	block.resize(CW * CD)
	water.resize(CW * CD)
	tree.resize(CW * CD)
	cell_ground.resize(CW * CD)
	block.fill(0)
	water.fill(0)
	tree.fill(0)
	for c in CW * CD:
		var p := cell_pos(c)
		var slope := maxf(absf(sample(base, p + Vector2(.5, 0)) - sample(base, p - Vector2(.5, 0))), absf(sample(base, p + Vector2(0, .5)) - sample(base, p - Vector2(0, .5))))
		var h := sample(base, p)
		if slope > 1.05 or sample(rock, p) > .5 and h > 2.4:
			block[c] = 1
		if h < WATER_Y - .06 and sample(wet, p) > .5:
			water[c] = 1
		cell_ground[c] = h
	for i in rng.randi_range(4, 7):
		var c := Vector2(rng.randf_range(-33, 33), rng.randf_range(-20, 20))
		for t in rng.randi_range(5, 16):
			_add_tree(c + Vector2(rng.randf_range(-4, 4), rng.randf_range(-4, 4)) * sqrt(rng.randf()))
	for i in 14:
		_add_tree(Vector2(rng.randf_range(-34, 34), rng.randf_range(-21, 21)))
	for i in 70:
		var p := Vector2(rng.randf_range(-35, 35), rng.randf_range(-21, 21))
		if not water[cell(p)]:
			rocks.append({p = p, s = rng.randf_range(.12, .45) * (1.7 if sample(rock, p) > .2 else 1.0), rot = rng.randf() * TAU})
	# old trenches from an earlier battle, the same number on each side
	var count := rng.randi_range(1, 3)
	for s2: float in [-1.0, 1.0]:
		for i in count:
			var p := Vector2(s2 * rng.randf_range(Defs.ZONE + 2.0, 24.0), rng.randf_range(-18, 14))
			var a := PI / 2 + rng.randf_range(-.5, .5)
			for t in rng.randi_range(9, 17):
				if can_dig(p):
					old_stamps.append(p)
				p += Vector2.from_angle(a) * .6
				a += rng.randf_range(-.28, .28)
	for i in rng.randi_range(6, 14):
		var p := Vector2(rng.randf_range(-9, 9), rng.randf_range(-20, 20))
		if not water[cell(p)] and sample(rock, p) < .2 and sample(wet, p) < .2:
			add_crater(p, rng.randf_range(.9, 1.9), false)
	set_stamps(old_stamps)

func _scatter(spots: Array[Dictionary], into: Array[Dictionary], count: int, rmin: float, rmax: float, xm: float, gap: float) -> void:
	for i in count:
		for t in 40:
			var r := rng.randf_range(rmin, rmax)
			var p := Vector2(rng.randf_range(-xm, xm), rng.randf_range(-CD * .5 + 1.0, CD * .5 - 1.0))
			var ok := true
			for s in spots:
				if p.distance_to(s.p) < s.r + r + gap:
					ok = false
					break
			if ok:
				var d := {p = p, r = r}
				spots.append(d)
				into.append(d)
				break

func _add_tree(p: Vector2) -> void:
	if not in_bounds(p, 1.0):
		return
	var c := cell(p)
	if block[c] or water[c] or tree[c] or sample(wet, p) > .5:
		return
	tree[c] = 1
	trees.append({p = p, s = rng.randf_range(.75, 1.25), rot = rng.randf() * TAU, kind = 2 if rng.randf() < biome.bare else (1 if rng.randf() < .35 else 0), leaf = rng.randi() % 3, alive = true, cell = c})

## Both armies need similar room, and a way across for vehicles.
func _playable() -> bool:
	var open := [0, 0]
	for c in CW * CD:
		if not block[c] and not water[c]:
			var x := cell_pos(c).x
			if x < -Defs.ZONE:
				open[0] += 1
			elif x > Defs.ZONE:
				open[1] += 1
	if mini(open[0], open[1]) < 700 or absi(open[0] - open[1]) > 160:
		return false
	var grid := make_grid(true)
	var ok := 0
	for z in range(2, CD, 4):
		var a := Vector2i(6, z)
		var b := Vector2i(CW - 7, z)
		if grid.is_point_solid(a) or grid.is_point_solid(b):
			continue
		if grid.get_id_path(a, b).size() > 0:
			ok += 1
	return ok >= 5

func make_grid(no_water: bool) -> AStarGrid2D:
	var g := AStarGrid2D.new()
	g.region = Rect2i(0, 0, CW, CD)
	g.offset = Vector2(-CW * .5 + .5, -CD * .5 + .5)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	for c in CW * CD:
		var id := Vector2i(c % CW, c / CW)
		if block[c] or no_water and water[c]:
			g.set_point_solid(id)
		elif water[c]:
			g.set_point_weight_scale(id, 5.0)
		elif tree[c]:
			g.set_point_weight_scale(id, 2.2 if no_water else 1.5)
	return g

func cell(p: Vector2) -> int:
	return clampi(int(p.y + CD * .5), 0, CD - 1) * CW + clampi(int(p.x + CW * .5), 0, CW - 1)

func cell_pos(c: int) -> Vector2:
	return Vector2(c % CW - CW * .5 + .5, c / CW - CD * .5 + .5)

func sample(a: PackedFloat32Array, p: Vector2) -> float:
	var fx := clampf((p.x + CW * .5) * RES, 0.0, NX - 1.001)
	var fz := clampf((p.y + CD * .5) * RES, 0.0, NZ - 1.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var k := j * NX + i
	return lerpf(lerpf(a[k], a[k + 1], u), lerpf(a[k + NX], a[k + NX + 1], u), v)

## Surface height, ignoring trenches.
func ground(p: Vector2) -> float:
	return sample(base, p) - sample(crater, p)
## Where a miniature's base rests.
func height(p: Vector2) -> float:
	return ground(p) - sample(trench, p) * TRENCH_DEPTH
func in_trench(p: Vector2) -> bool:
	return sample(trench, p) > .55
func in_bounds(p: Vector2, m := .8) -> bool:
	return absf(p.x) < CW * .5 - m and absf(p.y) < CD * .5 - m
func is_open(p: Vector2) -> bool:
	var c := cell(p)
	return not block[c] and not water[c]

func can_dig(p: Vector2) -> bool:
	return in_bounds(p, 1.4) and is_open(p) and sample(wet, p) < .12 and sample(rock, p) < .45

func set_stamps(list: Array) -> void:
	trench.fill(0.0)
	for i in tiles.size():
		if dug[i]:
			tiles[i] = 1
	dug.fill(0)
	for p: Vector2 in list:
		stamp(p)
	dirty = true

func stamp(p: Vector2) -> void:
	_touch(dug, p, 1.15)
	_disc(p, 1.15, func(k: int, d: float, _q: Vector2) -> void:
		var v := 1.0 - smoothstep(.6, .98, d)
		if v > trench[k]:
			trench[k] = v)
	dirty = true

func add_crater(p: Vector2, r: float, burnt := true) -> void:
	var deep := r * .42
	_disc(p, r * 1.7, func(k: int, d: float, _q: Vector2) -> void:
		if wet[k] > .5:
			return
		var q := d / r
		var rim := -.16 * r * sin((q - .8) / .8 * PI) if q > .8 and q < 1.6 else 0.0
		crater[k] = clampf(crater[k] + deep * (1.0 - smoothstep(.1, 1.0, q)) + rim, -.5, 1.25)
		if burnt:
			scorch[k] = minf(1.0, scorch[k] + (1.0 - smoothstep(.4, 1.7, q)) * .85)
		else:
			scorch[k] = maxf(scorch[k], .3 * (1.0 - smoothstep(.5, 1.4, q))))
	var c0 := cell(p)
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var x := c0 % CW + dx
			var z := c0 / CW + dz
			if x >= 0 and z >= 0 and x < CW and z < CD:
				cell_ground[z * CW + x] = ground(cell_pos(z * CW + x))
	dirty = true

func _touch(a: PackedByteArray, p: Vector2, r: float) -> void:
	for j in range(clampi(floori(((p.y - r + CD * .5) * RES) / TILE), 0, TZ - 1), clampi(floori(((p.y + r + CD * .5) * RES) / TILE), 0, TZ - 1) + 1):
		for i in range(clampi(floori(((p.x - r + CW * .5) * RES) / TILE), 0, TX - 1), clampi(floori(((p.x + r + CW * .5) * RES) / TILE), 0, TX - 1) + 1):
			a[j * TX + i] = 1

func _disc(p: Vector2, r: float, f: Callable) -> void:
	_touch(tiles, p, r)
	var cx := (p.x + CW * .5) * RES
	var cz := (p.y + CD * .5) * RES
	var rr := r * RES
	for j in range(maxi(0, ceili(cz - rr)), mini(NZ - 1, floori(cz + rr)) + 1):
		for i in range(maxi(0, ceili(cx - rr)), mini(NX - 1, floori(cx + rr)) + 1):
			var d := Vector2(i - cx, j - cz).length() / RES
			if d <= r:
				f.call(j * NX + i, d, Vector2(float(i) / RES - CW * .5, float(j) / RES - CD * .5))

## Closest walkable square to p.
func nearest_open(p: Vector2, no_water := true) -> Vector2:
	p = p.clamp(Vector2(-CW * .5 + 1.5, -CD * .5 + 1.5), Vector2(CW * .5 - 1.5, CD * .5 - 1.5))
	for i in 400:
		var q := p + Vector2.from_angle(i * 2.4) * .35 * sqrt(i)
		if in_bounds(q, 1.0) and not block[cell(q)] and not (no_water and water[cell(q)]):
			return q
	return p

func ray_hit(from: Vector3, dir: Vector3) -> Variant:
	if dir.y > -.01:
		return null
	var t := maxf(0.0, (from.y - 9.0) / -dir.y)
	for i in 300:
		var p := from + dir * t
		var h := height(Vector2(p.x, p.z)) if absf(p.x) <= CW * .5 and absf(p.z) <= CD * .5 else 0.0
		if p.y <= h + .02:
			return Vector2(p.x, p.z)
		t += maxf(.04, (p.y - h) * .45)
	return null

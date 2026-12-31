class_name TableView
extends Node3D
## Draws the board and every piece on it. Pieces are rigid: they hop, tilt, recoil and topple on springs, never bend.

class Piece:
	var type := ""
	var side := 0
	var ref: Object = null      # BattleSim.Unit or Struct once the battle starts
	var plan := {}              # the army's dictionary during setup
	var p := Vector3.ZERO
	var v := Vector3.ZERO
	var goal := Vector3.ZERO
	var yaw := 0.0
	var yaw_goal := 0.0
	var pitch := 0.0
	var roll := 0.0
	var vp := 0.0
	var vr := 0.0
	var hop := 0.0
	var walk := 0.0             # distance walked, drives the hop
	var back := 0.0             # recoil slide
	var lift := 0.0
	var lift_goal := 0.0
	var burnt := 0.0
	var alive := true
	var up := Vector3.UP
	var r := .55
	var b := Basis.IDENTITY     # free tumbling once knocked over
	var spin := Vector3.ZERO
	var fall := 0               # 0 standing, 1 flying, 2 at rest
	var bounces := 0
	var ghost := false
	var hide := false
	var ring := Color(0, 0, 0, 0)
	var dashed := false
	var tint := 1.0
	var smoke := 0.0
	# the ground under the piece, looked up again only when the piece or the ground moves
	var gx := INF
	var gz := INF
	var grev := -1
	var gh := 0.0
	var gn := Vector3.UP
	var gt := Vector3.UP

var map: BattleMap
var sim: BattleSim
var fx: Fx
var sound: Sound
var rig: CameraRig
var pieces: Array[Piece] = []
var by_ref := {}
var plastic: ShaderMaterial
var terrain: ShaderMaterial
var tuft_mat: ShaderMaterial
var water_mat: ShaderMaterial
var hmap: ImageTexture
var hdata := PackedFloat32Array()
var hbytes := PackedByteArray()      ## the same board as the graphics card holds it
var rev := 0                         ## goes up whenever the ground changes shape
var shown_props := {}
var prop_nodes := {}
var multis := {}
var decals: MultiMesh
var props: Node3D
var ponds: Node3D
var tufts: Array[MultiMesh] = []
const PATCH := Vector2i(3, 2)        ## the board is drawn in this many patches, so the ones out of view are skipped
var stage: Dictionary = {}           ## which army's plan is on show during setup
var dots: Array[Dictionary] = []     ## extra marks: {p, r, col, kind}
var speed := 1.0
var shake_scale := 1.0
var leaf_col: Array = []

func _ready() -> void:
	plastic = ShaderMaterial.new()
	plastic.shader = preload("res://shaders/plastic.gdshader")
	terrain = ShaderMaterial.new()
	terrain.shader = preload("res://shaders/terrain.gdshader")
	tuft_mat = ShaderMaterial.new()
	tuft_mat.shader = preload("res://shaders/tuft.gdshader")
	water_mat = ShaderMaterial.new()
	water_mat.shader = preload("res://shaders/water.gdshader")
	var tex := _detail()
	terrain.set_shader_parameter("detail", tex)
	water_mat.set_shader_parameter("detail", tex)
	_board()
	fx = Fx.new()
	add_child(fx)
	props = Node3D.new()
	add_child(props)
	ponds = Node3D.new()
	add_child(ponds)
	decals = MultiMesh.new()
	decals.transform_format = MultiMesh.TRANSFORM_3D
	decals.use_colors = true
	decals.use_custom_data = true
	var q := PlaneMesh.new()
	q.size = Vector2(2, 2)
	decals.mesh = q
	decals.instance_count = 1400
	var dm := ShaderMaterial.new()
	dm.shader = preload("res://shaders/decal.gdshader")
	_multi_node(decals, dm).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var blade := SurfaceTool.new()
	blade.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var a := i * 1.3
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x) * .045
		var o := d * .07
		blade.set_normal(d)
		blade.add_vertex(o - s)
		blade.add_vertex(o + s)
		blade.add_vertex(o * 2.4 + Vector3(0, .3, 0))
	blade.index()
	var tuft := blade.commit()
	for i in PATCH.x * PATCH.y:
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_custom_data = true
		m.mesh = tuft
		var n := _multi_node(m, tuft_mat)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var s := Vector2(72.0 / PATCH.x, 44.0 / PATCH.y)
		n.custom_aabb = AABB(Vector3(-36.5 + i % PATCH.x * s.x, -4, -22.5 + i / PATCH.x * s.y), Vector3(s.x + 1, 18, s.y + 1))
		tufts.append(m)

func _multi_node(m: MultiMesh, mat: Material, parent: Node = self) -> MultiMeshInstance3D:
	var n := MultiMeshInstance3D.new()
	n.multimesh = m
	n.material_override = mat
	n.custom_aabb = AABB(Vector3(-60, -12, -40), Vector3(120, 60, 80))
	parent.add_child(n)
	return n

func _detail() -> ImageTexture: # three seamless noises packed into one texture
	var imgs: Array[Image] = []
	for i in 3:
		var n := FastNoiseLite.new()
		n.seed = 20 + i
		n.noise_type = [FastNoiseLite.TYPE_VALUE, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, FastNoiseLite.TYPE_CELLULAR][i]
		n.frequency = [.11, .06, .045][i]
		n.fractal_octaves = [3, 5, 4][i]
		imgs.append(n.get_seamless_image(256, 256))
	var out := PackedByteArray(); out.resize(256 * 256 * 3); var d := imgs.map(func(im: Image) -> PackedByteArray: im.convert(Image.FORMAT_L8); return im.get_data())
	for k in 256 * 256:
		out[k * 3] = d[0][k]
		out[k * 3 + 1] = d[1][k]
		out[k * 3 + 2] = d[2][k]
	var im := Image.create_from_data(256, 256, false, Image.FORMAT_RGB8, out)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func _board() -> void:
	var w := (BattleMap.NX - 1) / PATCH.x
	var d := (BattleMap.NZ - 1) / PATCH.y
	for z in PATCH.y:
		for x in PATCH.x:
			var v := PackedVector3Array()
			var ix := PackedInt32Array()
			for j in d + 1:
				for i in w + 1:
					v.append(Vector3(float(x * w + i) / BattleMap.RES - 36.0, 0, float(z * d + j) / BattleMap.RES - 22.0))
			for j in d:
				for i in w:
					var k := j * (w + 1) + i
					ix.append_array([k, k + 1, k + w + 1, k + 1, k + w + 2, k + w + 1])
			_board_part(v, ix, AABB(v[0] - Vector3(1, 4, 1), v[-1] - v[0] + Vector3(2, 18, 2)))
	_board_edge()
func _board_part(v: PackedVector3Array, ix: PackedInt32Array, box: AABB) -> void:
	var nn := PackedVector3Array()
	nn.resize(v.size())
	nn.fill(Vector3.UP)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nn
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = terrain
	n.custom_aabb = box
	add_child(n)
func _board_edge() -> void:
	var nx := BattleMap.NX
	var nz := BattleMap.NZ
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	var ring: Array[Vector2] = []
	for i in nx:
		ring.append(Vector2(float(i) / BattleMap.RES - 36.0, 22))
	for j in nz:
		ring.append(Vector2(36, 22 - float(j) / BattleMap.RES))
	for i in nx:
		ring.append(Vector2(36 - float(i) / BattleMap.RES, -22))
	for j in nz:
		ring.append(Vector2(-36, -22 + float(j) / BattleMap.RES))
	var s0 := v.size()
	for p in ring:
		v.append(Vector3(p.x, 0, p.y))
		v.append(Vector3(p.x, -1, p.y))
	for i in ring.size() - 1:
		var k := s0 + i * 2
		ix.append_array([k, k + 2, k + 1, k + 2, k + 3, k + 1])
	_board_part(v, ix, AABB(Vector3(-37, -4, -23), Vector3(74, 18, 46)))

func set_map(m: BattleMap) -> void:
	map = m
	fx.map = m
	hdata.resize(BattleMap.NX * BattleMap.NZ * 4)
	clear_pieces()
	fx.clear()
	hbytes.clear()
	upload()
	for mat: ShaderMaterial in [terrain, tuft_mat, water_mat]:
		mat.set_shader_parameter("hmap", hmap)
		mat.set_shader_parameter("res", float(BattleMap.RES))
		for k in ["grass", "grass2"]:
			mat.set_shader_parameter(k, m.biome[k])
	for k in ["mud", "rock"]:
		terrain.set_shader_parameter(k, m.biome[k])
	for c in ponds.get_children():
		c.queue_free()
	for q in m.ponds:
		var d := CylinderMesh.new()
		d.top_radius = q.r * 1.32
		d.bottom_radius = d.top_radius
		d.height = .01
		d.radial_segments = 40
		d.rings = 1
		var n := MeshInstance3D.new()
		n.mesh = d
		n.material_override = water_mat
		n.position = Vector3(q.p.x, BattleMap.WATER_Y, q.p.y)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ponds.add_child(n)
	var r := RandomNumberGenerator.new()
	r.seed = 4
	if tufts[0].instance_count == 0: # the same 7,000 tufts serve every map
		var spots: Array[Array] = []
		for i in tufts.size():
			spots.append([])
		for i in 7000:
			var s := r.randf_range(.55, 1.25)
			var x := Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * s), Vector3(r.randf_range(-35.8, 35.8), 0, r.randf_range(-21.8, 21.8)))
			spots[_patch(x.origin)].append([x, Color(r.randf(), 0, 0)])
		for k in tufts.size():
			tufts[k].instance_count = spots[k].size()
			for i in spots[k].size():
				tufts[k].set_instance_transform(i, spots[k][i][0])
				tufts[k].set_instance_custom_data(i, spots[k][i][1])
	rebuild_props()
func _patch(p: Vector3) -> int:
	return clampi(int((p.z + 22.0) * PATCH.y / 44.0), 0, PATCH.y - 1) * PATCH.x + clampi(int((p.x + 36.0) * PATCH.x / 72.0), 0, PATCH.x - 1)

func upload() -> void:
	map.dirty = false
	rev += 1
	if hbytes.size() > 0: # only the squares that changed: a crater touches a few hundred points out of 51,000
		for t in map.tiles.size():
			if map.tiles[t]:
				_upload_tile(t % BattleMap.TX * BattleMap.TILE, t / BattleMap.TX * BattleMap.TILE)
		map.tiles.fill(0)
		hmap.update(Image.create_from_data(BattleMap.NX, BattleMap.NZ, false, Image.FORMAT_RGBAH, hbytes))
		return
	map.tiles.fill(0)
	var k := 0
	for i in BattleMap.NX * BattleMap.NZ:
		var t := map.trench[i]
		hdata[k] = map.base[i] - map.crater[i] - t * BattleMap.TRENCH_DEPTH
		hdata[k + 1] = t
		hdata[k + 2] = map.scorch[i]
		hdata[k + 3] = map.rock[i]
		k += 4
	var im := Image.create_from_data(BattleMap.NX, BattleMap.NZ, false, Image.FORMAT_RGBAF, hdata.to_byte_array())
	im.convert(Image.FORMAT_RGBAH)
	hbytes = im.get_data()
	if hmap:
		hmap.update(im)
	else:
		hmap = ImageTexture.create_from_image(im)

func _upload_tile(x: int, z: int) -> void:
	for j in range(z, mini(z + BattleMap.TILE, BattleMap.NZ)):
		for i in range(j * BattleMap.NX + x, j * BattleMap.NX + mini(x + BattleMap.TILE, BattleMap.NX)):
			var t := map.trench[i]
			var k := i * 8
			hbytes.encode_half(k, map.base[i] - map.crater[i] - t * BattleMap.TRENCH_DEPTH)
			hbytes.encode_half(k + 2, t)
			hbytes.encode_half(k + 4, map.scorch[i])
			hbytes.encode_half(k + 6, map.rock[i])

func at(p: Vector2, up := 0.0) -> Vector3:
	return Vector3(p.x, map.height(p) + up, p.y)

## Trees, rocks, wire, sandbags, traps and tunnel mouths. Rebuilt only when one of them changes.
func rebuild_props(army: Army = null, both: BattleSim = null) -> void:
	var list := {}
	var put := func(type: String, x: Transform3D, c := Color.WHITE) -> void: list.get_or_add(type + str(_patch(x.origin)) if type == "tree" or type == "oak" else type, []).append([x, c])
	for t in map.trees:
		var c: Color = map.biome.leaf[t.leaf]
		c = c.lightened(.12)
		var x := Transform3D(Basis(Vector3.UP, t.rot).scaled(Vector3.ONE * t.s), at(t.p))
		put.call(["tree", "oak", "dead"][t.kind] if t.alive else "stump", x, c)
	for t in map.rocks:
		put.call("rock", Transform3D(Basis(Vector3.UP, t.rot).scaled(Vector3.ONE * t.s), at(t.p, -.08)))
	var hidden: Color = Color(1, 1, 1)
	var wires: Array = both.wire if both else (army.wire if army else [])
	var bags: Array = both.bags if both else (army.bags if army else [])
	var traps: Array = both.traps if both else (army.traps if army else [])
	var tuns: Array = both.tunnels if both else (army.tunnels if army else [])
	for w in wires:
		if w.get("hp", 1.0) > 0.0:
			put.call("wire", _lie(w.p, w.a), hidden)
	for b in bags:
		put.call("sandbag", _lie(b.p, b.a), hidden)
	for k in traps:
		if k.get("uses", 1) > 0:
			put.call("mine" if k.type == "mine" else "leaves", _lie(k.p, 0.0))
		elif k.type == "pit":
			put.call("pit", _lie(k.p, 0.0))
	for k in tuns:
		var d: Vector2 = k.b - k.a
		put.call("hatch", _lie(k.a, atan2(d.x, d.y)))
		put.call("hatch", _lie(k.b, atan2(-d.x, -d.y)))
	for type: String in prop_nodes.keys():
		if not list.has(type) or list[type] != shown_props[type]:
			prop_nodes[type].queue_free()
			prop_nodes.erase(type)
	for type: String in list:
		if prop_nodes.has(type): # nothing of this kind changed
			continue
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_colors = true
		m.use_custom_data = true
		m.mesh = Models.get_mesh(type.rstrip("0123456789"))
		m.instance_count = list[type].size()
		for i in m.instance_count:
			m.set_instance_transform(i, list[type][i][0])
			m.set_instance_color(i, Color.WHITE)
			var c: Color = list[type][i][1].srgb_to_linear()
			c.a = 0.0
			m.set_instance_custom_data(i, c)
		var n := _multi_node(m, plastic, props)
		if type.right(1).is_valid_int():
			n.custom_aabb = m.get_aabb()
		prop_nodes[type] = n
	shown_props = list

func _lie(p: Vector2, a: float) -> Transform3D: # rests flat on the slope
	var n := normal(p)
	var b := Basis(Vector3.UP, a)
	var side := b.z.cross(n).normalized() * -1.0
	side = n.cross(b.z).normalized()
	return Transform3D(Basis(side, n, side.cross(n)), at(p, .01))
func normal(p: Vector2) -> Vector3:
	var e := .45
	return Vector3(map.height(p - Vector2(e, 0)) - map.height(p + Vector2(e, 0)), 2 * e, map.height(p - Vector2(0, e)) - map.height(p + Vector2(0, e))).normalized()

func clear_pieces() -> void:
	pieces.clear()
	by_ref.clear()
	dots.clear()
	stage = {}

func add_piece(type: String, side: int, p: Vector2, drop := 0.0) -> Piece:
	var q := Piece.new()
	q.type = type
	q.side = side
	q.r = Defs.info(type).r
	q.goal = at(p)
	q.p = q.goal + Vector3(0, drop, 0)
	q.yaw = PI / 2 * Defs.dir_of(side)
	q.yaw_goal = q.yaw
	q.lift = drop
	q.up = _tilt(p, q.r)
	pieces.append(q)
	return q
func _tilt(p: Vector2, r: float) -> Vector3:
	return Vector3.UP if map.in_trench(p) and r < 1.0 else Vector3.UP.lerp(normal(p), .65).normalized()

## Setup: show one army's plan, plus what its scouts have seen of the enemy.
func show_army(a: Army, drop := false) -> void:
	clear_pieces()
	stage = {army = a}
	if a.hq != Vector2.INF:
		var q := add_piece("hq", a.side, a.hq, 5.0 if drop else 0.0)
		q.plan = {hq = true}
	for s in a.structs:
		add_piece(s.type, a.side, s.p, 4.0 if drop else 0.0).plan = s
	for u in a.units:
		add_piece(u.type, a.side, u.get("start", u.p), 3.0 + randf() * 3.0 if drop else 0.0).plan = u
	for u in a.intel.units:
		add_piece(u.type, 1 - a.side, u.p).ghost = true
	for s in a.intel.structs:
		add_piece(s.type, 1 - a.side, s.p).ghost = true
	if a.intel.has("hq"):
		add_piece("hq", 1 - a.side, a.intel.hq).ghost = true
	rebuild_props(a)

func start_battle(s: BattleSim) -> void:
	clear_pieces()
	sim = s
	upload()
	rebuild_props(null, s)
	for st in s.structs:
		_adopt(st, 6.0)
	for u in s.units:
		_adopt(u, 3.0 + randf() * 5.0)
func _adopt(o: Object, drop := 0.0) -> Piece:
	var q := add_piece(o.type, o.side, o.p, drop)
	q.ref = o
	by_ref[o.id] = q
	return q

func piece_at(p: Vector2, extra := .35) -> Piece:
	var best: Piece = null
	var bd := 1e9
	for q in pieces:
		if q.ghost or q.fall:
			continue
		var d := Vector2(q.p.x, q.p.z).distance_to(p) - q.r
		if d < extra and d < bd:
			bd = d
			best = q
	return best

func _gun_tip(q: Piece) -> Vector3:
	var h: float = {"tank": 1.05, "lighttank": 1.35, "mg": .87, "sniper": 1.14, "grenadier": 1.4, "mortar": 1.0, "howitzer": 1.65, "fieldgun": 1.0, "antitank": 1.0}.get(q.type, 1.3)
	var f: float = {"tank": 1.5, "lighttank": 1.2, "mg": 1.0, "howitzer": 1.0, "fieldgun": 1.45, "antitank": 1.5}.get(q.type, .95)
	return q.p + Vector3(sin(q.yaw) * f, h, cos(q.yaw) * f)
func _kick(q: Piece, k: float) -> void:
	q.vp -= k * 5.0
	q.back += k * .16
	q.vr += randf_range(-1, 1) * k * 1.2
func _heard(p: Vector3, name_: String, vol := 0.0, pitch := 1.0) -> void:
	if sound:
		sound.play(name_, p, vol, pitch)

func consume(events: Array[Dictionary]) -> void:
	var redo := false
	for e in events:
		match e.k:
			"shot":
				var q: Piece = by_ref.get(e.u.id)
				if not q:
					continue
				var a := _gun_tip(q)
				var b := Vector3(e.e.p.x, e.e.y + 1.0, e.e.p.y)
				var big: bool = q.type == "antitank" or q.type == "sniper"
				_kick(q, .9 if big else (.22 if q.type == "mg" or q.type == "lmg" else .55))
				fx.muzzle(a, .6 if big else .42)
				if not e.hit:
					b += Vector3(randf_range(-.9, .9), randf_range(-1, .5), randf_range(-.9, .9))
					b += (b - a).normalized() * 1.5
				fx.tracer(a, b)
				if not e.hit and randf() < .6:
					fx.dirt(at(Vector2(b.x, b.z)), 2, .7)
				_heard(a, "mg" if q.type == "mg" or q.type == "lmg" or q.type == "raider" else "rifle", 2.0 if big else -4.0, .75 if big else randf_range(.9, 1.12))
			"cannon":
				var q: Piece = by_ref.get(e.u.id)
				_kick(q, .8)
				fx.muzzle(_gun_tip(q), 1.1)
				fx.puff(_gun_tip(q), .7, Color(.6, .58, .54), 4)
				fx.lamp(_gun_tip(q), 5)
				_heard(q.p, "cannon", 0.0, randf_range(.9, 1.1))
			"launch":
				if not e.u:
					continue
				var q: Piece = by_ref.get(e.u.id)
				if e.s.kind != "grenade":
					_kick(q, 1.3)
					fx.muzzle(_gun_tip(q), 1.4)
					fx.puff(_gun_tip(q), .9, Color(.66, .64, .6), 6, 1.2, 1.8)
					fx.lamp(_gun_tip(q), 7)
					_heard(q.p, "cannon", 3.0, .7 if e.s.kind == "howitzer" else 1.0)
				else:
					_kick(q, .5)
			"flame":
				var q: Piece = by_ref.get(e.u.id)
				var a := _gun_tip(q) - Vector3(0, .25, 0)
				var b := Vector3(e.e.p.x, e.e.y + .6, e.e.p.y)
				for i in 2:
					var f := fx.add(0, a, (b - a) * randf_range(1.5, 2.3) + Fx.rnd(.7), randf_range(.4, .6), .1, .55, Color(.14, .1, .08))
					f.heat = 1.0
					f.drag = .8
				if randf() < .25:
					fx.lamp(b, 4)
					_heard(a, "flame", -4)
			"melee":
				var q: Piece = by_ref.get(e.u.id)
				var d := Vector3(e.e.p.x - e.u.p.x, 0, e.e.p.y - e.u.p.y).normalized()
				q.v += d * 5.0 + Vector3(0, 2, 0)
				q.vp += 6.0
				_heard(q.p, "clack", -2, randf_range(.8, 1.2))
			"boom":
				var p := at(e.p)
				var k: String = e.kind
				fx.boom(p, e.r, k, e.wet)
				if e.wet:
					fx.puff(p, 1.4, Color(.75, .84, .84), 9, 4.0, 1.0)
				var near_ := clampf(1.3 - Vector2(p.x, p.z).distance_to(Vector2(rig.focus.x, rig.focus.z)) / 45.0, .15, 1.0) if rig else 0.0
				if rig:
					rig.shake = minf(1.3, rig.shake + e.r * .16 * near_ * shake_scale)
				_heard(p, "boom" if e.r > 1.9 else "pop", 2.0 if e.r > 2.4 else -2.0, randf_range(.8, 1.15) * (.8 if e.r > 2.8 else 1.0))
				for q in pieces: # the table jolts everything nearby
					var o := q.p - p
					var l := o.length()
					if l < e.r * 3.0 and not q.fall and Defs.UNITS.has(q.type):
						var f: float = 1.0 - l / (e.r * 3.0)
						var yaw_d := atan2(o.x, o.z) - q.yaw
						q.vp += cos(yaw_d) * f * 7.0
						q.vr -= sin(yaw_d) * f * 7.0
						q.v.y += f * 2.4
					elif q.fall == 2 and l < e.r:
						q.fall = 1
						q.bounces = 1
						q.v = (o.normalized() + Vector3(0, 1.4, 0)) * 3.2
						q.spin = Fx.rnd(7)
			"hurt":
				var q: Piece = by_ref.get(e.u.id)
				if q and e.how == "bullet":
					q.vr += randf_range(-3, 3)
					q.vp += 2.0
					fx.chips(q.p + Vector3(0, 1, 0), Defs.SIDES[q.side].color, 2, .7)
				if e.how == "flame" and q:
					q.burnt = minf(.95, q.burnt + .1)
			"die":
				_die(e)
			"ruin":
				var q: Piece = by_ref.get(e.s.id)
				q.type = "ruin"
				q.burnt = .6
				fx.puff(q.p + Vector3(0, .7, 0), 1.6, Color(.3, .27, .24), 12, 1.4, 2.6)
				fx.chips(q.p + Vector3(0, 1, 0), Color("6a5338"), 16, 1.5)
				q.v.y += 3
				_heard(q.p, "boom", 0)
			"enter":
				var q: Piece = by_ref.get(e.u.id)
				fx.puff(q.p, .4, Color(.4, .32, .24), 3)
				q.hide = true
			"emerge":
				var q: Piece = by_ref.get(e.u.id)
				q.hide = false
				q.goal = at(e.u.p)
				q.p = q.goal - Vector3(0, 1, 0)
				q.v.y = 6
				fx.puff(q.goal, .8, Color(.4, .32, .24), 7)
				fx.dirt(q.goal, 8)
			"wirecut":
				redo = true
				fx.chips(at(e.w.p, .4), Color(.45, .43, .4), 3, .6)
			"defuse":
				redo = true
				fx.puff(at(e.trap.p), .3, Color(.6, .55, .45), 3)
			"pit":
				redo = true
				fx.puff(at(e.trap.p), .7, Color(.42, .34, .24), 7)
				fx.dirt(at(e.trap.p), 8)
				_heard(at(e.trap.p), "clack", 2, .6)
			"tree":
				redo = true
				var p := at(e.tree.p)
				fx.chips(p + Vector3(0, 1.2, 0), map.biome.leaf[e.tree.leaf], 14, 1.2)
				fx.chips(p + Vector3(0, .8, 0), Color("5b4230"), 6)
				_heard(p, "clack", 0, .5)
			"heal":
				for i in 2:
					var f := fx.add(1, at(e.p, .8 + i * .4) + Fx.rnd(.3), Vector3(0, 1.2, 0), .7, .3, .1, Color(.6, 1.0, .55) * .9)
			"spotted":
				for i in 6:
					fx.add(1, at(e.u.p, 2.2), Vector3.ZERO, .7, .2, 1.1, Color(1.0, .3, .15) * .5)
			"whistle":
				_heard(Vector3(-20 * Defs.dir_of(e.side), 0, 0), "whistle", 5, 1.0 if e.side == 0 else .9)
				for q in pieces:
					if q.side == e.side and q.ref is BattleSim.Unit and q.ref.go:
						q.v.y += 3.5 + randf()
						q.vp += 2
			"bolt":
				var p := at(e.p)
				fx.bolt(p)
				_heard(p, "thunder", 7)
				if rig:
					rig.shake = 1.3 * shake_scale
			"power":
				if e.key == "smoke":
					for i in 50:
						var a := randf() * TAU
						var d := sqrt(randf()) * 5.2
						var f := fx.add(0, at(e.p + Vector2(cos(a), sin(a)) * d, .4), Vector3(randf_range(-.15, .15), .12, randf_range(-.15, .15)), randf_range(12, 17), .3, randf_range(1.0, 1.9), Color(.62, .61, .58).darkened(randf() * .15))
						f.drag = .2
				elif e.key == "rally":
					_heard(at(e.p), "bugle", 4)
					for i in 40:
						var a := randf() * TAU
						var d := sqrt(randf()) * 6.0
						fx.add(1, at(e.p + Vector2(cos(a), sin(a)) * d, randf() * 1.5), Vector3(0, randf_range(1.5, 5), 0), randf_range(.8, 1.9), .35, .1, Color(1.0, .82, .4) * 1.2)
					fx.lamp(at(e.p, 5), 22)
			"captured":
				var q: Piece = by_ref.get(e.s.id)
				q.v.y = 6
				q.vr = 5
				fx.puff(q.p, 1.4, Color(.9, .85, .7), 12)
	if redo:
		rebuild_props(null, sim)

func _die(e: Dictionary) -> void:
	var u: BattleSim.Unit = e.u
	var q: Piece = by_ref.get(u.id)
	if not q:
		return
	q.alive = false
	var col: Color = Defs.SIDES[u.side].color
	if u.armor:
		q.burnt = .85
		q.fall = 2
		q.b = _stand(q) * Basis(Vector3(0, 0, 1), .12)
		q.smoke = 14.0
		fx.puff(q.p + Vector3(0, 1.4, 0), 1.8, Color(.1, .09, .085), 16, 2.0, 3.5)
		fx.chips(q.p + Vector3(0, 1.4, 0), col, 14, 1.8)
		return
	q.fall = 1
	q.b = _stand(q)
	var dir := Vector3(u.p.x - e.from.x, 0, u.p.y - e.from.y)
	dir = dir.normalized() if dir.length() > .05 else Vector3(randf() - .5, 0, randf() - .5).normalized()
	var side := Vector3.UP.cross(dir)
	match e.how:
		"blast":
			q.v = dir * randf_range(2.5, 6) + Vector3(0, randf_range(5, 10), 0)
			q.spin = side * randf_range(4, 11) + Fx.rnd(5)
			q.burnt = randf_range(.35, .8)
			fx.chips(q.p + Vector3(0, .9, 0), col, 7, 1.3)
		"flame":
			q.v = Vector3(0, 1.5, 0)
			q.spin = side * 2.5
			q.burnt = .95
			q.smoke = 6.0
		_:
			q.v = dir * randf_range(.8, 2.0) + Vector3(0, 1.6, 0)
			q.spin = side * randf_range(3.5, 5.5) + Vector3(0, randf_range(-1, 1), 0)
			q.burnt = .12
			fx.chips(q.p + Vector3(0, 1.1, 0), col, 4)
	_heard(q.p, "clack", -5, randf_range(.7, 1.3))

func _stand(q: Piece) -> Basis:
	var f := Vector3(sin(q.yaw), 0, cos(q.yaw))
	var x := q.up.cross(f).normalized()
	return Basis(x, q.up, x.cross(q.up)) * Basis.from_euler(Vector3(q.pitch, 0, q.roll))

func step(dt: float) -> void: ## dt already includes the battle speed
	if not map:
		return
	if map.dirty:
		upload()
	var h := minf(dt, .12)
	var n := ceili(h / .03)
	for q in pieces:
		for i in n:
			_move_piece(q, h / n)
	fx.sight = _sight()
	fx.step(dt)
	_draw(dt)

func _move_piece(q: Piece, dt: float) -> void:
	if q.fall == 2:
		return
	if q.fall == 1:
		q.v.y -= 15.0 * dt
		q.p += q.v * dt
		if q.spin.length() > .01:
			q.b = (Basis(q.spin.normalized(), q.spin.length() * dt) * q.b).orthonormalized()
		var g := (map.height(Vector2(q.p.x, q.p.z)) if absf(q.p.x) < 36 and absf(q.p.z) < 22 else -2.9) + (q.r * .55 * (1.0 - absf(q.b.y.y)))
		if q.p.y < g:
			q.p.y = g
			q.bounces += 1
			if q.v.y < -3.0 and q.bounces < 4:
				q.v = Vector3(q.v.x * .55, -q.v.y * .32, q.v.z * .55)
				q.spin *= .55
			elif absf(q.b.y.y) > .12: # tip over onto its side
				var ax := q.b.y.cross(Vector3.UP)
				ax = ax.normalized() if ax.length() > .05 else Vector3.RIGHT
				var s := -1.0 if q.b.y.y > 0.0 else 1.0
				q.b = (Basis(ax, s * minf(absf(q.b.y.y) * 6.0 + 1.0, 7.0) * dt) * q.b).orthonormalized()
				q.v = Vector3.ZERO
				q.spin *= .8
			else:
				q.fall = 2
		return
	var u: Object = q.ref
	var moving := 0.0
	if u:
		q.goal = Vector3(u.p.x, u.y, u.p.y)
		if u is BattleSim.Unit:
			q.yaw_goal = u.yaw
			moving = u.moving
			var hid: bool = u.hidden
			q.tint = move_toward(q.tint, .62 if hid else 1.0, dt * 2.0)
			q.dashed = hid
			q.ring = Color(.95, .95, .85, .55) if hid else (Color(1.0, .82, .35, .9) if u.blessed > 0.0 else (Color(1.0, .25, .12, .8) if u.marked_until > sim.t or u.seen_until > sim.t and u.d.has("stealth") else Color(0, 0, 0, 0)))
	var flat := Vector2(q.goal.x - q.p.x, q.goal.z - q.p.z)
	var kx := 90.0
	var dx := 15.0
	q.v.x += (flat.x * kx - q.v.x * dx) * dt
	q.v.z += (flat.y * kx - q.v.z * dx) * dt
	q.p.x += q.v.x * dt
	q.p.z += q.v.z * dt
	q.lift += (q.lift_goal - q.lift) * minf(1.0, dt * 9.0)
	var ground := q.goal.y + q.lift
	if u and not moving:
		ground = q.goal.y
	if q.p.y > ground + .01 or q.v.y > 0.0: # dropped onto the table: fall, clack, settle
		if q.lift_goal > 0.0:
			q.p.y += (ground - q.p.y) * minf(1.0, dt * 12.0)
			q.v.y = 0
		else:
			q.v.y -= 26.0 * dt
			q.p.y += q.v.y * dt
			if q.p.y <= ground:
				if q.v.y < -4.0:
					q.vp += randf_range(-2.4, 2.4)
					q.vr += randf_range(-2.4, 2.4)
					q.v.y *= -.22
					if sound and q.v.y > 1.5:
						sound.play("clack", q.p, -9, randf_range(.8, 1.3))
				else:
					q.v.y = 0
				q.p.y = ground
	else:
		q.p.y = lerpf(q.p.y, ground, minf(1.0, dt * 16.0))
		q.v.y = 0
	var heavy: bool = q.type == "tank" or q.type == "lighttank"
	if moving > .15:
		q.walk += moving * dt
		var gait := q.walk * (2.1 if q.type == "cavalry" else 3.6)
		if heavy:
			q.vp += sin(gait * 1.7) * dt * 3.0
			q.vr += sin(gait * 1.1) * dt * 2.0
			q.smoke = maxf(q.smoke, .1)
		else:
			q.hop = absf(sin(gait)) * (.42 if q.type == "cavalry" else .26)
			q.vr += cos(gait) * dt * 17.0
			q.vp += (.13 - q.pitch) * dt * 40.0
	else:
		q.hop = move_toward(q.hop, 0.0, dt * 2.0)
	if u is BattleSim.Unit and u.supp > .6 and not heavy:
		q.vp += (.3 - q.pitch) * dt * 60.0 # hugging the ground
	q.vp += (-q.pitch * 170.0 - q.vp * 11.0) * dt
	q.vr += (-q.roll * 170.0 - q.vr * 11.0) * dt
	q.pitch = clampf(q.pitch + q.vp * dt, -.7, .7)
	q.roll = clampf(q.roll + q.vr * dt, -.7, .7)
	q.back = lerpf(q.back, 0.0, minf(1.0, dt * 8.0))
	q.yaw = lerp_angle(q.yaw, q.yaw_goal, minf(1.0, dt * 10.0))
	if q.lift_goal > 0.0:
		q.vp += (clampf(-q.v.z * .05, -.4, .4) - q.pitch) * dt * 90.0
		q.vr += (clampf(-q.v.x * .05, -.4, .4) - q.roll) * dt * 90.0 # swings under the hand
	_look_down(q)
	q.up = q.up.lerp(q.gt, minf(1.0, dt * 8.0)).normalized()

func _look_down(q: Piece) -> void:
	if q.gx == q.p.x and q.gz == q.p.z and q.grev == rev:
		return
	q.gx = q.p.x
	q.gz = q.p.z
	q.grev = rev
	var p := Vector2(q.p.x, q.p.z)
	q.gh = map.height(p) if absf(p.x) < 36 and absf(p.y) < 22 else -2.9
	q.gn = normal(p)
	q.gt = Vector3.UP if map.in_trench(p) and q.r < 1.0 else Vector3.UP.lerp(q.gn, .65).normalized()

## The edges of the picture. The camera eases, so allow for how far it still has to travel.
func _sight() -> Array[Plane]:
	var out: Array[Plane] = []
	if rig and rig.cam and rig.cam.is_inside_tree():
		var slack := rig.focus.distance_to(rig._f) + absf(rig.dist - rig._d) + (absf(rig.yaw - rig._y) + absf(deg_to_rad(rig.pitch - rig._p))) * rig._d + absf(rig.dock - rig._dock) * .1 + rig.shake * 2.0
		var f := rig.cam.get_frustum()
		for i in range(2, 6): # left, top, right, bottom
			out.append(Plane(f[i].normal, f[i].d + slack))
	return out

func _multi(type: String) -> MultiMesh:
	if not multis.has(type):
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_colors = true
		m.use_custom_data = true
		m.mesh = Models.get_mesh(type)
		m.instance_count = 160
		m.visible_instance_count = 0
		_multi_node(m, plastic)
		multis[type] = m
	return multis[type]

func _draw(dt: float) -> void:
	var count := {}
	var d := 0
	for t: String in multis:
		count[t] = 0
	for q in pieces:
		if q.hide:
			continue
		if q.smoke > 0.0:
			q.smoke -= dt
			if randf() < dt * (5.0 if q.fall else 2.5):
				fx.puff(q.p + Vector3(0, 1.3, 0), .7 if q.fall else .25, Color(.13, .12, .11) if q.fall else Color(.4, .38, .35), 1, 1.5, 2.2)
		var off := false # out of the picture, with room for its shadow
		for e in fx.sight:
			if e.distance_to(q.p) > 12.0:
				off = true
				break
		if off:
			continue
		var m := _multi(q.type)
		var i: int = count.get(q.type, 0)
		if i >= 160:
			continue
		count[q.type] = i + 1
		var b := q.b if q.fall else _stand(q)
		var p := q.p
		if not q.fall:
			p += Vector3(-sin(q.yaw), 0, -cos(q.yaw)) * q.back + Vector3(0, q.hop, 0)
		m.set_instance_transform(i, Transform3D(b, p))
		m.set_instance_color(i, Color.WHITE)
		var c: Color = Defs.SIDES[q.side].color * q.tint
		c = c.srgb_to_linear()
		if q.ghost:
			c = c.lerp(Color(.75, .8, .9), .55)
		c.a = q.burnt
		m.set_instance_custom_data(i, c)
		var g: float
		if q.back > .001 and not q.fall: # sliding back from its own shot
			g = map.height(Vector2(p.x, p.z)) if absf(p.x) < 36 and absf(p.z) < 22 else -2.9
		else:
			_look_down(q)
			g = q.gh
		var hgt := clampf(p.y - g, 0, 6)
		if d < 1390:
			var r := q.r * (1.32 + hgt * .16)
			d = _mark(d, Vector3(p.x, g + .035, p.z), q.up if q.fall == 0 else q.gn, r, Color(0, 0, 0, (1.0 - hgt * .13) * (.8 if q.fall else 1.0)), 0.0)
			if q.ring.a > 0.0 and not q.fall:
				d = _mark(d, Vector3(p.x, g + .06, p.z), q.up, q.r * 1.5, q.ring, 3.0 if q.dashed else 1.0)
	if sim:
		for s in sim.shells: # shells in flight, with a smoke thread
			var f := clampf((sim.t - s.t0) / (s.land - s.t0), 0, 1)
			var p2: Vector2 = s.from.lerp(s.p, f)
			var y: float = lerpf(s.y0, map.height(s.p), f) + 4.0 * s.arc * f * (1.0 - f)
			var k := .1 if s.kind == "grenade" else (.3 if s.big else .2)
			var q := fx.add(2, Vector3(p2.x, y, p2.y), Vector3.ZERO, .02 + dt, k, k, Color(.12, .12, .1))
			q.t = -dt
			if randf() < dt * 25.0:
				fx.add(0, Vector3(p2.x, y, p2.y), Vector3.ZERO, .6, k * .4, k * .9, Color(.6, .58, .55))
			if s.kind != "grenade" and d < 1390:
				d = _mark(d, at(s.p, .06), Vector3.UP, s.r * (1.15 - f * .5), Color(0, 0, 0, .15 + f * .35), 0.0)
	for k in dots:
		if d < 1398:
			d = _mark(d, at(k.p, .07), normal(k.p), k.r, k.col, k.kind)
	decals.visible_instance_count = d
	for t: String in count:
		multis[t].visible_instance_count = count[t]

func _mark(i: int, p: Vector3, up: Vector3, r: float, c: Color, kind: float) -> int:
	var x := up.cross(Vector3.FORWARD).normalized()
	decals.set_instance_transform(i, Transform3D(Basis(x * r, up, x.cross(up) * r), p))
	decals.set_instance_color(i, c)
	decals.set_instance_custom_data(i, Color(kind, 0, 0))
	return i + 1

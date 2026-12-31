class_name Room
extends Node3D
## The living room around the board: game table, fireplace on the left, couch and side tables behind.

const FLOOR := -34.0
const TOP := -2.9          ## table surface
var fire: OmniLight3D
var glue := {}             ## furniture waiting to be joined into one mesh per material
var shader: Shader = preload("res://shaders/room.gdshader")

func mat(kind: int, a: String, b: String, gloss := .5, scale_ := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("tint", Color(a))
	m.set_shader_parameter("tint2", Color(b))
	m.set_shader_parameter("gloss", gloss)
	m.set_shader_parameter("scale", scale_)
	return m
func plain(c: String, rough := .5, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.set_meta("tone", Color(c)) # painted into the vertices by join()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color(c)
		m.emission_energy_multiplier = glow
	return m
func put(mesh: Mesh, m: Material, at: Vector3, rot := Vector3.ZERO, sc := Vector3.ONE) -> void:
	# plain materials that differ only in colour share a mesh, with the colour in its vertices
	var p := m as StandardMaterial3D
	var key: Variant = m if not p or p.emission_enabled else [p.roughness, p.metallic]
	glue.get_or_add(key, []).append([mesh, m, Transform3D(Basis.from_euler(rot * PI / 180.0) * Basis.from_scale(sc), at), sc, m.get_meta("tone", Color.WHITE)])
## Joins what has been put down since the last call, so a whole corner of the room takes a handful of draw calls.
func join() -> void:
	for key: Variant in glue:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var ix := PackedInt32Array()
		var flat := PackedFloat32Array() # each part's own position and normal, which place its wood grain
		var face := PackedFloat32Array()
		var first: Material = glue[key][0][1]
		for g: Array in glue[key]:
			var a: Array = g[0].surface_get_arrays(0)
			var x: Transform3D = g[2]
			var nb := x.basis.inverse().transposed()
			var from := v.size()
			var av: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var an: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var ai: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var tone: Color = g[4]
			v.append_array(x * av)
			for i in av.size():
				n.append((nb * an[i]).normalized())
				c.append(tone)
				var q: Vector3 = av[i] * g[3]
				flat.append_array([q.x, q.y, q.z])
				face.append_array([an[i].x, an[i].y, an[i].z])
			for i in ai:
				ix.append(from + i)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_INDEX] = ix
		var kind := 0
		if first is StandardMaterial3D:
			arr[Mesh.ARRAY_COLOR] = c
		else:
			arr[Mesh.ARRAY_CUSTOM0] = flat
			arr[Mesh.ARRAY_CUSTOM1] = face
			kind = Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, kind)
		var o := MeshInstance3D.new()
		o.mesh = m
		o.material_override = first
		add_child(o)
	glue.clear()
## Box with softened edges.
func soft(size: Vector3, r: float) -> Mesh:
	var h := size * .5 - Vector3.ONE * r
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 16
	s.rings = 7
	var a := s.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size():
		v[i] = v[i] * r + Vector3(h.x if v[i].x > 0.001 else (-h.x if v[i].x < -.001 else 0.0), h.y if v[i].y >= 0 else -h.y, h.z if v[i].z > 0.001 else (-h.z if v[i].z < -.001 else 0.0))
	a[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
func box(size: Vector3, m: Material, at: Vector3, rot := Vector3.ZERO) -> void:
	var b := BoxMesh.new()
	b.size = size
	put(b, m, at, rot)
func cyl(r1: float, r2: float, h: float, m: Material, at: Vector3, rot := Vector3.ZERO) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r2
	c.bottom_radius = r1
	c.height = h
	c.radial_segments = 28
	c.rings = 1
	put(c, m, at, rot)

func _ready() -> void:
	var oak := mat(0, "7b4c2a", "57331b", .38)
	var dark := mat(0, "4a2c1a", "331d10", .42)
	var cloth := mat(2, "3f5a4a", "2f4539", .9)
	var brass := plain("c79a4b", .28, .9)
	box(Vector3(330, 2, 260), mat(0, "6d4528", "4b2d19", .4, .55), Vector3(0, FLOOR - 1, -20))
	box(Vector3(190, .5, 132), mat(4, "6e2320", "23303f", .95), Vector3(0, FLOOR + .3, -6))
	box(Vector3(330, 120, 3), mat(3, "4c5a50", "44524a", .9), Vector3(0, FLOOR + 60, -128))
	box(Vector3(330, 7, 2), dark, Vector3(0, FLOOR + 3.5, -126))
	box(Vector3(330, 1.6, 2), dark, Vector3(0, FLOOR + 44, -126))
	box(Vector3(3, 120, 260), mat(3, "4c5a50", "44524a", .9), Vector3(-98, FLOOR + 60, -20))
	box(Vector3(2, 7, 260), dark, Vector3(-96, FLOOR + 3.5, -20))
	# game table with a raised lip round the board
	box(Vector3(112, 3, 76), oak, Vector3(0, TOP - 1.5, 0))
	box(Vector3(106, 5, 70), dark, Vector3(0, TOP - 5, 0))
	for x: float in [-1, 1]:
		for z: float in [-1, 1]:
			cyl(1.8, 3.0, 26, dark, Vector3(x * 49, FLOOR + 13, z * 31))
	for z: float in [-1, 1]:
		box(Vector3(76, 1.7, 1.6), dark, Vector3(0, TOP + .85, z * 23.0))
	for x: float in [-1, 1]:
		box(Vector3(1.6, 1.7, 47.6), dark, Vector3(x * 37.0, TOP + .85, 0))
	join()
	_fireplace(brass)
	join()
	_couch(cloth, dark)
	_tables(oak, dark, brass)
	join()
	_clutter(brass)
	join()

func _fireplace(brass: Material) -> void:
	var brick := mat(1, "7c3a27", "55271b")
	var stone := mat(3, "8d8371", "857b69", .7)
	var x := -82.0
	var z := -34.0
	var y := FLOOR
	for s: float in [-1, 1]:
		box(Vector3(20, 52, 17), brick, Vector3(x, y + 26, z + s * 25.5))
	box(Vector3(20, 18, 34), brick, Vector3(x, y + 43, z))
	box(Vector3(3, 52, 40), mat(1, "2c1a14", "1c110d"), Vector3(x - 9, y + 26, z))
	box(Vector3(16, 66, 44), brick, Vector3(x - 3, y + 88, z))
	box(Vector3(27, 3.4, 74), mat(0, "5b3820", "3d2414", .4), Vector3(x + 1, y + 53.5, z))
	box(Vector3(38, 2.4, 76), stone, Vector3(x + 7, y + 1.2, z))
	for s: float in [-1, 1]:
		cyl(1.0, 1.0, 9, brass, Vector3(x + 9.5, y + 6, z + s * 10))
		put(_sphere(1.6), brass, Vector3(x + 9.5, y + 11.5, z + s * 10))
	var log_ := mat(0, "3a2416", "1c110b", .9)
	log_.set_shader_parameter("ember", 1.6)
	for i in 5:
		cyl(2.0, 1.8, 24, log_, Vector3(x + 1 + (i % 2) * 4 - i * .5, y + 4.5 + (i / 2) * 3.2, z), Vector3(90, i * 23 - 40, 0))
	for i in 6:
		var q := QuadMesh.new()
		q.size = Vector2(17 - i, 21 - i * 1.6)
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/flame.gdshader")
		m.set_shader_parameter("phase", i * 3.7)
		put(q, m, Vector3(x + 2 + i * .9, y + 13, z + (i % 3 - 1) * 5.0), Vector3(0, 72 + i * 7, 0))
	fire = OmniLight3D.new()
	fire.position = Vector3(x + 20, y + 24, z)
	fire.light_color = Color(1.0, .46, .16)
	fire.omni_range = 135
	fire.omni_attenuation = .9
	fire.light_energy = 6.0
	add_child(fire)
	# on the mantel: clock, candles, a framed map
	box(Vector3(5, 9, 11), mat(0, "3a2011", "2a160b", .3), Vector3(x + 5, y + 59.7, z))
	cyl(3.4, 3.4, .6, plain("efe6cf", .4), Vector3(x + 7.8, y + 60.3, z), Vector3(0, 0, 90))
	for s: float in [-26, -22, 24]:
		cyl(1.1, 1.1, 7, plain("e9dfc6", .6), Vector3(x + 5, y + 58.7, z + s))
		put(_sphere(.8), plain("ffb04a", .5, 0, 5), Vector3(x + 5, y + 63.2, z + s), Vector3.ZERO, Vector3(.7, 1.5, .7))
	box(Vector3(1, 25, 34), dark_frame(), Vector3(x + 5.6, y + 82, z))
	box(Vector3(1, 21, 30), mat(2, "b7a578", "96834f"), Vector3(x + 6.0, y + 82, z))
func dark_frame() -> Material:
	return plain("2c1a0e", .35)
func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	s.radial_segments = 20
	s.rings = 10
	return s

func _couch(cloth: Material, dark: Material) -> void:
	var c := Vector3(8, FLOOR, -84)
	put(soft(Vector3(98, 12, 34), 3), cloth, c + Vector3(0, 10, 0))
	put(soft(Vector3(98, 34, 11), 4.5), cloth, c + Vector3(0, 24, -14), Vector3(-7, 0, 0))
	for i in 3:
		put(soft(Vector3(27, 7.5, 27), 3), cloth, c + Vector3((i - 1) * 27.6, 18.4, 3))
		put(soft(Vector3(27, 20, 8), 3.6), cloth, c + Vector3((i - 1) * 27.6, 29, -8), Vector3(-12, 0, 0))
	for s: float in [-1, 1]:
		put(soft(Vector3(11, 25, 34), 4.5), cloth, c + Vector3(s * 46.5, 16.5, 1))
		for z: float in [-13, 13]:
			cyl(1.2, 1.7, 5, dark, c + Vector3(s * 43, 2.5, z))
	put(soft(Vector3(16, 16, 5), 2.4), mat(2, "b5762e", "8f5a22"), c + Vector3(-34, 27, -1), Vector3(-22, 12, 8))
	put(soft(Vector3(15, 15, 5), 2.4), mat(2, "8c2f27", "6e231d"), c + Vector3(35, 27, -1), Vector3(-22, -14, -6))
	put(soft(Vector3(24, 2.2, 38), 1), mat(2, "c9b78d", "a7946a"), c + Vector3(18, 22.8, 2), Vector3(0, 6, 0)) # folded blanket
	# armchair to the right
	var a := Vector3(98, FLOOR, -40)
	var hide := mat(2, "6b3a22", "532b18", .55)
	put(soft(Vector3(36, 12, 34), 3), hide, a + Vector3(0, 10, 0), Vector3(0, -62, 0))
	put(soft(Vector3(36, 40, 10), 4.5), hide, a + Vector3(12, 26, -6.5), Vector3(-8, -62, 0))
	put(soft(Vector3(24, 7, 25), 3), hide, a + Vector3(-1, 18, .5), Vector3(0, -62, 0))
	for s: float in [-1, 1]:
		put(soft(Vector3(9, 23, 34), 4), hide, a + Vector3(0, 15.5, 0) + Vector3(s * 17, 0, 0).rotated(Vector3.UP, deg_to_rad(-62)), Vector3(0, -62, 0))

func _tables(oak: Material, dark: Material, brass: Material) -> void:
	for t: Array in [[-60.0, -84.0], [76.0, -88.0]]: # side tables either end of the couch
		cyl(13, 13, 1.6, oak, Vector3(t[0], FLOOR + 22, t[1]))
		cyl(1.6, 1.6, 21, dark, Vector3(t[0], FLOOR + 11, t[1]))
		cyl(9, 7, 1.4, dark, Vector3(t[0], FLOOR + .8, t[1]))
	var l := Vector3(76, FLOOR + 23, -88)
	cyl(4, 3, 1.4, brass, l + Vector3(0, .8, 0))
	cyl(.8, .8, 17, brass, l + Vector3(0, 9, 0))
	cyl(9.5, 5.5, 11, plain("ffd694", .8, 0, 1.5), l + Vector3(0, 21, 0))
	var g := OmniLight3D.new()
	g.position = l + Vector3(0, 20, 6)
	g.light_color = Color(1, .76, .45)
	g.omni_range = 80
	g.light_energy = 2.6
	add_child(g)
	for i in 4:
		box(Vector3(12 - i, 1.7, 9 - i * .6), plain(["6b2b25", "2d4658", "7a6a35", "39503a"][i], .7), Vector3(-60, FLOOR + 23.7 + i * 1.75, -84), Vector3(0, i * 17 - 20, 0))
	# coffee table between couch and board, with a tea tray
	box(Vector3(56, 2, 18), oak, Vector3(8, FLOOR + 17, -54))
	for x: float in [-25, 25]:
		for z: float in [-6.5, 6.5]:
			box(Vector3(2, 16, 2), dark, Vector3(8 + x, FLOOR + 8, -54 + z))
	_mug(Vector3(-4, FLOOR + 18, -54), "d8cfb8", 1.5)
	box(Vector3(15, 1.4, 11), plain("28415a", .6), Vector3(20, FLOOR + 18.7, -54), Vector3(0, 14, 0))

func _mug(at: Vector3, col: String, s := 1.0) -> void:
	cyl(2.0 * s, 2.2 * s, 4.6 * s, plain(col, .25), at + Vector3(0, 2.3 * s, 0))
	cyl(1.9 * s, 1.9 * s, .1, plain("2a150a", .15), at + Vector3(0, 4.62 * s, 0))
	var t := TorusMesh.new()
	t.inner_radius = 1.0 * s
	t.outer_radius = 1.55 * s
	put(t, plain(col, .25), at + Vector3(2.5 * s, 2.4 * s, 0), Vector3(90, 0, 0))

func _clutter(brass: Material) -> void: # what players leave on the table edge
	var y := TOP
	_mug(Vector3(45.5, y, -17), "a33b2c")
	_mug(Vector3(-46.5, y, 20), "d8cfb8")
	var die := BoxMesh.new()
	die.size = Vector3.ONE * 1.5
	for d: Array in [[43, 6, 20, "c9302a"], [45.4, 8.2, 50, "c9302a"], [43.6, 10.4, 8, "efe9d8"], [-44, -4, 33, "efe9d8"], [-46, -1.6, 66, "3b6f3a"]]:
		put(soft(Vector3.ONE * 1.7, .3), plain(d[3], .3), Vector3(d[0], y + .85, d[1]), Vector3(0, d[2], 0))
		for i in 5:
			put(_sphere(.17), plain("1b1714" if d[3] == "efe9d8" else "f3ecda", .5), Vector3(d[0], y + 1.66, d[1]) + Vector3([-.42, .42, 0, -.42, .42][i], 0, [-.42, -.42, 0, .42, .42][i]).rotated(Vector3.UP, deg_to_rad(d[2])))
	box(Vector3(9, .9, 12.5), plain("4c5a30", .6), Vector3(-46.5, y + .45, 7), Vector3(0, 9, 0))
	box(Vector3(6.5, .06, 2.4), plain("e3d7a8", .7), Vector3(-46.9, y + .94, 4.4), Vector3(0, 9, 0))
	box(Vector3(6.5, .06, .5), plain("c9b06a", .7), Vector3(-46.2, y + .94, 9.4), Vector3(0, 9, 0))
	cyl(2.4, 2.4, 1.3, plain("e2b51f", .35), Vector3(46, y + .65, 20))
	box(Vector3(11, .06, 1), plain("ecd34f", .5), Vector3(40, y + .06, 29), Vector3(0, 0, 0))
	for i in 3:
		cyl(1.25, 1.25, 2.6, plain(["5f7a3a", "b98d4e", "7c2d22"][i], .35), Vector3(-42 + i * 3.4, y + 1.3, 30))
		cyl(1.3, 1.3, .7, plain("ece8df", .4), Vector3(-42 + i * 3.4, y + 2.9, 30))
	for i in 2:
		cyl(.22, .3, 12, plain(["b5402c", "2f5573"][i], .4), Vector3(-27 + i * 2, y + .35, 30 + i), Vector3(0, 76 + i * 21, 90))
		box(Vector3(9, .08, 13), plain("efe8d5", .8), Vector3(20, y + .05, -30.5), Vector3(0, 84, 0))
		box(Vector3(9, .08, 13), plain("e6ddc4", .8), Vector3(28, y + .1, -30.2), Vector3(0, 97, 0))

func _process(_dt: float) -> void:
	var t := Time.get_ticks_msec() * .001
	fire.light_energy = 6.0 + sin(t * 9.0) * .5 + sin(t * 23.0 + 1.0) * .45 + sin(t * 3.7) * .5
	fire.position.y = FLOOR + 24 + sin(t * 7.0) * .6

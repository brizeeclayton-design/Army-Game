class_name Fx
extends Node3D
## Smoke, fire, flashes, tracers and flying debris. Everything is a small solid or a billboard, drawn in four batches.

class P:
	var kind := 0 # 0 puff, 1 flash, 2 chunk, 3 tracer
	var p := Vector3.ZERO
	var v := Vector3.ZERO
	var t := 0.0
	var life := 1.0
	var s0 := .2
	var s1 := 1.0
	var col := Color.WHITE
	var heat := 0.0
	var drag := 1.0
	var grav := 0.0
	var rot := 0.0
	var seed_ := 0.0
	var b := Basis.IDENTITY
	var star := 0.0

const CAP := [900, 240, 420, 200]
var map: BattleMap
var parts: Array = [[], [], [], []]  ## live particles first, then spent ones waiting to be used again
var live := [0, 0, 0, 0]
var sight: Array[Plane] = []         ## edges of the picture, widened so off-screen smoke still casts its shadow
var multi: Array[MultiMesh] = []
var lamps: Array[OmniLight3D] = []
var lamp_i := 0

func _ready() -> void:
	var puff := SphereMesh.new()
	puff.radius = 1.0
	puff.height = 2.0
	puff.radial_segments = 10
	puff.rings = 6
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var chunk := BoxMesh.new()
	chunk.size = Vector3(1, .7, .8)
	var trace := BoxMesh.new()
	trace.size = Vector3(.045, .045, 1)
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(2.2, 1.6, .8)
	var dirt := StandardMaterial3D.new()
	dirt.vertex_color_use_as_albedo = true
	dirt.roughness = .8
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/puff.gdshader")
	var fm := ShaderMaterial.new()
	fm.shader = preload("res://shaders/flash.gdshader")
	for i in 4:
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_colors = true
		m.use_custom_data = true
		m.mesh = [puff, quad, chunk, trace][i]
		m.instance_count = CAP[i]
		m.visible_instance_count = 0
		var n := MultiMeshInstance3D.new()
		n.multimesh = m
		n.material_override = [sm, fm, dirt, hot][i]
		n.custom_aabb = AABB(Vector3(-60, -10, -40), Vector3(120, 60, 80))
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if i == 0 or i == 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		multi.append(m)
	for i in 4:
		var l := OmniLight3D.new()
		l.omni_range = 12
		l.light_color = Color(1, .6, .25)
		l.light_energy = 0
		l.position = Vector3(0, -80, 0)
		add_child(l)
		lamps.append(l)

func clear() -> void:
	live.fill(0)
func add(kind: int, p: Vector3, v: Vector3, life: float, s0: float, s1: float, col: Color) -> P:
	var a: Array = parts[kind]
	var n: int = live[kind]
	var q: P
	if n >= CAP[kind]: # full: the oldest makes way
		q = a.pop_front()
		a.insert(n - 1, q)
	else:
		if n < a.size():
			q = a[n]
		else:
			q = P.new()
			a.append(q)
		live[kind] = n + 1
	q.kind = kind
	q.p = p
	q.v = v
	q.life = life
	q.s0 = s0
	q.s1 = s1
	q.col = col
	q.rot = randf() * TAU
	q.seed_ = randf()
	q.t = 0.0
	q.heat = 0.0
	q.drag = 1.0
	q.grav = 0.0
	q.star = 0.0
	q.b = Basis.IDENTITY
	return q
func lamp(p: Vector3, e: float) -> void:
	var l := lamps[lamp_i % 4]
	lamp_i += 1
	l.position = p
	l.light_energy = maxf(l.light_energy, e)
static func rnd(k := 1.0) -> Vector3:
	return Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * k

func muzzle(p: Vector3, size := .45) -> void:
	var f := add(1, p, Vector3.ZERO, .08, size, size * 1.5, Color(1.0, .72, .3) * 2.0)
	f.star = 1.0 + randf() * 6.0
	add(0, p, Vector3(0, .5, 0) + rnd(.25), .5, .06, .17, Color(.75, .73, .7))
func tracer(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var l := d.length()
	if l < .5:
		return
	var q := add(3, a, d / l * 75.0, l / 75.0, 1, 1, Color.WHITE)
	q.b = Basis.looking_at(-d / l) * Basis.from_scale(Vector3(1, 1, minf(2.6, l * .5)))
func dirt(p: Vector3, n := 3, k := 1.0) -> void:
	for i in n:
		var q := add(2, p, Vector3(randf_range(-1, 1), randf_range(1.5, 3.5), randf_range(-1, 1)) * k, .8, .07, .05, Color("3b2a1c"))
		q.grav = 9.0
func chips(p: Vector3, col: Color, n := 5, k := 1.0) -> void:
	for i in n:
		var q := add(2, p, (rnd(2.4) + Vector3(0, 3, 0)) * k, 2.5, randf_range(.07, .16), .07, col)
		q.grav = 9.8
func puff(p: Vector3, size: float, col: Color, n := 3, rise := .8, life := 1.4) -> void:
	for i in n:
		var q := add(0, p + rnd(size * .5), Vector3(0, rise, 0) + rnd(.5), life * randf_range(.7, 1.3), size * .25, size * randf_range(.6, 1.1), col)
		q.drag = 1.5

func boom(p: Vector3, r: float, kind: String, wet: bool) -> void:
	var small := kind == "grenade" or kind == "small"
	var k := r * (.75 if small else 1.0)
	add(1, p + Vector3(0, .5, 0), Vector3.ZERO, .16, k * 1.4, k * 2.4, Color(1.0, .75, .4) * 2.4)
	lamp(p + Vector3(0, 1.6, 0), 5.0 + r * 3.0)
	for i in int(5 + k * 4): # fireball that cools to soot
		var q := add(0, p + rnd(k * .22) + Vector3(0, .3, 0), (rnd(1.0) + Vector3(0, 1.1, 0)) * k * 1.5, randf_range(.35, .7), k * .16, k * randf_range(.3, .5), Color(.12, .1, .09))
		q.heat = 1.0
		q.drag = 3.0
	for i in int(5 + k * 5): # smoke column
		var q := add(0, p + rnd(k * .3) + Vector3(0, .4, 0), Vector3(randf_range(-.5, .7), randf_range(1.0, 3.1), randf_range(-.5, .5)) * sqrt(k), randf_range(1.4, 3.3), k * .15, k * randf_range(.34, .72), Color(.16, .145, .13).lerp(Color(.42, .39, .36), randf()))
		q.drag = 1.3
	for i in int(6 + k * 8): # thrown earth
		var a := randf() * TAU
		var s := randf_range(1.2, 3.4) * sqrt(k)
		var q := add(2, p + Vector3(0, .2, 0), Vector3(cos(a) * s, randf_range(4, 9.5) * sqrt(k) * .8, sin(a) * s), 2.6, randf_range(.07, .24) * minf(1.4, k * .7), .1, Color("2e2017").lerp(Color("5b432d"), randf()) if not wet else Color("5d7470"))
		q.grav = 13.0
	for i in 9:
		var a := i / 9.0 * TAU
		var q := add(0, p + Vector3(cos(a) * .3, .15, sin(a) * .3), Vector3(cos(a), .06, sin(a)) * k * 3.0, .8, k * .1, k * .3, Color(.36, .29, .22))
		q.drag = 4.0

func bolt(p: Vector3) -> void:
	var at := p + Vector3(randf_range(-6, 6), 46, randf_range(-6, 6))
	for i in 15:
		var n := at.lerp(p, (i + 1.0) / 15.0) + (rnd(1.6) if i < 14 else Vector3.ZERO)
		var d := n - at
		var q := add(3, (at + n) * .5, Vector3.ZERO, .42, 1, 1, Color.WHITE)
		q.b = Basis.looking_at(d.normalized()) * Basis.from_scale(Vector3(6, 6, d.length()))
		if i % 2:
			add(1, n, Vector3.ZERO, .4, 1.6, .4, Color(.55, .7, 1.0) * 1.6)
		at = n
	add(1, p + Vector3(0, 1, 0), Vector3.ZERO, .5, 9, 3, Color(.6, .75, 1.0) * 2.0)
	lamp(p + Vector3(0, 4, 0), 30.0)

func step(dt: float) -> void:
	for l in lamps:
		l.light_energy *= exp(-dt * 7.0)
	for kind in 4:
		var a: Array = parts[kind]
		var m := multi[kind]
		var w := 0
		var shown := 0
		for i: int in live[kind]:
			var q: P = a[i]
			q.t += dt
			if q.t >= q.life:
				continue
			q.v *= exp(-q.drag * dt) if kind == 0 else 1.0
			q.v.y -= q.grav * dt
			q.p += q.v * dt
			if w != i: # keeps the living in order, because smoke is drawn oldest first
				a[i] = a[w]
				a[w] = q
			w += 1
			var f := q.t / q.life
			var s := 1.0
			var b := q.b
			match kind:
				0:
					s = lerpf(q.s0, q.s1, 1.0 - pow(1.0 - f, 2.6)) * (1.0 if f < .55 else 1.0 - smoothstep(.55, 1.0, f))
					q.heat = maxf(0.0, q.heat - dt * 2.6)
					b = Basis(Vector3.UP, q.rot).scaled(Vector3.ONE * maxf(s, .001))
				1:
					s = lerpf(q.s0, q.s1, f)
					b = Basis.from_scale(Vector3.ONE * s)
				2:
					if map:
						var g := map.height(Vector2(q.p.x, q.p.z)) if absf(q.p.x) < 36 and absf(q.p.z) < 22 else -2.9
						if q.p.y < g + .04 and q.v.y < 0.0:
							q.p.y = g + .04
							q.v = Vector3(q.v.x * .4, -q.v.y * .25, q.v.z * .4)
						else:
							q.rot += dt * 9.0 * (q.seed_ + .3)
					b = Basis(Vector3(q.seed_, 1, .5).normalized(), q.rot).scaled(Vector3.ONE * q.s0 * (1.0 if f < .8 else (1.0 - f) * 5.0))
			var hid := false
			for e in sight:
				if e.distance_to(q.p) > 14.0:
					hid = true
					break
			if hid:
				continue
			m.set_instance_transform(shown, Transform3D(b, q.p))
			var c := q.col
			if kind == 1:
				c.a = 1.0 - f
			m.set_instance_color(shown, c)
			m.set_instance_custom_data(shown, Color(q.star if kind == 1 else q.heat, q.seed_, 0))
			shown += 1
		live[kind] = w
		m.visible_instance_count = shown

## Draws one speck of everything, so the browser prepares each effect while loading and not at the first shot.
func warm_up() -> void:
	for kind in 4:
		add(kind, Vector3.ZERO, Vector3.ZERO, .2, .001, .001, Color(0, 0, 0, 0)).b = Basis.from_scale(Vector3.ONE * .001)

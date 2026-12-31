class_name Kit
extends RefCounted
## Kitbashing toolbox. Glue simple bevelled parts together, then build() bakes them into one rigid mesh
## with cavity shading and dry-brushed edges stored in the vertex colours.
## Vertex colour alpha: 1 = moulded in the army's plastic colour, 0 = painted in its own colour.

const EDGE := 1.5            ## how bright bevels are dry-brushed
var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var blobs: Array[Vector4] = []   ## rough sphere per part, used for cavity shading
var owner := PackedInt32Array()
var paint := Color(1, 1, 1, 1)
var xf := Transform3D.IDENTITY
var shade := 1.0            ## how deep the cavity shading goes

func color(col: Color) -> Kit:
	var l := col.srgb_to_linear()
	paint = Color(l.r, l.g, l.b, 0.0)
	return self
func plastic(tone := 1.0) -> Kit:
	paint = Color(tone, tone, tone, 1.0)
	return self

func _tri(a: Vector3, b: Vector3, d: Vector3, na: Vector3, nb: Vector3, nd: Vector3, tone: float) -> void:
	if (b - a).cross(d - a).dot(na + nb + nd) > 0.0:
		var q := b
		b = d
		d = q
		q = nb
		nb = nd
		nd = q
	var col := Color(paint.r * tone, paint.g * tone, paint.b * tone, paint.a)
	for i in 3:
		v.append(xf * [a, b, d][i])
		n.append((xf.basis * [na, nb, nd][i]).normalized())
		c.append(col)
		owner.append(blobs.size())

func _quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, nn: Vector3, tone := 1.0) -> void:
	_tri(a, b, d, nn, nn, nn, tone)
	_tri(a, d, e, nn, nn, nn, tone)

func _blob(center: Vector3, r: float) -> void:
	var p := xf * center
	blobs.append(Vector4(p.x, p.y, p.z, r * xf.basis.get_scale().x))

func box(size: Vector3, at: Vector3, rot := Vector3.ZERO, bevel := .03) -> Kit:
	var keep := xf
	xf = xf * Transform3D(Basis.from_euler(rot * PI / 180.0), at)
	var h := size * .5
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * .6)
	var i := h - Vector3.ONE * b
	for ax in 3:
		var u := Vector3.ZERO
		u[(ax + 1) % 3] = 1.0
		var w := Vector3.ZERO
		w[(ax + 2) % 3] = 1.0
		var a := Vector3.ZERO
		a[ax] = 1.0
		var iu := i[(ax + 1) % 3]
		var iw := i[(ax + 2) % 3]
		for s: float in [-1.0, 1.0]:
			var o := a * h[ax] * s
			_quad(o + u * iu + w * iw, o - u * iu + w * iw, o - u * iu - w * iw, o + u * iu - w * iw, a * s)
			for s2: float in [-1.0, 1.0]: # bevel strips between faces ax and ax+1
				var p1 := a * h[ax] * s + u * iu * s2
				var p2 := a * i[ax] * s + u * h[(ax + 1) % 3] * s2
				_quad(p1 + w * iw, p1 - w * iw, p2 - w * iw, p2 + w * iw, (a * s + u * s2).normalized(), EDGE)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var k := Vector3(sx, sy, sz)
				_tri(k * Vector3(h.x, i.y, i.z), k * Vector3(i.x, h.y, i.z), k * Vector3(i.x, i.y, h.z), k.normalized(), k.normalized(), k.normalized(), EDGE * 1.1)
	_blob(Vector3.ZERO, (size.x + size.y + size.z) / 6.0)
	xf = keep
	return self

## Spun profile. pts are (radius, height); edges marks which rings get the bright brush.
func lathe(pts: Array, at: Vector3, seg := 12, rot := Vector3.ZERO, bright := [], squash := Vector3.ONE) -> Kit:
	var keep := xf
	xf = xf * Transform3D(Basis.from_euler(rot * PI / 180.0).scaled_local(squash), at)
	for k in pts.size() - 1:
		var p: Vector2 = pts[k]
		var q: Vector2 = pts[k + 1]
		var d := q - p
		var nr := Vector2(d.y, -d.x).normalized()
		var tone := EDGE if k in bright else 1.0
		for s in seg:
			var a := TAU * s / seg
			var b := TAU * (s + 1) / seg
			var ca := Vector3(cos(a), 0, sin(a))
			var cb := Vector3(cos(b), 0, sin(b))
			var na := ca * nr.x + Vector3.UP * nr.y
			var nb := cb * nr.x + Vector3.UP * nr.y
			if p.x > .0001:
				_tri(ca * p.x + Vector3.UP * p.y, cb * p.x + Vector3.UP * p.y, ca * q.x + Vector3.UP * q.y, na, nb, na, tone)
			if q.x > .0001:
				_tri(cb * p.x + Vector3.UP * p.y, cb * q.x + Vector3.UP * q.y, ca * q.x + Vector3.UP * q.y, nb, nb, na, tone)
	var r := 0.0
	var lo := 1e9
	var hi := -1e9
	for p: Vector2 in pts:
		r = maxf(r, p.x)
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	_blob(Vector3.UP * (lo + hi) * .5, (r * 2.0 + (hi - lo) * .5) / 3.0)
	xf = keep
	return self

func ball(at: Vector3, r: Vector3, seg := 8, rings := 5, rot := Vector3.ZERO) -> Kit:
	var pts := []
	for i in rings + 1:
		var a := PI * i / rings
		pts.append(Vector2(sin(a), -cos(a)))
	return lathe(pts, at, seg, rot, [], r)

func rod(a: Vector3, b: Vector3, ra: float, rb := -1.0, seg := 7) -> Kit:
	if rb < 0.0:
		rb = ra
	var d := b - a
	var l := d.length()
	var up := d / l
	var side := up.cross(Vector3.RIGHT if absf(up.x) < .9 else Vector3.BACK).normalized()
	var keep := xf
	xf = xf * Transform3D(Basis(side, up, side.cross(up)), a)
	var e := minf(ra, rb) * .35
	lathe([Vector2(0, 0), Vector2(ra - e, 0), Vector2(ra, e), Vector2(rb, l - e), Vector2(rb - e, l), Vector2(0, l)], Vector3.ZERO, seg, Vector3.ZERO, [1, 3])
	xf = keep
	return self

## Slab with a (z, y) outline, width along x.
func prism(outline: Array, width: float, x := 0.0, bevel := .05) -> Kit:
	var mid := Vector2.ZERO
	for p: Vector2 in outline:
		mid += p
	mid /= outline.size()
	var h := width * .5
	var m := outline.size()
	for i in m:
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % m]
		var nn := Vector2((b - a).y, -(b - a).x).normalized()
		if nn.dot((a + b) * .5 - mid) < 0:
			nn = -nn
		var n3 := Vector3(0, nn.y, nn.x)
		var ia := a + (mid - a).normalized() * bevel
		var ib := b + (mid - b).normalized() * bevel
		_quad(Vector3(x - h + bevel, a.y, a.x), Vector3(x + h - bevel, a.y, a.x), Vector3(x + h - bevel, b.y, b.x), Vector3(x - h + bevel, b.y, b.x), n3)
		for s: float in [-1.0, 1.0]:
			_quad(Vector3(x + s * (h - bevel), a.y, a.x), Vector3(x + s * (h - bevel), b.y, b.x), Vector3(x + s * h, ib.y, ib.x), Vector3(x + s * h, ia.y, ia.x), (n3 + Vector3(s, 0, 0)).normalized(), EDGE)
			_tri(Vector3(x + s * h, mid.y, mid.x), Vector3(x + s * h, ia.y, ia.x), Vector3(x + s * h, ib.y, ib.x), Vector3(s, 0, 0), Vector3(s, 0, 0), Vector3(s, 0, 0), 1.0)
	_blob(Vector3(x, mid.y, mid.x), width * .5)
	return self

func plinth(rx: float, rz := -1.0) -> Kit:
	if rz < 0:
		rz = rx
	var keep := paint
	plastic(.8)
	lathe([Vector2(0, 0), Vector2(.97, 0), Vector2(1, .03), Vector2(.93, .13), Vector2(.86, .165), Vector2(0, .165)], Vector3.ZERO, 24, Vector3.ZERO, [2, 3], Vector3(rx, 1, rz))
	color(Color("6b5a3c"))
	var g := RandomNumberGenerator.new()
	g.seed = 7
	for i in int(9 * rx): # grit glued on top
		var a := g.randf() * TAU
		var q := sqrt(g.randf()) * .72
		ball(Vector3(cos(a) * q * rx, .165, sin(a) * q * rz), Vector3(.09, .035, .08) * g.randf_range(.6, 1.5), 5, 3)
	paint = keep
	return self

func build() -> ArrayMesh:
	for i in v.size():
		var occ := 0.0
		for k in blobs.size():
			if k == owner[i]:
				continue
			var b := blobs[k]
			var d := Vector3(b.x, b.y, b.z) - v[i]
			var l := d.length()
			if l > b.w * 3.0:
				continue
			occ += maxf(0.0, n[i].dot(d) / maxf(l, .001) + .15) * clampf(b.w * b.w / maxf(l * l, .001), 0.0, .8) * .17 * shade
		var ao := clampf(1.05 - occ, .34, 1.0) * lerpf(.8, 1.0, clampf(n[i].y * .5 + .7, 0.0, 1.0))
		c[i] = Color(c[i].r * ao, c[i].g * ao, c[i].b * ao, c[i].a)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	# colours above 1 would clip, so store at half strength and double in the shader
	for i in c.size():
		c[i] = Color(c[i].r * .5, c[i].g * .5, c[i].b * .5, c[i].a)
	arr[Mesh.ARRAY_COLOR] = c
	# share identical corners between triangles: same picture, less than half the work for the graphics card
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	st.index()
	st.optimize_indices_for_cache()
	return st.commit()

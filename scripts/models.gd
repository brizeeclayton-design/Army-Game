class_name Models
extends RefCounted
## Every miniature on the table, kitbashed from Kit parts. Models face +Z.

static var cache := {}
const STEEL := Color("6c7075")
const WOOD := Color("7a5b3a")
const BAG := Color("a08d63")

## Every model, built ahead of time by tools/bake_models.gd, because building them takes seconds in a browser.
const READY := "res://assets/models.res"
static var loaded := false

static func get_mesh(type: String) -> ArrayMesh:
	if not loaded:
		loaded = true
		if ResourceLoader.exists(READY):
			var r := load(READY)
			if not OS.has_feature("editor") or r.get_meta("recipe", "") == recipe(): # ignored once models.gd or kit.gd changes
				cache = r.get_meta("meshes").duplicate()
	if not cache.has(type):
		cache[type] = make(type)
	return cache[type]
static func make(type: String) -> ArrayMesh:
	var k := Kit.new()
	Callable(Models, "_" + type).call(k)
	return k.build()
static func recipe() -> String:
	var s := ""
	for f in ["models", "kit"]:
		s += FileAccess.get_file_as_string("res://scripts/%s.gd" % f).replace("\r", "")
	return s.md5_text()

## A soldier. pose: stand, run, kneel. hr / hl: hand positions. hat: brodie, stahl, cap, hood, none
static func _man(k: Kit, pose := "stand", hr := Vector3(.12, 1.12, .3), hl := Vector3(-.1, 1.2, .55), hat := "helmet", pack := true) -> void:
	k.plastic()
	var hip := Vector3(0, .88, 0)
	var chest := Vector3(0, 1.28, .05)
	var head := Vector3(0, 1.58, .09)
	var kr := Vector3(.17, .55, .05)
	var kl := Vector3(-.17, .56, .14)
	var fr := Vector3(.2, .22, -.12)
	var fl := Vector3(-.2, .22, .16)
	match pose:
		"run":
			hip = Vector3(0, .92, 0)
			chest = Vector3(0, 1.3, .18)
			head = Vector3(0, 1.58, .3)
			kr = Vector3(.14, .62, .3)
			fr = Vector3(.15, .3, .16)
			kl = Vector3(-.14, .6, -.16)
			fl = Vector3(-.15, .32, -.46)
		"kneel":
			hip = Vector3(0, .56, -.08)
			chest = Vector3(0, .98, 0)
			head = Vector3(0, 1.28, .06)
			kr = Vector3(.2, .24, .12)
			fr = Vector3(.2, .24, -.32)
			kl = Vector3(-.2, .58, .3)
			fl = Vector3(-.2, .22, .34)
	k.rod(hip + Vector3(.11, .02, 0), kr, .135, .105)
	k.rod(kr, fr + Vector3(0, .06, -.02), .1, .085)
	k.rod(hip + Vector3(-.11, .02, 0), kl, .135, .105)
	k.rod(kl, fl + Vector3(0, .06, -.02), .1, .085)
	k.box(Vector3(.16, .13, .32), fr + Vector3(0, 0, .06))
	k.box(Vector3(.16, .13, .32), fl + Vector3(0, 0, .06))
	var up := (chest - hip).normalized()
	var tilt := Vector3(rad_to_deg(atan2(up.z, up.y)), 0, 0)
	k.box(Vector3(.44, .5, .27), hip.lerp(chest, .62), tilt, .06)             # tunic
	k.lathe([Vector2(.25, -.02), Vector2(.2, .2)], hip + Vector3(0, -.1, 0), 9, tilt, [], Vector3(1, 1, .75)) # skirt of the coat
	k.box(Vector3(.47, .07, .3), hip + up * .12, tilt, .02)                    # belt
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(.12, .12, .08), hip + up * .12 + Vector3(s * .12, 0, .16), tilt, .02)
	if pack:
		k.box(Vector3(.34, .34, .17), hip.lerp(chest, .8) - Vector3(0, 0, .21), tilt, .04)
		k.rod(chest + Vector3(-.2, .1, -.22), chest + Vector3(.2, .1, -.22), .07)
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var hand: Vector3 = hr if i == 0 else hl
		var sh := chest + Vector3(.25 * s, .1, 0)
		var el := sh.lerp(hand, .5) + Vector3(.1 * s, -.13, -.04)
		k.ball(sh, Vector3.ONE * .11, 7, 4)
		k.rod(sh, el, .095, .08)
		k.rod(el, hand, .08, .065)
		k.ball(hand, Vector3.ONE * .075, 6, 4)
	k.rod(chest + Vector3(0, .12, .02), head, .075)
	k.ball(head, Vector3(.135, .165, .145), 9, 6)
	k.box(Vector3(.05, .06, .06), head + Vector3(0, -.01, .145))
	match hat:
		"helmet":
			k.lathe([Vector2(.27, -.015), Vector2(.275, .01), Vector2(.18, .05), Vector2(.165, .11), Vector2(.1, .175), Vector2(0, .195)], head + Vector3(0, .05, 0), 12, tilt * .4, [0, 1])
		"cap":
			k.lathe([Vector2(.15, 0), Vector2(.16, .07), Vector2(.21, .12), Vector2(.2, .16), Vector2(0, .18)], head + Vector3(0, .07, 0), 12, tilt * .3, [2])
			k.box(Vector3(.2, .03, .12), head + Vector3(0, .09, .17), Vector3(18, 0, 0), .01)
		"hood":
			k.lathe([Vector2(.21, -.2), Vector2(.19, .05), Vector2(.12, .18), Vector2(0, .22)], head, 9, Vector3(-8, 0, 0))
			k.lathe([Vector2(.36, -.5), Vector2(.24, 0)], chest + Vector3(0, .15, -.03), 9, tilt)
		"bare":
			k.box(Vector3(.26, .1, .26), head + Vector3(0, .12, -.02), Vector3.ZERO, .05)

static func _gun(k: Kit, a: Vector3, b: Vector3, thick := .035, bayonet := true) -> void:
	var d := (b - a).normalized()
	k.rod(a, a + (b - a) * .45, thick * 1.7, thick * 1.3, 6)
	k.rod(a + (b - a) * .4, b, thick, thick * .8, 6)
	k.rod(a - d * .02, a - d * .22 + Vector3(0, -.05, 0), thick * 1.5, thick * 2.4, 6)
	if bayonet:
		k.rod(b, b + d * .22, .016, .006, 4)

static func _rifle(k: Kit) -> void:
	k.plinth(.55)
	_man(k, "stand", Vector3(.1, 1.24, .2), Vector3(-.06, 1.3, .52))
	_gun(k, Vector3(.1, 1.3, .16), Vector3(-.02, 1.36, 1.0))
static func _grenadier(k: Kit) -> void:
	k.plinth(.55)
	_man(k, "kneel", Vector3(.12, .86, .2), Vector3(-.04, 1.08, .42))
	_gun(k, Vector3(.12, .8, .12), Vector3(-.02, 1.42, .74), .035, false)
	k.lathe([Vector2(.04, 0), Vector2(.075, .05), Vector2(.075, .17), Vector2(0, .24)], Vector3(-.03, 1.4, .72), 8, Vector3(45, 0, 0), [0])
	k.box(Vector3(.2, .16, .24), Vector3(.3, .3, .16), Vector3(0, 20, 0))
static func _raider(k: Kit) -> void:
	k.plinth(.55)
	_man(k, "run", Vector3(.26, 1.2, .52), Vector3(-.42, 1.62, -.1))
	_gun(k, Vector3(.24, 1.2, .4), Vector3(.12, 1.26, .92), .042, false)
	k.lathe([Vector2(.08, 0), Vector2(.085, .03), Vector2(.085, .06), Vector2(.08, .08)], Vector3(.19, 1.18, .66), 9, Vector3(0, 0, -90))
	k.rod(Vector3(-.42, 1.6, -.1), Vector3(-.44, 1.84, -.16), .025)
	k.rod(Vector3(-.44, 1.82, -.16), Vector3(-.45, 1.98, -.2), .06)
static func _lmg(k: Kit) -> void:
	k.plinth(.6)
	_man(k, "stand", Vector3(.16, 1.02, .16), Vector3(-.1, 1.06, .5))
	k.rod(Vector3(.12, 1.06, .2), Vector3(0, 1.14, 1.06), .075, .07, 9)
	k.lathe([Vector2(0, 0), Vector2(.15, 0), Vector2(.15, .06), Vector2(0, .06)], Vector3(.07, 1.17, .5), 12, Vector3(5, 0, 0), [1])
	k.rod(Vector3(.14, 1.04, .16), Vector3(.2, .94, -.14), .05, .07)
static func _mg(k: Kit) -> void:
	k.plinth(.78)
	k.xf = Transform3D(Basis(Vector3.UP, .15), Vector3(.12, 0, -.28))
	_man(k, "kneel", Vector3(.1, .92, .3), Vector3(-.1, .92, .3))
	k.xf = Transform3D(Basis(Vector3.UP, -.5).scaled(Vector3.ONE * .95), Vector3(-.42, 0, -.12))
	_man(k, "kneel", Vector3(.2, .8, .4), Vector3(-.08, .74, .42), "helmet", false)
	k.xf = Transform3D.IDENTITY
	k.rod(Vector3(.06, .84, .02), Vector3(.03, .84, .34), .06)
	k.rod(Vector3(.03, .84, .3), Vector3(.0, .86, .86), .095, .09, 10)
	k.rod(Vector3(0, .86, .86), Vector3(0, .86, .98), .035)
	for a: Vector3 in [Vector3(.32, .18, .6), Vector3(-.28, .18, .62), Vector3(.04, .18, -.06)]:
		k.rod(Vector3(.03, .78, .36), a, .035)
	k.box(Vector3(.18, .16, .26), Vector3(-.26, .28, .34), Vector3(0, 12, 0))
	k.box(Vector3(.2, .02, .06), Vector3(-.12, .8, .28), Vector3(0, 0, 18), .005)
static func _scout(k: Kit) -> void: # low crouch, binoculars up
	k.plinth(.55)
	_man(k, "kneel", Vector3(.08, 1.26, .3), Vector3(-.08, 1.26, .3), "bare")
	for s: float in [-1.0, 1.0]:
		k.rod(Vector3(s * .06, 1.29, .22), Vector3(s * .07, 1.29, .42), .05, .062)
	k.box(Vector3(.3, .22, .1), Vector3(-.28, .62, -.12), Vector3(10, 20, 0))
	k.rod(Vector3(.1, .5, -.36), Vector3(-.16, 1.24, -.3), .03, .025)
	k.color(Color("5b6a35"))
	for i in 5:
		k.rod(Vector3(-.36 + i * .05, .16, .3 - i * .03), Vector3(-.42 + i * .08, .55 + (i % 2) * .1, .34 - i * .02), .02, .006, 4)
static func _sniper(k: Kit) -> void:
	k.plinth(.55)
	_man(k, "kneel", Vector3(.1, 1.02, .16), Vector3(-.08, 1.05, .46), "hood", false)
	_gun(k, Vector3(.08, 1.1, .14), Vector3(-.02, 1.14, 1.16), .034, false)
	k.rod(Vector3(.05, 1.2, .2), Vector3(.03, 1.2, .52), .036)
	k.color(Color("5b6a35"))
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for i in 14:
		var a := r.randf() * TAU
		var p := Vector3(cos(a) * .24, .7 + r.randf() * .5, sin(a) * .24 - .06)
		k.rod(p, p + Vector3(cos(a) * .12, .1, sin(a) * .12), .022, .006, 4)
static func _guard(k: Kit) -> void: # watching, lantern held up, shotgun at the hip
	k.plinth(.55)
	_man(k, "stand", Vector3(.2, .98, .24), Vector3(-.4, 1.5, .34), "cap", false)
	_gun(k, Vector3(.2, 1.0, .1), Vector3(.12, 1.08, .74), .042, false)
	k.lathe([Vector2(.36, -.62), Vector2(.25, 0)], Vector3(0, 1.32, .02), 9)
	k.rod(Vector3(-.4, 1.5, .34), Vector3(-.4, 1.4, .36), .02)
	k.lathe([Vector2(.09, 0), Vector2(.1, .03), Vector2(.07, .05), Vector2(.07, .17), Vector2(.1, .19), Vector2(.03, .26)], Vector3(-.4, 1.14, .36), 8, Vector3.ZERO, [0, 4])
static func _engineer(k: Kit) -> void:
	k.plinth(.55)
	_man(k, "stand", Vector3(.2, 1.0, .36), Vector3(-.2, 1.0, .36))
	for s: float in [-1.0, 1.0]:
		k.rod(Vector3(s * .2, 1.0, .36), Vector3(-s * .05, 1.12, .72), .028)
	k.box(Vector3(.13, .13, .03), Vector3(0, 1.16, .8))
	k.rod(Vector3(.22, .62, -.3), Vector3(-.2, 1.5, -.33), .03)
	k.box(Vector3(.2, .28, .035), Vector3(-.27, 1.64, -.34), Vector3(0, 0, 26))
static func _flamer(k: Kit) -> void:
	k.plinth(.6)
	_man(k, "stand", Vector3(.2, 1.0, .3), Vector3(-.06, 1.04, .56), "helmet", false)
	k.rod(Vector3(.22, .98, .2), Vector3(-.04, 1.08, 1.0), .035)
	k.rod(Vector3(-.04, 1.08, .98), Vector3(-.05, 1.09, 1.12), .06, .045)
	for s: float in [-1.0, 1.0]:
		k.lathe([Vector2(0, 0), Vector2(.1, .03), Vector2(.13, .1), Vector2(.13, .5), Vector2(.1, .57), Vector2(0, .6)], Vector3(s * .14, .86, -.27), 10, Vector3.ZERO, [1, 3])
	k.rod(Vector3(.14, .9, -.3), Vector3(.36, .84, .02), .025)
	k.rod(Vector3(.36, .84, .02), Vector3(.2, .98, .26), .025)
static func _antitank(k: Kit) -> void:
	k.plinth(.62)
	_man(k, "kneel", Vector3(.12, .98, .14), Vector3(-.08, .98, .4))
	_gun(k, Vector3(.1, 1.04, .1), Vector3(0, .98, 1.5), .05, false)
	for s: float in [-1.0, 1.0]:
		k.rod(Vector3(.02, 1.0, .9), Vector3(s * .18, .18, .98 if s > 0 else .9), .024)
static func _officer(k: Kit) -> void:
	k.plinth(.55)
	_man(k, "stand", Vector3(.2, 1.42, .62), Vector3(-.3, .88, .12), "cap", false)
	k.rod(Vector3(.2, 1.44, .6), Vector3(.2, 1.5, .84), .032)
	k.rod(Vector3(-.3, .9, .12), Vector3(-.36, .3, .3), .024)
	k.rod(Vector3(-.2, 1.36, .16), Vector3(.2, .98, .17), .03)
static func _cavalry(k: Kit) -> void:
	k.plinth(.62, 1.05)
	k.plastic(.92)
	k.rod(Vector3(0, 1.12, -.6), Vector3(0, 1.14, .5), .3, .28, 10)
	k.ball(Vector3(0, 1.12, -.6), Vector3(.31, .32, .28))
	k.ball(Vector3(0, 1.12, .5), Vector3(.29, .32, .26))
	k.rod(Vector3(0, 1.22, .56), Vector3(0, 1.82, .96), .2, .13, 8)
	k.rod(Vector3(0, 1.88, .92), Vector3(0, 1.66, 1.34), .13, .08, 8)
	for s: float in [-1.0, 1.0]:
		k.rod(Vector3(s * .07, 1.96, .9), Vector3(s * .09, 2.1, .88), .04, .01, 5)
	for i in 6:
		k.box(Vector3(.06, .2, .14), Vector3(0, 1.42 + i * .1, .5 + i * .07), Vector3(35, 0, 0), .02)
	for l: Array in [[.17, .5, .95, .82], [-.17, .52, .78, .4], [.17, -.62, .4, -.5], [-.17, -.6, .5, -.86]]:
		var knee := Vector3(l[0], .66, lerpf(l[1], l[3], .55))
		k.rod(Vector3(l[0], 1.02, l[1]), knee, .12, .07)
		var foot := Vector3(l[0], .22 if l[2] < .6 else .42, l[3])
		k.rod(knee, foot, .062, .05)
		k.rod(foot + Vector3(0, .04, 0), foot + Vector3(0, -.06, .02), .06, .08)
	k.rod(Vector3(0, 1.28, -.84), Vector3(0, .8, -1.08), .07, .02)
	k.plastic()
	k.box(Vector3(.5, .08, .5), Vector3(0, 1.43, -.06), Vector3.ZERO, .03)
	k.xf = Transform3D(Basis.IDENTITY, Vector3(0, .62, -.08))
	_man(k, "none", Vector3(.34, 1.75, .2), Vector3(-.08, 1.02, .42))
	k.xf = Transform3D.IDENTITY
	k.rod(Vector3(.34, 2.36, .12), Vector3(.42, 3.0, .5), .026, .01, 5)
static func _tracks(k: Kit, outline: Array, w: float, x: float) -> void:
	for s: float in [-1.0, 1.0]:
		k.plastic(.9)
		k.prism(outline, w, s * x, .05)
		k.plastic(.62)
		var m := outline.size()
		for i in m:
			var a: Vector2 = outline[i]
			var b: Vector2 = outline[(i + 1) % m]
			var cnt := maxi(1, int(a.distance_to(b) / .19))
			var ang := rad_to_deg(atan2(b.y - a.y, b.x - a.x))
			for j in cnt:
				var p := a.lerp(b, (j + .5) / cnt)
				k.box(Vector3(w * 1.04, .06, .14), Vector3(s * x, p.y, p.x), Vector3(-ang, 0, 0), .015)
	k.plastic()
static func _tank(k: Kit) -> void:
	k.plinth(1.55, 2.0)
	_tracks(k, [Vector2(-1.75, .55), Vector2(-1.2, .22), Vector2(1.0, .22), Vector2(1.95, 1.05), Vector2(1.8, 1.5), Vector2(1.35, 1.66), Vector2(-.6, 1.6), Vector2(-1.6, 1.0)], .42, .82)
	k.prism([Vector2(-1.45, .5), Vector2(1.2, .5), Vector2(1.55, 1.1), Vector2(1.1, 1.5), Vector2(-.5, 1.48), Vector2(-1.45, .95)], 1.24)
	k.box(Vector3(.86, .42, .62), Vector3(0, 1.72, .82), Vector3.ZERO, .05)
	k.box(Vector3(.5, .22, .5), Vector3(0, 1.62, -.1), Vector3.ZERO, .04)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(.5, .56, .95), Vector3(s * 1.2, .98, .2), Vector3(0, s * 8, 0), .06)
		k.rod(Vector3(s * 1.26, 1.0, .5), Vector3(s * 1.3, 1.02, 1.42), .085, .07, 9)
		k.rod(Vector3(s * 1.3, 1.02, 1.34), Vector3(s * 1.3, 1.02, 1.48), .095, .095, 9)
		k.box(Vector3(.12, .06, .02), Vector3(s * .22, 1.78, 1.14), Vector3.ZERO, .005)
		for i in 8:
			k.ball(Vector3(s * 1.045, 1.36, -1.0 + i * .3), Vector3.ONE * .032, 5, 3)
			k.ball(Vector3(s * .35, 1.955, .58 + i * .07), Vector3.ONE * .02, 4, 3)
	k.rod(Vector3(0, 1.7, 1.12), Vector3(0, 1.7, 1.45), .05)
	k.rod(Vector3(.3, 1.5, -.4), Vector3(.3, 1.72, -1.1), .07)
	k.color(WOOD)
	k.rod(Vector3(-1.02, 1.82, -.4), Vector3(1.02, 1.82, -.4), .12, .12, 8)
static func _lighttank(k: Kit) -> void:
	k.plinth(1.05, 1.5)
	_tracks(k, [Vector2(-1.1, .3), Vector2(.75, .22), Vector2(1.3, .75), Vector2(1.15, 1.05), Vector2(.8, 1.05), Vector2(-1.1, .72)], .28, .6)
	k.prism([Vector2(-1.0, .42), Vector2(.9, .42), Vector2(1.05, .8), Vector2(.4, 1.12), Vector2(-.5, 1.12), Vector2(-1.2, .8)], .9)
	k.lathe([Vector2(.42, 0), Vector2(.42, .38), Vector2(.36, .45), Vector2(.17, .47), Vector2(.17, .6), Vector2(.12, .66), Vector2(0, .68)], Vector3(0, 1.1, .05), 10, Vector3.ZERO, [1, 4])
	k.rod(Vector3(0, 1.32, .4), Vector3(0, 1.36, 1.15), .065, .05, 8)
	k.box(Vector3(.26, .2, .12), Vector3(0, 1.32, .44))
	k.prism([Vector2(-1.65, .42), Vector2(-1.05, .5), Vector2(-1.05, .85), Vector2(-1.55, .6)], .5)
	for s: float in [-1.0, 1.0]:
		for i in 5:
			k.lathe([Vector2(0, 0), Vector2(.1, 0), Vector2(.1, .05), Vector2(0, .05)], Vector3(s * .73, .4, -.8 + i * .36), 8, Vector3(0, 0, -90 * s), [1])
static func _wheel(k: Kit, at: Vector3, r: float) -> void:
	k.lathe([Vector2(.8, -.05), Vector2(.97, -.05), Vector2(1, 0), Vector2(.97, .05), Vector2(.8, .05), Vector2(.8, -.05)].map(func(p: Vector2) -> Vector2: return Vector2(p.x * r, p.y)), at, 16, Vector3(0, 0, 90), [1, 2]); k.rod(at - Vector3(.07, 0, 0), at + Vector3(.07, 0, 0), r * .2)
	for i in 8:
		var a := TAU * i / 8
		k.rod(at, at + Vector3(0, cos(a), sin(a)) * r * .85, r * .055, -1, 5)
static func _crew(k: Kit, at: Vector3, yaw: float, pose := "kneel") -> void:
	k.xf = Transform3D(Basis(Vector3.UP, yaw), at)
	_man(k, pose, Vector3(.16, .9 if pose == "kneel" else 1.15, .36), Vector3(-.16, .9 if pose == "kneel" else 1.15, .36), "helmet", false)
	k.xf = Transform3D.IDENTITY
static func _mortar(k: Kit) -> void:
	k.plinth(.82)
	k.box(Vector3(.44, .06, .4), Vector3(0, .2, .12))
	k.rod(Vector3(0, .24, .06), Vector3(0, .98, .52), .11, .1, 10)
	for s: float in [-1.0, 1.0]:
		k.rod(Vector3(0, .76, .42), Vector3(s * .24, .18, .64), .028)
	_crew(k, Vector3(.42, 0, -.18), -.5)
	_crew(k, Vector3(-.42, 0, -.22), .5)
	k.lathe([Vector2(0, 0), Vector2(.06, .04), Vector2(.07, .16), Vector2(0, .3)], Vector3(.34, .17, .4), 8)
	k.lathe([Vector2(0, 0), Vector2(.06, .04), Vector2(.07, .16), Vector2(0, .3)], Vector3(.48, .17, .28), 8)
static func _fieldgun(k: Kit) -> void:
	k.plinth(1.05, 1.25)
	for s: float in [-1.0, 1.0]:
		_wheel(k, Vector3(s * .46, .62, .22), .46)
	k.rod(Vector3(-.44, .62, .22), Vector3(.44, .62, .22), .05)
	k.box(Vector3(.84, .58, .05), Vector3(0, .88, .36), Vector3(-10, 0, 0), .02)
	k.rod(Vector3(0, .84, -.24), Vector3(0, .98, 1.4), .1, .065, 10)
	k.rod(Vector3(0, .97, 1.3), Vector3(0, .98, 1.42), .085)
	k.box(Vector3(.22, .2, .3), Vector3(0, .82, -.2))
	k.box(Vector3(.16, .1, 1.1), Vector3(0, .4, -.5), Vector3(-22, 0, 0))
	_crew(k, Vector3(.5, 0, -.5), -.35)
	_crew(k, Vector3(-.5, 0, -.62), .3)
	k.box(Vector3(.34, .22, .24), Vector3(-.62, .28, .1), Vector3(0, 20, 0))
static func _howitzer(k: Kit) -> void:
	k.plinth(1.15, 1.35)
	for s: float in [-1.0, 1.0]:
		_wheel(k, Vector3(s * .52, .7, .16), .54)
	k.rod(Vector3(-.5, .7, .16), Vector3(.5, .7, .16), .07)
	k.rod(Vector3(0, .72, -.3), Vector3(0, 1.62, .86), .2, .16, 12)
	k.rod(Vector3(0, 1.54, .76), Vector3(0, 1.66, .92), .19, .19, 12)
	k.rod(Vector3(0, .62, -.02), Vector3(0, 1.18, .72), .1)
	k.box(Vector3(.36, .34, .34), Vector3(0, .7, -.3))
	k.box(Vector3(.3, .14, 1.0), Vector3(0, .36, -.66), Vector3(-14, 0, 0))
	_crew(k, Vector3(.62, 0, -.52), -.4, "stand")
	_crew(k, Vector3(-.6, 0, -.6), .4)
	for i in 3:
		k.lathe([Vector2(0, 0), Vector2(.09, 0), Vector2(.1, .24), Vector2(0, .44)], Vector3(-.72 + i * .02, .17, .1 + i * .22), 9, Vector3.ZERO, [1])
static func _bags(k: Kit, a: Vector3, b: Vector3, rows := 2) -> void:
	k.color(BAG)
	var l := a.distance_to(b)
	var cnt := maxi(1, roundi(l / .42))
	var yaw := rad_to_deg(atan2(-(b - a).z, (b - a).x))
	for r in rows:
		for i in cnt - (r % 2):
			var p := a.lerp(b, (i + .5 + .5 * (r % 2)) / cnt) + Vector3(0, .1 + r * .17, 0)
			k.ball(p, Vector3(.24, .11, .15), 8, 5, Vector3(0, yaw + (i * 37 % 13) - 6, 0))
static func _hq(k: Kit) -> void:
	k.plinth(1.5)
	k.color(WOOD)
	k.box(Vector3(1.7, .1, 1.5), Vector3(0, 1.02, -.15), Vector3(4, 0, 0))
	for x: float in [-.75, .75]:
		for z: float in [-.75, .45]:
			k.rod(Vector3(x, .15, z), Vector3(x, 1.0, z), .07)
	_bags(k, Vector3(-1.05, .14, -.98), Vector3(1.05, .14, -.98), 5)
	_bags(k, Vector3(-1.0, .14, -.9), Vector3(-1.0, .14, .5), 5)
	_bags(k, Vector3(1.0, .14, -.9), Vector3(1.0, .14, .5), 5)
	_bags(k, Vector3(-.8, 1.02, -.6), Vector3(.8, 1.02, -.6), 1)
	_bags(k, Vector3(-.8, 1.02, .2), Vector3(.8, 1.02, .2), 1)
	k.color(WOOD)
	k.box(Vector3(.8, .05, .45), Vector3(0, .55, .9))
	k.color(Color("d9cfae"))
	k.box(Vector3(.6, .02, .34), Vector3(0, .585, .9), Vector3.ZERO, .004)
	k.plastic()
	_crew(k, Vector3(0, 0, .42), 0.0, "stand")
	k.rod(Vector3(-1.1, .15, .9), Vector3(-1.1, 3.0, .9), .04, .03)
	k.plastic(1.15)
	for i in 6:
		k.box(Vector3(.2, .62, .03), Vector3(-1.0 + i * .19, 2.62 + sin(i * 1.1) * .05, .9 + sin(i * 1.3) * .06), Vector3(0, cos(i * 1.3) * 22, 0), .008)
static func _wire(k: Kit) -> void:
	k.color(WOOD)
	for z: float in [-.46, .46]:
		k.rod(Vector3(-.3, 0, z), Vector3(.24, .72, z), .035, -1, 5)
		k.rod(Vector3(.3, 0, z), Vector3(-.24, .72, z), .035, -1, 5)
	k.color(Color("8d8a84"))
	var p := Vector3.ZERO
	for i in 45:
		var a := i * TAU / 9.0
		var q := Vector3(cos(a) * .32, .4 + sin(a) * .3, -.55 + i * 1.1 / 44.0)
		if i:
			k.rod(p, q, .013, -1, 3)
			if i % 3 == 0:
				k.rod(q - Vector3(.05, .04, 0), q + Vector3(.05, .04, 0), .011, .004, 3)
		p = q
static func _sandbag(k: Kit) -> void:
	_bags(k, Vector3(0, 0, -.62), Vector3(0, 0, .62), 3)
static func _mine(k: Kit) -> void:
	k.color(Color("4a4d44"))
	k.lathe([Vector2(.3, 0), Vector2(.32, .06), Vector2(.26, .1), Vector2(.09, .11), Vector2(.09, .17), Vector2(0, .18)], Vector3.ZERO, 12, Vector3.ZERO, [1, 4])
	k.color(Color("b5402c"))
	k.ball(Vector3(0, .18, 0), Vector3.ONE * .05, 6, 4)
static func _pit(k: Kit) -> void:
	k.color(Color("1c1510"))
	k.lathe([Vector2(.62, .0), Vector2(.55, .04), Vector2(0, .03)], Vector3.ZERO, 12)
	k.color(Color("7a6238"))
	for i in 9:
		var a := i * 2.4
		var q := .12 + .045 * i
		k.rod(Vector3(cos(a) * q, 0, sin(a) * q), Vector3(cos(a) * q * .9, .3, sin(a) * q * .9), .035, .004, 5)
static func _leaves(k: Kit) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in 34:
		k.color(Color("6a6a34").lerp(Color("8a6a34"), r.randf()))
		var a := r.randf() * TAU
		var q := sqrt(r.randf()) * .62
		k.box(Vector3(.22, .03, .1), Vector3(cos(a) * q, .06 + r.randf() * .05, sin(a) * q), Vector3(r.randf() * 20, r.randf() * 360, 0), .008)
static func _hatch(k: Kit) -> void:
	k.color(Color("0d0a08"))
	k.box(Vector3(.9, .9, .3), Vector3(0, .36, 0))
	k.color(WOOD)
	k.box(Vector3(1.4, .18, .28), Vector3(0, 1.1, .16))
	k.box(Vector3(.16, 1.15, .24), Vector3(.52, .5, .16))
	k.box(Vector3(.16, 1.15, .24), Vector3(-.52, .5, .16))
	for i in 4:
		k.box(Vector3(.9, .07, .18), Vector3(0, .06, .4 + i * .24))
	k.color(Color("4b3725"))
	k.ball(Vector3(0, .5, -.35), Vector3(1.0, .75, .75), 9, 5)
	_bags(k, Vector3(-.7, 1.18, .1), Vector3(.7, 1.18, .1), 1)
static func _tree(k: Kit) -> void:
	_treebase(k)
	_flock(k, [[0, 1.0, 0, .62, 1.2], [0, 1.7, 0, .48, 1.1], [0, 2.35, 0, .32, 1.0]], true)
static func _oak(k: Kit) -> void:
	_treebase(k)
	k.rod(Vector3(0, .8, 0), Vector3(.35, 1.5, .1), .08, .05)
	_flock(k, [[0, 1.85, 0, .72, 1], [.48, 1.6, .15, .5, 1], [-.42, 1.62, -.2, .52, 1], [.05, 1.6, -.5, .46, 1], [-.1, 1.55, .5, .46, 1]], false)
static func _treebase(k: Kit) -> void:
	k.shade = .3
	k.color(Color("4a3a28"))
	k.lathe([Vector2(.5, 0), Vector2(.52, .03), Vector2(.45, .1), Vector2(0, .1)], Vector3.ZERO, 14, Vector3.ZERO, [1])
	k.color(Color("4d3b2b"))
	k.rod(Vector3(0, .06, 0), Vector3(.03, 1.3, 0), .12, .07)
static func _flock(k: Kit, lumps: Array, cone: bool) -> void: # clumped foliage in the leaf colour (tinted per tree)
	var r := RandomNumberGenerator.new()
	r.seed = 11
	for l: Array in lumps:
		for i in (26 if cone else 22):
			var a := r.randf() * TAU
			var h := r.randf()
			var rad: float = l[3] * (1.0 - h * .8 if cone else sqrt(1.0 - pow(h * 1.7 - .7, 2.0)))
			k.plastic(r.randf_range(.65, 1.3))
			k.ball(Vector3(l[0] + cos(a) * rad, l[1] + (h * .75 if cone else (h * 1.7 - .7) * l[3]), l[2] + sin(a) * rad), Vector3.ONE * r.randf_range(.11, .2) * (1.0 if cone else 1.25), 5, 3, Vector3(r.randf() * 90, r.randf() * 90, 0))
		k.plastic(.5)
		k.ball(Vector3(l[0], l[1] + (.25 if cone else 0.0), l[2]), Vector3.ONE * l[3] * .8, 7, 4)
static func _dead(k: Kit) -> void:
	_treebase(k)
	k.rod(Vector3(.03, 1.25, 0), Vector3(-.05, 2.2, .1), .075, .03)
	for b: Array in [[1.1, .5, 1.7, .2], [1.35, -.5, 1.9, -.15], [1.6, .32, 2.2, -.3], [.9, -.36, 1.3, .3]]:
		k.rod(Vector3(0, b[0], 0), Vector3(b[1], b[2], b[3]), .045, .012, 5)
static func _stump(k: Kit) -> void:
	_treebase2(k)
static func _treebase2(k: Kit) -> void:
	k.color(Color("4a3a28"))
	k.lathe([Vector2(.5, 0), Vector2(.52, .03), Vector2(.45, .1), Vector2(0, .1)], Vector3.ZERO, 14)
	k.color(Color("4d3b2b"))
	k.rod(Vector3(0, .06, 0), Vector3(.02, .45, 0), .12, .1)
	k.color(Color("b08a58"))
	for i in 5:
		k.rod(Vector3(cos(i * 1.3) * .06, .4, sin(i * 1.3) * .06), Vector3(cos(i * 1.3) * .09, .55 + i % 3 * .1, sin(i * 1.3) * .09), .035, .004, 4)
static func _rock(k: Kit) -> void:
	k.shade = .3
	k.color(Color("a39d92"))
	k.ball(Vector3(0, .25, 0), Vector3(1, .7, .8), 7, 4, Vector3(12, 0, 9))
	k.ball(Vector3(.4, .2, .3), Vector3(.6, .5, .5), 6, 4, Vector3(0, 40, 20))
static func _ruin(k: Kit) -> void:
	k.plinth(1.4)
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in 26:
		k.color([WOOD, Color("3a322a"), BAG.darkened(.5)][i % 3])
		var a := r.randf() * TAU
		var q := sqrt(r.randf()) * 1.0
		k.box(Vector3(r.randf_range(.1, .8), r.randf_range(.06, .25), r.randf_range(.1, .3)), Vector3(cos(a) * q, .2 + r.randf() * .35, sin(a) * q), Vector3(r.randf() * 60, r.randf() * 360, r.randf() * 60))

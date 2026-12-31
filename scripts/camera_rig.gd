class_name CameraRig
extends Node3D
## High-angle, long-lens camera. Everything eases, and explosions shake it.

@export var fov := 29.0
var cam: Camera3D
var focus := Vector3(0, 0, 1)
var dist := 96.0
var yaw := 0.0
var pitch := 47.0
var _f := focus
var _d := 175.0
var _y := .35
var _p := 24.0
var shake := 0.0
var follow: Object = null
var locked := false
var dock := 0.0       ## width of the side panel, so the board stays centred in what's left
var _dock := 0.0
var fit := 1.0         ## pulls the camera back in squarer windows, so the ends of the board stay in the picture

func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = fov
	cam.near = 1.0
	cam.far = 420.0
	add_child(cam)
	cam.current = true
	snap()

func snap() -> void:
	_f = focus
	_d = dist
	_y = yaw
	_p = pitch
	_apply()
func pan(px: Vector2) -> void:
	var k := _d * fit * tan(deg_to_rad(fov * .5)) * 2.0 / maxf(1.0, get_viewport().get_visible_rect().size.y)
	move(Vector2(-px.x, -px.y / sin(deg_to_rad(_p))) * k)
	follow = null
func move(v: Vector2) -> void:
	v = v.rotated(-yaw)
	focus = (focus + Vector3(v.x, 0, v.y)).clamp(Vector3(-38, 0, -26), Vector3(38, 0, 26))
func zoom(f: float) -> void:
	dist = clampf(dist * f, 16.0, 190.0)
func orbit(px: Vector2) -> void:
	yaw = clampf(yaw - px.x * .005, -1.1, 1.1)
	pitch = clampf(pitch + px.y * .2, 20.0, 86.0)
func home() -> void:
	focus = Vector3(0, 0, 1)
	dist = 101.0
	yaw = 0.0
	pitch = 47.0
	follow = null
func title() -> void:
	focus = Vector3(-2, 2, -12)
	dist = 172.0
	yaw = .2
	pitch = 24.0
	follow = null

func _process(dt: float) -> void:
	if follow and is_instance_valid(follow):
		focus = Vector3(follow.p.x, 0, follow.p.y)
	var k := 1.0 - exp(-dt * (2.2 if locked else 9.0))
	_f = _f.lerp(focus, k)
	_d = lerpf(_d, dist, k)
	_y = lerpf(_y, yaw, k)
	_p = lerpf(_p, pitch, k)
	_dock = lerpf(_dock, dock, k)
	shake = maxf(0.0, shake - dt * 2.2)
	_apply()

func _apply() -> void:
	var view := get_viewport().get_visible_rect().size
	fit = 1.0 if locked else maxf(1.0, 1.33 * view.y / maxf(1.0, view.x - minf(_dock, 400.0)))
	var d := _d * fit
	var p := deg_to_rad(_p)
	var off := Vector3(sin(_y) * cos(p), sin(p), cos(_y) * cos(p)) * d
	var j := shake * shake * d * .006
	var t := _f + Vector3(randf_range(-j, j), randf_range(-j, j), randf_range(-j, j))
	cam.look_at_from_position(t + off, t)
	cam.h_offset = _dock * .5 / maxf(1.0, view.y) * d * tan(deg_to_rad(fov * .5)) * 2.0
	cam.fov = fov
func ray(px: Vector2) -> Array:
	return [cam.project_ray_origin(px), cam.project_ray_normal(px)]

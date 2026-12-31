class_name Atmosphere
extends Node3D
## Lights, tonemapping and the macro-lens finish.

var key: DirectionalLight3D
var env: Environment
var lens: ShaderMaterial
var grit := 0.0
var grit_goal := 0.0
var flash := 0.0

func _ready() -> void:
	key = DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-46, 142, 0)
	key.light_color = Color(1.0, .86, .66)
	key.light_energy = 1.55
	key.shadow_enabled = true
	key.shadow_blur = 1.4
	key.shadow_bias = .06
	key.shadow_normal_bias = 1.2
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 210
	key.light_angular_distance = 1.0
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-62, -28, 0)
	fill.light_color = Color(.55, .68, 1.0)
	fill.light_energy = .22
	fill.light_specular = .4
	add_child(fill)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(.42, .52, .68)
	sky_mat.sky_horizon_color = Color(.36, .36, .4)
	sky_mat.ground_bottom_color = Color(.12, .08, .05)
	sky_mat.ground_horizon_color = Color(.3, .23, .17)
	sky_mat.sun_angle_max = 0
	sky_mat.energy_multiplier = 1.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0b0806")
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = .95
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 5.0
	env.glow_enabled = true
	env.glow_intensity = .5
	env.glow_strength = 1.0
	env.glow_bloom = .02
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT if false else Environment.GLOW_BLEND_MODE_SCREEN
	var w := WorldEnvironment.new()
	w.environment = env
	add_child(w)
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lens = ShaderMaterial.new()
	lens.shader = preload("res://shaders/tilt_shift.gdshader")
	r.material = lens
	layer.add_child(r)

func _process(dt: float) -> void:
	grit = move_toward(grit, grit_goal, dt * .6)
	flash = maxf(0.0, flash - dt * 4.0)
	lens.set_shader_parameter("grit", grit)
	lens.set_shader_parameter("flash", Color(.8, .88, 1.0, flash))
	key.light_energy = lerpf(1.55, 1.25, grit)
	key.light_color = Color(1.0, .86, .66).lerp(Color(1.0, .74, .5), grit)

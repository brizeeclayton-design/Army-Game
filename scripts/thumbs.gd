class_name Thumbs
extends Node
## Photographs each miniature once for the shop buttons.
const SIZE := 144
const COLS := 10
var tex := {}
func shoot(types: Array) -> void:
	var shots: Array[SubViewport] = []
	# every portrait is copied into one shared picture, then its little studio is taken down
	var sheet := SubViewport.new()
	sheet.size = Vector2i(COLS, ceili(types.size() * 2.0 / COLS)) * SIZE
	sheet.disable_3d = true
	sheet.transparent_bg = true
	sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var plain := ShaderMaterial.new()
	plain.shader = Shader.new()
	plain.shader.code = "shader_type canvas_item; render_mode blend_disabled, unshaded; void fragment() { COLOR = texture(TEXTURE, UV); }"
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/plastic.gdshader")
	for side in 2:
		for type: String in types:
			var v := SubViewport.new()
			v.size = Vector2i(SIZE, SIZE)
			v.own_world_3d = true
			v.transparent_bg = true
			v.msaa_3d = Viewport.MSAA_4X
			v.render_target_update_mode = SubViewport.UPDATE_ONCE
			add_child(v)
			var m := MultiMesh.new()
			m.transform_format = MultiMesh.TRANSFORM_3D
			m.use_colors = true
			m.use_custom_data = true
			m.mesh = Models.get_mesh(type)
			m.instance_count = 1
			m.set_instance_transform(0, Transform3D(Basis(Vector3.UP, .65 if side == 0 else -.65), Vector3.ZERO))
			m.set_instance_color(0, Color.WHITE)
			var c: Color = Defs.SIDES[side].color.srgb_to_linear()
			c.a = 0
			m.set_instance_custom_data(0, c)
			var n := MultiMeshInstance3D.new()
			n.multimesh = m
			n.material_override = mat
			v.add_child(n)
			var bb := m.mesh.get_aabb()
			var r := bb.size.length() * .5
			var cam := Camera3D.new()
			cam.fov = 26
			v.add_child(cam)
			var mid := bb.get_center()
			cam.look_at_from_position(mid + Vector3(0, .5, 1).normalized() * r * 4.1, mid)
			var l := DirectionalLight3D.new()
			l.rotation_degrees = Vector3(-42, 35, 0)
			l.light_energy = 1.7
			l.light_color = Color(1, .93, .82)
			v.add_child(l)
			var e := Environment.new()
			e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			e.ambient_light_color = Color(.7, .78, .95)
			e.ambient_light_energy = .55
			e.background_mode = Environment.BG_CLEAR_COLOR
			cam.environment = e
			var spot := Vector2(shots.size() % COLS, shots.size() / COLS) * SIZE
			var t := TextureRect.new()
			t.texture = v.get_texture()
			t.position = spot
			t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			t.material = plain
			sheet.add_child(t)
			shots.append(v)
			var cut := AtlasTexture.new()
			cut.atlas = sheet.get_texture()
			cut.region = Rect2(spot, Vector2(SIZE, SIZE))
			tex[type + str(side)] = cut
	add_child(sheet)
	for i in 2:
		await RenderingServer.frame_post_draw
	sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
	for i in 2:
		await RenderingServer.frame_post_draw
	for c in sheet.get_children() + shots:
		c.queue_free()
func rect(type: String, side: int, size := 64) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex.get(type + str(side))
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

extends SceneTree
func _init() -> void: _go.call_deferred()
func _go() -> void:
	var r := Node3D.new(); root.add_child(r); var t0 := Time.get_ticks_msec()
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/plastic.gdshader")
	var list := Defs.TROOPS + Defs.GUNS + Defs.STRUCTS.keys() + ["wire", "sandbag", "mine", "pit", "leaves", "hatch", "tree", "oak", "dead", "stump", "rock", "ruin"]
	var tris := 0
	for i in list.size():
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.use_colors = true; mm.mesh = Models.get_mesh(list[i]); mm.instance_count = 1; tris += mm.mesh.surface_get_array_len(0) / 3
		mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, .6), Vector3((i % 9 - 4) * 3.4, 0, (i / 9) * 3.6 - 6)))
		var c: Color = Defs.SIDES[(i / 9) % 2].color if i < 30 else Color("4c6b2a"); c = c.srgb_to_linear(); c.a = 0.0; mm.set_instance_custom_data(0, c); mm.set_instance_color(0, Color.WHITE)
		var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = mat; r.add_child(n)
	print("build ms ", Time.get_ticks_msec() - t0, " tris ", tris)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 80); g.mesh = pm; var gm := StandardMaterial3D.new(); gm.albedo_color = Color("4d4a3a"); g.material_override = gm; r.add_child(g)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-48, 40, 0); l.shadow_enabled = true; l.light_energy = 1.6; l.light_color = Color(1, .9, .75); r.add_child(l)
	var e := WorldEnvironment.new(); var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color("333"); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(.6, .7, .9); env.ambient_light_energy = .5; env.tonemap_mode = Environment.TONE_MAPPER_ACES; e.environment = env; r.add_child(e)
	var c := Camera3D.new(); c.fov = 32; r.add_child(c); c.look_at_from_position(Vector3(0, 21, 21), Vector3(0, .5, .6)); c.current = true
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/lineup.png"); quit()

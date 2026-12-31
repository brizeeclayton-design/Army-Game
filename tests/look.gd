extends SceneTree
## Stills of a computer battle. Run with --fixed-fps 60, because drawing is off except just before each picture.
## look.gd -- seed out_prefix time:x,z,dist,pitch,yaw ...
func _init() -> void:
	_go.call_deferred()
func _go() -> void:
	var a := OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = false
	var g: Node = load("res://tests/stage.gd").new()
	root.add_child(g)
	g.setup(int(a[0]))
	var rig: CameraRig = g.rig
	for k in range(2, a.size()):
		var b := a[k].split(":")
		while g.sim.t < float(b[0]) and not g.sim.over:
			g.advance(.1)
		var n := b[1].split(",")
		rig.focus = Vector3(float(n[0]), 0, float(n[1])); rig.dist = float(n[2]); rig.pitch = float(n[3]); rig.yaw = float(n[4]) if n.size() > 4 else 0.0
		rig.shake = 0
		rig.snap()
		g.view.step(.016)
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await process_frame
		root.get_texture().get_image().save_png("%s_%d.png" % [a[1], k - 2])
		RenderingServer.render_loop_enabled = false
	quit()

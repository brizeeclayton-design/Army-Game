extends SceneTree
## Builds every miniature once and saves them, so the game doesn't have to while it starts.
## Run after changing models.gd or kit.gd: godot --headless --path . -s tools/bake_models.gd
func _init() -> void:
	var out := {}
	for m in (Models as GDScript).get_script_method_list():
		if m.name.begins_with("_") and m.args.size() == 1 and m.name.length() > 2 and not m.name in ["_treebase", "_treebase2"]:
			out[m.name.substr(1)] = Models.make(m.name.substr(1))
	var r := Resource.new()
	r.set_meta("recipe", Models.recipe())
	r.set_meta("meshes", out)
	var bad := ResourceSaver.save(r, Models.READY)
	print("%d models baked" % out.size() if bad == OK else "Could not save the models")
	quit(bad)

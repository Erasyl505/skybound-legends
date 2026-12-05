extends SceneTree
func _initialize() -> void:
	var w := (load("res://First_Island_Floating_Village.tscn") as PackedScene).instantiate()
	root.add_child(w)
	var names := {}
	for b in w.get_node("Village/Buildings").get_children():
		for mi in b.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			for s in m.mesh.get_surface_count():
				var mat := m.get_active_material(s)
				var k := (mat.resource_name if mat else "null") + " / " + (mat.get_class() if mat else "")
				names[k] = int(names.get(k, 0)) + 1
	for k in names:
		print("MAT ", names[k], " ", k)
	quit()

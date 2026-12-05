extends SceneTree
func _init() -> void:
	for path in OS.get_cmdline_user_args():
		var n := (load(path) as PackedScene).instantiate() as Node3D
		get_root().add_child(n)
		var aabb := AABB()
		var first := true
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var b := mi.global_transform * mi.get_aabb()
			aabb = b if first else aabb.merge(b)
			first = false
		print(path, " aabb pos=", aabb.position, " size=", aabb.size, " meshes=", n.find_children("*", "MeshInstance3D", true, false).size())
		for ap in n.find_children("*", "AnimationPlayer", true, false):
			print("  anims: ", (ap as AnimationPlayer).get_animation_list())
		for sk in n.find_children("*", "Skeleton3D", true, false):
			var s := sk as Skeleton3D
			var names := []
			for i in mini(s.get_bone_count(), 70):
				names.append(s.get_bone_name(i))
			print("  skeleton ", s.get_bone_count(), ": ", names)
		n.queue_free()
	quit()

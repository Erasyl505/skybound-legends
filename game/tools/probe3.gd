extends SceneTree

func _aabb(n: Node) -> AABB:
	var box := AABB()
	var first := true
	for c in [n] + n.find_children("*", "VisualInstance3D", true, false):
		if c is VisualInstance3D:
			var b: AABB = (c as VisualInstance3D).global_transform * (c as VisualInstance3D).get_aabb()
			box = b if first else box.merge(b)
			first = false
	return box

func _initialize() -> void:
	var w: Node3D = (load("res://First_Island_Floating_Village.tscn") as PackedScene).instantiate()
	root.add_child(w)
	await process_frame
	for bn in ["House_Rook", "Tavern_The_Last_Lantern", "House_Kell"]:
		var b := w.get_node("Village/Buildings/" + bn) as Node3D
		print("== ", bn, " ", b.global_transform.origin, " aabb=", _aabb(b))
		for c in b.get_children():
			var n := c as Node3D
			if n == null:
				continue
			var nm := String(n.name)
			if nm.begins_with("win_") or nm.begins_with("door") or nm.begins_with("chimney") or nm.begins_with("gable") or nm.begins_with("roof") or nm.begins_with("shut_") or nm == "front_0_0" or nm.begins_with("corner_front"):
				print(nm, " src=", n.scene_file_path.get_file(), " o=", n.global_position.snapped(Vector3.ONE*0.01), " basisX=", n.global_basis.x.snapped(Vector3.ONE*0.01), " basisZ=", n.global_basis.z.snapped(Vector3.ONE*0.01), " aabb=", _aabb(n))
	quit()

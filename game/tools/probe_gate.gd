extends SceneTree
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	change_scene_to_file("res://game/First_Island_World.scn")
	await create_timer(2.0).timeout
	var s := current_scene
	var g := s.get_node("GameLayer/SkeletonKingGate") as Node3D
	print("gate ", g.global_position, " use ", (g.get_node("Use") as Node3D).global_position)
	var sp := (s as Node3D).get_world_3d().direct_space_state
	for z in [-412.0, -409.0, -408.0, -407.0, -405.0, -403.0, -400.0, -396.0]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(40, 130, z), Vector3(40, 50, z))
		var r := sp.intersect_ray(q)
		var hits := []
		var ex := []
		for i in 6:
			q.exclude = ex
			r = sp.intersect_ray(q)
			if r.is_empty():
				break
			hits.append("%.1f(%s)" % [r.position.y, (r.collider as Node).name])
			ex.append(r.rid)
		print("z=", z, " ", hits)
	var hf := s.get_node("GameLayer/HiddenFinalGate") as Node3D
	print("hidden gate ", hf.global_position)
	quit()

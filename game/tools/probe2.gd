extends SceneTree

func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b))

func _initialize() -> void:
	var w: Node3D = (load("res://First_Island_Floating_Village.tscn") as PackedScene).instantiate()
	root.add_child(w)
	await process_frame
	await physics_frame
	await physics_frame
	var space: PhysicsDirectSpaceState3D = w.get_world_3d().direct_space_state
	for p in w.get_node("Village/Props").get_children():
		print("PROP ", p.name, " ", (p as Node3D).global_position.snapped(Vector3.ONE * 0.1), " kids=", p.get_child_count())
	for p in w.get_node("Village_Defenses").get_children():
		print("DEF ", p.name, " kids=", p.get_child_count())
	for p in w.get_node("Colosseum").get_children():
		print("COL ", p.name, " ", p.get_class(), " kids=", p.get_child_count())
	for p in w.get_node("Landmarks/Landmarks_Stonework").get_children() if w.get_node("Landmarks/Landmarks_Stonework").get_child_count() < 40 else []:
		print("LMK ", p.name)
	for p in w.get_node("Lighting/Landmarks").get_children():
		print("LL ", p.name, " ", (p as Node3D).global_position.snapped(Vector3.ONE))
	for p in w.get_node("Cameras").get_children():
		print("CAM ", p.name, " ", (p as Node3D).global_position.snapped(Vector3.ONE), " rot=", (p as Node3D).global_rotation_degrees.snapped(Vector3.ONE))
	# колизей: внутренняя стена по 16 направлениям
	var cc := Vector3(-620, 52, -280)
	for i in 16:
		var a := TAU * i / 16.0
		var d := Vector3(cos(a), 0, sin(a))
		var r := _ray(space, cc, cc + d * 120.0)
		print("COLRAY ", i, " dir=", d.snapped(Vector3.ONE * 0.01), " ", ("free" if r.is_empty() else "%.1f %s" % [(r.position - cc).length(), r.collider.get_parent().name]))
	# пол колизея
	for rr in [0, 10, 20, 30, 40, 46, 50]:
		var r := _ray(space, cc + Vector3(rr, 40, 0), cc + Vector3(rr, -40, 0))
		print("COLFLOOR r=", rr, " y=", (r.position.y if not r.is_empty() else -999))
	# площадка у врат подземелья
	for z in range(-410, -339, 10):
		var line := ""
		for x in range(0, 81, 10):
			var r := _ray(space, Vector3(x, 300, z), Vector3(x, -100, z))
			line += " %5.1f" % (r.position.y if not r.is_empty() else -999.0)
		print("GATE z=", z, line)
	# водопад и восточная кромка
	for z in range(250, 560, 25):
		var line := ""
		for x in range(840, 1121, 20):
			var r := _ray(space, Vector3(x, 900, z), Vector3(x, -600, z))
			line += " %4d" % (int(r.position.y) if not r.is_empty() else -999)
		print("WF z=", z, line)
	# площадь деревни
	for z in range(100, 181, 8):
		var line := ""
		for x in range(-30, 31, 6):
			var r := _ray(space, Vector3(x, 60, z), Vector3(x, 0, z))
			line += " %4.1f" % (r.position.y if not r.is_empty() else -99.0)
		print("SQ z=", z, line)
	var wf := w.get_node("River_And_Lake")
	for c in wf.get_children():
		print("RIV ", c.name, " kids=", c.get_child_count())
	quit()

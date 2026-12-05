extends SceneTree

func _aabb(n: Node) -> AABB:
	var box := AABB()
	var first := true
	for c in [n] + n.find_children("*", "VisualInstance3D", true, false):
		if c is VisualInstance3D:
			var b: AABB = (c as VisualInstance3D).global_transform * (c as VisualInstance3D).get_aabb()
			if first:
				box = b
				first = false
			else:
				box = box.merge(b)
	return box

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	var ps: PackedScene = load("res://First_Island_Floating_Village.tscn")
	var w := ps.instantiate()
	root.add_child(w)
	print("load ms ", Time.get_ticks_msec() - t0)
	await process_frame
	await physics_frame
	await physics_frame
	for n in w.get_children():
		print("TOP ", n.name, " ", n.get_class(), " kids=", n.get_child_count())
	for m in w.find_children("*", "Marker3D", true, false):
		print("MARK ", m.name, " ", (m as Node3D).global_position.snapped(Vector3.ONE * 0.1), " ", m.get_parent().name)
	for b in w.get_node("Village/Buildings").get_children():
		var a := _aabb(b)
		print("BLD ", b.name, " pos=", a.position.snapped(Vector3.ONE*0.1), " size=", a.size.snapped(Vector3.ONE*0.1), " rotY=", snappedf(rad_to_deg((b as Node3D).global_rotation.y), 1))
	for p in ["River_And_Lake/Waterfalls/East_Rim_Waterfall", "Dungeon_Entrance/Ancient_Gate_Stonework", "Dungeon_Entrance/Ancient_Gate_Doors", "Colosseum", "Mountain", "Landmarks", "Village/Gardens"]:
		var n := w.get_node_or_null(p)
		if n:
			print("AABB ", p, " ", _aabb(n))
	for p in w.get_node("Village").get_children():
		print("VIL ", p.name, " kids=", p.get_child_count())
	for p in w.get_node("Landmarks").get_children():
		print("LMK ", p.name, " ", _aabb(p))
	for p in w.get_node("Lighting").get_children():
		print("LIGHT ", p.name, " ", p.get_class(), " kids=", p.get_child_count())
	for p in w.find_children("*", "WorldEnvironment", true, false):
		var e: Environment = (p as WorldEnvironment).environment
		print("ENV ", p.get_path(), " amb=", e.ambient_light_energy, " fog=", e.fog_enabled, " vol=", e.volumetric_fog_enabled, " sdfgi=", e.sdfgi_enabled, " glow=", e.glow_enabled)
	for p in w.find_children("*", "DirectionalLight3D", true, false):
		print("SUN ", p.get_path(), " ", (p as Node3D).global_rotation_degrees, " e=", (p as Light3D).light_energy)
	var space: PhysicsDirectSpaceState3D = (w as Node3D).get_world_3d().direct_space_state
	# поверхность вокруг водопада и восточной кромки
	for z in range(-200, 201, 50):
		var line := ""
		for x in range(800, 1141, 40):
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 900, z), Vector3(x, -600, z))
			var r: Dictionary = space.intersect_ray(q)
			line += " %4d" % (int(r.position.y) if not r.is_empty() else -999)
		print("H z=", z, line)
	quit()

extends SceneTree
## Снимки деревни с героем (без меню):  Godot --path . --script res://game/tools/shots_village.gd -- <папка>

var out := ""


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else OS.get_user_data_dir()
	root.size = Vector2i(1600, 900)
	_run.call_deferred()


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, tag])
	print("[shot] ", tag, "  fps=", Engine.get_frames_per_second())


func _run() -> void:
	var gs := root.get_node("GameState")
	gs.set("save_path", OS.get_user_data_dir() + "/test_save.json")
	gs.set("menu_done", true)
	Engine.set_meta("selected_hero", "hana")
	var t0 := Time.get_ticks_msec()
	change_scene_to_file("res://game/First_Island_World.scn")
	await process_frame
	await process_frame
	print("load ms ", Time.get_ticks_msec() - t0)
	await _wait(3.0)
	var pl := current_scene.get_node("GameLayer/Player")
	var plaza := Vector3(-2, 24, 150)
	var views := [["v01_plaza", plaza + Vector3(0, 0, 22), PI * 0.0, -0.2], ["v02_plaza_side", plaza + Vector3(-16, 0, 6), -PI * 0.5, -0.15],
		["v03_street", Vector3(0, 24, 235), 0.0, -0.12], ["v04_street2", plaza + Vector3(20, 0, 30), PI * 0.25, -0.15],
		["v05_north", plaza + Vector3(4, 0, -30), PI, -0.12]]
	for v: Array in views:
		var p: Vector3 = v[1]
		var sp := (current_scene as Node3D).get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 200, p.z), Vector3(p.x, -50, p.z))
		q.exclude = [pl.get_rid()]
		var r := sp.intersect_ray(q)
		if not r.is_empty():
			p.y = float(r["position"].y) + 0.1
		pl.call("place", p, float(v[2]), float(v[3]))
		await _wait(2.0)
		await _shot(String(v[0]))
	var vs := current_scene.get_tree().get_nodes_in_group("villagers")
	print("villagers: ", vs.size())
	for v in vs:
		print("  ", v.name, " ", (v as Node3D).global_position.snapped(Vector3.ONE * 0.1))
	# разговор с ближайшим жителем
	var v0 := vs[0] as Node3D
	pl.call("place", v0.global_position + Vector3(0, 0.1, 2.2), 0.0, -0.2)
	await _wait(1.0)
	var e := InputEventKey.new()
	e.physical_keycode = KEY_E
	e.pressed = true
	Input.parse_input_event(e)
	await _wait(0.3)
	e = InputEventKey.new()
	e.physical_keycode = KEY_E
	e.pressed = false
	Input.parse_input_event(e)
	await _wait(1.0)
	await _shot("v06_talk")
	quit()

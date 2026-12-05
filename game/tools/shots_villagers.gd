extends SceneTree
## Снимок всех жителей в ряд:  Godot --path . --script res://game/tools/shots_villagers.gd -- <папка>

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0] if a.size() > 0 else OS.get_user_data_dir()
	root.size = Vector2i(1800, 700)
	var w := Node3D.new()
	root.add_child(w)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.5, 0.6, 0.7)
	env.ambient_light_color = Color(0.7, 0.7, 0.75)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.6
	we.environment = env
	w.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	w.add_child(sun)
	var files := DirAccess.get_files_at("res://game/npc/")
	var i := 0
	for f in files:
		if not f.ends_with(".scn"):
			continue
		var v := (load("res://game/npc/" + f) as PackedScene).instantiate() as Node3D
		v.position = Vector3(i * 0.95 - 5.2, 0, 0)
		w.add_child(v)
		if i == 0:
			var ap := v.get_node("AnimationPlayer") as AnimationPlayer
			print("anims: ", ap.get_animation_list().slice(0, 60))
		if i % 2 == 1:
			v.call("play", &"walk")
		i += 1
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.1, 6.2)
	cam.fov = 50
	w.add_child(cam)
	cam.make_current()
	await create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/villagers.png")
	cam.position = Vector3(-4.3, 1.45, 1.6)
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/villagers_close.png")
	quit()

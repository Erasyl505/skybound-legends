extends SceneTree
## Проверка поз: сетка копий героя, каждая в своей анимации и моменте времени → PNG.
## Godot --path <проект> --script res://Characters/Heroes/tools/anim_preview_cli.gd -- <hero_id> <out.png> <yaw> anim@t anim@t ...

const HeroData := preload("res://Characters/Heroes/scripts/hero_data.gd")


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var id: String = a[0]
	var out: String = a[1]
	var yaw := float(a[2])
	var items := a.slice(3)
	root.size = Vector2i(1800, 1000)
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.58, 0.62)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	env.environment.ambient_light_energy = 0.6
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	world.add_child(sun)
	var cols := mini(6, items.size())
	var rows := int(ceil(items.size() / float(cols)))
	var sp := 2.3
	for i in items.size():
		var parts: PackedStringArray = String(items[i]).split("@")
		var h: Node3D = (load(HeroData.scene_path(id)) as PackedScene).instantiate()
		h.set("start_animation", &"")
		world.add_child(h)
		var x := (i % cols - (cols - 1) * 0.5) * sp
		var y := -(i / cols) * 2.6
		h.position = Vector3(x, y, 0)
		h.rotation_degrees.y = yaw
		var ap: AnimationPlayer = h.get_node("AnimationPlayer")
		ap.autoplay = &""
		if ap.has_animation(parts[0]):
			ap.play(StringName(parts[0]))
			ap.seek(float(parts[1]) if parts.size() > 1 else 0.0, true)
			ap.pause()
		var l := Label3D.new()
		l.text = items[i] if ap.has_animation(parts[0]) else items[i] + " ???"
		l.font_size = 40
		l.pixel_size = 0.004
		l.position = Vector3(x, y - 0.25, 0.6)
		world.add_child(l)
		var fl := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(1.8, 1.8)
		fl.mesh = pm
		fl.position = Vector3(x, y, 0)
		world.add_child(fl)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(rows * 2.6 + 0.2, cols * sp / 1.8 + 0.2)
	cam.position = Vector3(0, -(rows - 1) * 1.3 + 1.0, 10)
	cam.rotation_degrees.x = -4
	world.add_child(cam)
	cam.make_current()
	for k in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	quit()

extends RefCounted
## Собирает и сохраняет PirateAuctionHouse.tscn, PirateAuctionHouse.glb и PirateAuctionHousePreview.tscn.

const Builder := preload("res://Buildings/PirateAuctionHouse/tools/house_builder.gd")
const DIR := "res://Buildings/PirateAuctionHouse/"


static func rebuild() -> Error:
	var b := Builder.new()
	var root := b.build()
	root.set_script(load(DIR + "auction_house.gd"))
	var err := b.save_all(root, DIR)
	if err != OK:
		push_error("PirateAuctionHouse: ошибка сохранения (%d)" % err)
		root.free()
		return err
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + "export"))
	err = b.export_glb(ProjectSettings.globalize_path(DIR + "export/PirateAuctionHouse.glb"))
	if err != OK:
		push_error("PirateAuctionHouse: ошибка экспорта GLB (%d)" % err)
	root.free()
	return _save_preview()


static func _save_preview() -> Error:
	var preview := Node3D.new()
	preview.name = "PirateAuctionHousePreview"
	preview.set_script(load(DIR + "auction_house_preview.gd"))

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("3d6d9a")
	sky_mat.sky_horizon_color = Color("e9c79c")
	sky_mat.ground_horizon_color = Color("d9b98f")
	sky_mat.ground_bottom_color = Color("5a4a3a")
	sky_mat.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	preview.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation = Vector3(deg_to_rad(-35), deg_to_rad(35), 0)
	sun.light_energy = 1.4
	sun.light_color = Color("ffe6c4")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	preview.add_child(sun)

	var ground_mesh := PlaneMesh.new()
	ground_mesh.size = Vector2(40, 40)
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color("b39a74")
	ground_mat.roughness = 1.0
	ground_mesh.material = ground_mat
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = ground_mesh
	preview.add_child(ground)

	var scene: PackedScene = ResourceLoader.load(DIR + "PirateAuctionHouse.tscn", "", ResourceLoader.CACHE_MODE_REPLACE)
	var house := scene.instantiate()
	house.name = "PirateAuctionHouse"
	preview.add_child(house)

	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.fov = 50.0
	cam.current = true
	cam.position = Vector3(8, 6, 17)
	preview.add_child(cam)

	var ui := CanvasLayer.new()
	ui.name = "UI"
	preview.add_child(ui)
	var hint := Label.new()
	hint.name = "Hint"
	hint.text = "ЛКМ + мышь — облёт   •   Колесо — приблизить   •   1 — снаружи   •   2 — внутри   •   R — автоповорот   •   N — вечер"
	hint.position = Vector2(16, 12)
	hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_constant_override("outline_size", 4)
	ui.add_child(hint)

	for c in [we, sun, ground, house, cam, ui, hint]:
		(c as Node).owner = preview
	var ps := PackedScene.new()
	var err := ps.pack(preview)
	preview.free()
	if err != OK:
		return err
	return ResourceSaver.save(ps, DIR + "PirateAuctionHousePreview.tscn")

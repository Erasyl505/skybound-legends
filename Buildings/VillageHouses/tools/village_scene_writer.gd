extends RefCounted
## Собирает три дома деревни (сцены .tscn и .glb) и сцену просмотра VillagePreview.tscn.

const Builder := preload("res://Buildings/VillageHouses/tools/village_builder.gd")
const DIR := "res://Buildings/VillageHouses/"
const LAYOUT := {"VillageHouse_Cottage": Vector3(-10, 0, 0), "VillageHouse_TwoStory": Vector3(0, 0, -1), "VillageHouse_Fisher": Vector3(9.5, 0, 0.5)}


static func rebuild() -> Error:
	var b := Builder.new()
	b.setup()
	var err := b._save_shared_resources()
	if err != OK:
		return err
	for c in [b.config_cottage(), b.config_townhouse(), b.config_fisher()]:
		var root := b.build_house(c)
		root.set_script(load(DIR + "village_house.gd"))
		err = b.save_house(root)
		root.free()
		if err != OK:
			push_error("VillageHouses: ошибка сохранения %s (%d)" % [c["name"], err])
			return err
	return _save_preview()


static func _save_preview() -> Error:
	var preview := Node3D.new()
	preview.name = "VillagePreview"
	preview.set_script(load(DIR + "village_preview.gd"))
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("3d6d9a")
	sky_mat.sky_horizon_color = Color("e9c79c")
	sky_mat.ground_horizon_color = Color("c9b38f")
	sky_mat.ground_bottom_color = Color("4a5a3a")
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
	sun.rotation = Vector3(deg_to_rad(-38), deg_to_rad(30), 0)
	sun.light_energy = 1.4
	sun.light_color = Color("ffe6c4")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	preview.add_child(sun)
	var gm := PlaneMesh.new()
	gm.size = Vector2(60, 40)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color("7d9a55")
	gmat.roughness = 1.0
	gm.material = gmat
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = gm
	preview.add_child(ground)
	var owned: Array = [we, sun, ground]
	for name in LAYOUT:
		var ps: PackedScene = ResourceLoader.load(DIR + name + ".tscn", "", ResourceLoader.CACHE_MODE_REPLACE)
		var h: Node3D = ps.instantiate()
		h.name = name
		h.position = LAYOUT[name]
		preview.add_child(h)
		owned.append(h)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.fov = 50.0
	cam.current = true
	cam.position = Vector3(8, 9, 22)
	preview.add_child(cam)
	var ui := CanvasLayer.new()
	ui.name = "UI"
	preview.add_child(ui)
	var hint := Label.new()
	hint.name = "Hint"
	hint.text = "ЛКМ + мышь — облёт   •   Колесо — приблизить   •   1 / 2 / 3 — дом   •   0 — все   •   R — автоповорот   •   N — вечер"
	hint.position = Vector2(16, 12)
	hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_constant_override("outline_size", 4)
	ui.add_child(hint)
	owned.append_array([cam, ui, hint])
	for c in owned:
		(c as Node).owner = preview
	var ps2 := PackedScene.new()
	var err := ps2.pack(preview)
	preview.free()
	if err != OK:
		return err
	return ResourceSaver.save(ps2, DIR + "VillagePreview.tscn")

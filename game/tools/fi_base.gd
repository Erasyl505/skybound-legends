extends "res://Worlds/FireIsland/tools/fire_sanctum.gd"
## Основа генератора Первого острова: материалы, общие модели (артефакты, фонари, ящики с цветами,
## каменные знаки, частицы-искры), сохранение сцен. Всё строится кодом в Godot, без внешних программ.

const GDIR := "res://game/"
const GSDIR := "res://game/scripts/"
const ART_IDS := ["heart_colossus", "core_magma_tyrant", "heart_frost_yeti"]

var ground_space: PhysicsDirectSpaceState3D


func setup_first() -> void:
	setup_fire()
	# "beam" в огненном мире — шейдер светового луча, а в постройках это деревянная балка:
	# шейдер на тонких балках давал NaN-пиксели, которые свечение раздувало в белые шары.
	mats["light_beam"] = mats["beam"]
	mats["beam"] = Materials._m(Color(0.5, 0.39, 0.32), textures["grain"], textures["grain_n"], 0.85)
	(mats["beam"] as Material).resource_name = "beam"
	call("_sn_mats")
	var add := {
		"art_stone_glow": Materials._m(Color(0.62, 1.0, 0.4), null, null, 0.3, 0.0, Color(0.55, 1.0, 0.3), 3.4),
		"art_gold_glow": Materials._m(Color(1.0, 0.85, 0.4), null, null, 0.3, 0.0, Color(1.0, 0.78, 0.3), 3.0),
		"art_fire_glow": Materials._m(Color(1.0, 0.5, 0.15), null, null, 0.3, 0.0, Color(1.0, 0.38, 0.05), 4.5),
		"art_ice_glow": Materials._m(Color(0.6, 0.85, 1.0), null, null, 0.2, 0.0, Color(0.45, 0.78, 1.0), 3.6),
		"art_ice": Materials._m(Color(0.62, 0.86, 1.0), null, null, 0.05, 0.1, Color(0.3, 0.6, 1.0), 0.9),
		"void_glow": Materials._m(Color(0.75, 0.45, 1.0), null, null, 0.3, 0.0, Color(0.62, 0.3, 1.0), 4.0),
		"void_dim": Materials._m(Color(0.45, 0.3, 0.7), null, null, 0.3, 0.0, Color(0.4, 0.22, 0.9), 1.2),
		"teal_glow": Materials._m(Color(0.35, 1.0, 0.85), null, null, 0.3, 0.0, Color(0.2, 0.95, 0.75), 3.4),
		"silver": Materials._m(Color(0.82, 0.84, 0.88), null, null, 0.25, 0.9),
		"bronze": Materials._m(Color(0.55, 0.36, 0.2), null, null, 0.4, 0.8),
		"water_clear": Materials._m(Color(0.25, 0.5, 0.6, 0.62), null, null, 0.05, 0.1),
		"dark_water": Materials._m(Color(0.03, 0.12, 0.14, 0.9), null, null, 0.05, 0.2, Color(0.05, 0.45, 0.4), 0.45),
		"void_floor": Materials._m(Color(0.09, 0.08, 0.12), textures["stone"], textures["stone_n"], 0.35, 0.2),
		"veil": Materials._m(Color(0.3, 0.75, 0.7, 0.55), null, null, 0.3, 0.0, Color(0.2, 0.7, 0.6), 1.6),
		"void_veil": Materials._m(Color(0.6, 0.4, 1.0, 0.6), null, null, 0.3, 0.0, Color(0.6, 0.35, 1.0), 2.2),
		"light_veil": Materials._m(Color(1.0, 0.95, 0.85, 0.5), null, null, 0.3, 0.0, Color(1.0, 0.9, 0.75), 2.5),
		"black": Materials._m(Color(0.01, 0.01, 0.015), null, null, 1.0),
		"mural": Materials._m(Color(0.62, 0.56, 0.48), textures["stone"], textures["stone_n"], 0.9),
	}
	for k in ["water_clear", "dark_water", "veil", "void_veil", "light_veil"]:
		var mt := add[k] as StandardMaterial3D
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if k.ends_with("veil") else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	(add["art_ice"] as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	(add["art_ice"] as StandardMaterial3D).albedo_color.a = 0.82
	for k: String in add:
		(add[k] as Material).resource_name = k
		mats[k] = add[k]


# ---------------------------------------------------------------- земля и размещение

func ground_y(x: float, z: float, top: float = 900.0, bottom: float = -400.0) -> float:
	if ground_space == null:
		return 0.0
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, bottom, z))
	var r := ground_space.intersect_ray(q)
	return float(r.position.y) if not r.is_empty() else -999.0


func gpos(x: float, z: float, top: float = 900.0) -> Vector3:
	return Vector3(x, ground_y(x, z, top), z)


func _node(parent: Node, name: String, script_path: String = "", pos: Vector3 = Vector3.ZERO, yaw: float = 0.0) -> Node3D:
	var n := Node3D.new()
	n.name = name
	if script_path != "":
		n.set_script(load(script_path))
	n.position = pos
	n.rotation.y = yaw
	parent.add_child(n)
	return n


func _marker(parent: Node, name: String, pos: Vector3, yaw: float) -> Marker3D:
	var m := Marker3D.new()
	m.name = name
	m.position = pos
	m.rotation.y = yaw
	parent.add_child(m)
	return m


## Меш, нарисованный функцией fn, как отдельный узел (локальные координаты).
func _mesh_node(parent: Node3D, name: String, fn: Callable, t: Transform3D = Transform3D.IDENTITY) -> MeshInstance3D:
	begin()
	fn.call()
	var mesh := finish(name)
	if mesh == null:
		return null
	return _inst(parent, name, mesh, t)


func _box_shape(parent: Node3D, name: String, center: Vector3, size: Vector3, basis: Basis = Basis.IDENTITY) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.name = name
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(basis, center)
	parent.add_child(cs)
	return cs


## Все накопленные _wc/_place-коллизии — в одно статическое тело.
func flush_collision(parent: Node3D, name: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = name
	parent.add_child(body)
	for i in wshapes.size():
		var cs := CollisionShape3D.new()
		cs.name = "S%04d" % i
		cs.transform = wshapes[i][0]
		cs.shape = wshapes[i][1]
		body.add_child(cs)
	wshapes.clear()
	return body


## Огоньки-искры произвольного цвета (магия, пыль, листья).
func _motes(parent: Node3D, name: String, pos: Vector3, box: Vector3, col: Color, amount: int, size: float = 0.08, rise: float = 0.4, life: float = 6.0) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = name
	p.position = pos
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.3
	pm.gravity = Vector3(0, rise, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	var grad := Gradient.new()
	grad.set_color(0, Color(col, 0.0))
	grad.add_point(0.2, col)
	grad.add_point(0.8, col)
	grad.set_color(grad.get_point_count() - 1, Color(col, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	qm.vertex_color_use_as_albedo = true
	qm.albedo_texture = _soft_dot()
	q.material = qm
	p.draw_pass_1 = q
	p.visibility_aabb = AABB(-box - Vector3.ONE * 4.0, box * 2.0 + Vector3.ONE * 8.0 + Vector3(0, life * maxf(rise, 0.5) * 2.0, 0))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p


var _dot_tex: ImageTexture


func _soft_dot() -> ImageTexture:
	if _dot_tex != null:
		return _dot_tex
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	_dot_tex = ImageTexture.create_from_image(img)
	_dot_tex.resource_name = "soft_dot"
	return _dot_tex


func _omni(parent: Node3D, pos: Vector3, col: Color, energy: float, range_m: float, fade: float = 160.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = _uid("Light")
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = range_m
	l.omni_attenuation = 1.2
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = fade
	l.distance_fade_length = 40.0
	parent.add_child(l)
	return l


# ---------------------------------------------------------------- мелкие модели деревни

func _mesh_flower_box() -> ArrayMesh:
	m("wood").box(Vector3(0, 0.0, 0), Vector3(1.3, 0.24, 0.3))
	m("planks").box(Vector3(0, -0.13, 0), Vector3(1.38, 0.04, 0.34))
	for sx: float in [-0.55, 0.55]:
		m("iron").box(Vector3(sx, -0.22, -0.1), Vector3(0.04, 0.22, 0.04))
	m("soil").box(Vector3(0, 0.12, 0), Vector3(1.22, 0.02, 0.24))
	var cols := ["flower_red", "flower_yellow", "flower_violet"]
	for k in 9:
		var x := -0.52 + k * 0.13
		m("leaves").box(Vector3(x, 0.2, 0.02 * (k % 2)), Vector3(0.12, 0.16, 0.12), Vector3(0, k * 0.7, 0))
		sphere(cols[k % 3], Vector3(x + 0.02, 0.31, 0.03 * ((k + 1) % 2)), 0.055, 6, 3)
	return finish("fi_flower_box")


func _mesh_lantern() -> ArrayMesh:
	# кронштейн от стены (локально: стена в -Z, наружу +Z)
	m("iron").box(Vector3(0, 0.25, 0.25), Vector3(0.05, 0.05, 0.5))
	m("iron").cyl(Vector3(0, 0.0, 0.05), Vector3(0, 0.25, 0.45), 0.018, 0.018, 4)
	m("iron").box(Vector3(0, 0.12, 0.02), Vector3(0.12, 0.4, 0.04))
	m("iron").cyl(Vector3(0, 0.25, 0.48), Vector3(0, 0.05, 0.48), 0.012, 0.012, 4)
	# фонарь
	m("iron").cyl(Vector3(0, 0.02, 0.48), Vector3(0, -0.04, 0.48), 0.13, 0.17, 6)
	m("lantern_glow").cyl(Vector3(0, -0.04, 0.48), Vector3(0, -0.32, 0.48), 0.11, 0.11, 6)
	m("iron").cyl(Vector3(0, -0.32, 0.48), Vector3(0, -0.36, 0.48), 0.14, 0.12, 6)
	for k in 6:
		var a := TAU * k / 6.0
		m("iron").box(Vector3(cos(a) * 0.12, -0.18, 0.48 + sin(a) * 0.12), Vector3(0.018, 0.3, 0.018))
	return finish("fi_lantern")


func _mesh_finial() -> ArrayMesh:
	# украшение конька крыши: изогнутый «рог» из тёмного дерева с золотым наконечником
	taper("wood", PackedVector3Array([Vector3(0, -0.2, 0), Vector3(0, 0.25, 0.05), Vector3(0, 0.55, 0.25), Vector3(0, 0.72, 0.52)]), 0.14, 0.05, 6)
	sphere("gold", Vector3(0, 0.76, 0.58), 0.07, 6, 4)
	m("wood").box(Vector3(0, -0.15, -0.05), Vector3(0.3, 0.18, 0.4))
	m("gold").box(Vector3(0, -0.04, -0.05), Vector3(0.32, 0.04, 0.42))
	return finish("fi_finial")


func _mesh_step() -> ArrayMesh:
	m("stone").box(Vector3(0, 0.09, 0), Vector3(1.8, 0.18, 0.8))
	m("stone_dark").box(Vector3(0, 0.2, -0.05), Vector3(1.55, 0.06, 0.62))
	return finish("fi_step")


# ---------------------------------------------------------------- артефакты (модели + сцены)

func _art_core(id: String) -> void:
	match id:
		"heart_colossus":
			draw_rock("stone_dark", Vector3.ZERO, 0.42, 1.05, 9101, 8, 5)
			for k in 7:
				var a := TAU * k / 7.0
				var p := Vector3(cos(a) * 0.37, sin(k * 1.7) * 0.22, sin(a) * 0.37)
				m("art_stone_glow").box(p, Vector3(0.05, 0.36, 0.035), Vector3(k * 0.5, -a, 0.4))
			glyph("art_gold_glow", Vector3(0, 0.08, 0.43), Vector3.RIGHT, Vector3.UP, 0.32)
			glyph("art_gold_glow", Vector3(0, 0.05, -0.43), Vector3.LEFT, Vector3.UP, 0.3)
			sphere("art_stone_glow", Vector3.ZERO, 0.3, 8, 5)
		"core_magma_tyrant":
			sphere("art_fire_glow", Vector3.ZERO, 0.3, 8, 5)
			for k in 9:
				var a := TAU * k / 9.0
				var b := 0.6 * sin(k * 2.3)
				var d := Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b))
				taper("obsidian", PackedVector3Array([d * 0.18, d * 0.48]), 0.16, 0.02, 5)
			ring_tube("art_fire_glow", Vector3.ZERO, Vector3.RIGHT, Vector3(0, 0, 1), 0.46, 0.02, 24, 4)
			glyph("art_gold_glow", Vector3(0, 0.0, 0.5), Vector3.RIGHT, Vector3.UP, 0.22)
		"heart_frost_yeti":
			for k in 7:
				var a := TAU * k / 7.0
				var tilt := 0.35 + 0.15 * (k % 2)
				var d := Vector3(cos(a) * sin(tilt), cos(tilt), sin(a) * sin(tilt))
				taper("art_ice", PackedVector3Array([-d * 0.25, d * 0.55]), 0.13, 0.01, 6)
			taper("art_ice", PackedVector3Array([Vector3(0, -0.5, 0), Vector3(0, 0.75, 0)]), 0.2, 0.01, 6)
			sphere("art_ice_glow", Vector3.ZERO, 0.17, 8, 5)
			ring_tube("silver", Vector3(0, -0.12, 0), Vector3.RIGHT, Vector3(0, 0, 1), 0.38, 0.03, 24, 5)
			glyph("art_ice_glow", Vector3(0, -0.12, 0.42), Vector3.RIGHT, Vector3.UP, 0.18)


func _art_frag(id: String, k: int) -> void:
	match id:
		"heart_colossus":
			draw_rock("stone_dark", Vector3.ZERO, 0.09, 0.9, 9200 + k, 6, 3)
			m("art_stone_glow").box(Vector3(0, 0, 0.07), Vector3(0.05, 0.05, 0.02))
		"core_magma_tyrant":
			taper("obsidian", PackedVector3Array([Vector3(0, -0.1, 0), Vector3(0, 0.12, 0)]), 0.06, 0.01, 4)
			m("art_fire_glow").box(Vector3(0, 0, 0), Vector3(0.03, 0.12, 0.08))
		"heart_frost_yeti":
			taper("art_ice", PackedVector3Array([Vector3(0, -0.12, 0), Vector3(0, 0.14, 0)]), 0.05, 0.01, 5)


func art_color(id: String) -> Color:
	match id:
		"heart_colossus":
			return Color(0.6, 1.0, 0.4)
		"core_magma_tyrant":
			return Color(1.0, 0.45, 0.12)
	return Color(0.5, 0.8, 1.0)


## Сохранить сцены моделей и подбираемых наград для трёх артефактов.
func save_artifact_scenes() -> Error:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(GDIR + "artifacts"))
	for id: String in ART_IDS:
		var v := _build_artifact_visual(id)
		var err := _pack_save(v, GDIR + "artifacts/Artifact_%s.tscn" % id)
		if err != OK:
			return err
		var pick := Node3D.new()
		pick.name = "Pickup_" + id
		pick.set_script(load(GSDIR + "artifact_pickup.gd"))
		pick.set("artifact_id", id)
		var holder := Node3D.new()
		holder.name = "Model"
		holder.position = Vector3(0, 1.4, 0)
		pick.add_child(holder)
		var inst := (load(GDIR + "artifacts/Artifact_%s.tscn" % id) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		inst.name = "Visual"
		holder.add_child(inst)
		inst.scale = Vector3.ONE * 1.4
		# столб света над наградой
		var col := art_color(id)
		_motes(pick, "Rise", Vector3(0, 1.2, 0), Vector3(0.6, 0.8, 0.6), col, 40, 0.12, 0.8, 3.0)
		var beam := MeshInstance3D.new()
		beam.name = "Beam"
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.35
		cyl.bottom_radius = 0.6
		cyl.height = 14.0
		var bm := StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		bm.albedo_color = Color(col, 0.12)
		bm.cull_mode = BaseMaterial3D.CULL_DISABLED
		cyl.material = bm
		beam.mesh = cyl
		beam.position = Vector3(0, 7.0, 0)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pick.add_child(beam)
		var l := OmniLight3D.new()
		l.name = "Light"
		l.light_color = col
		l.light_energy = 2.5
		l.omni_range = 9.0
		l.position = Vector3(0, 1.6, 0)
		pick.add_child(l)
		err = _pack_save(pick, GDIR + "artifacts/Pickup_%s.tscn" % id)
		if err != OK:
			return err
	return OK


func _build_artifact_visual(id: String) -> Node3D:
	var v := Node3D.new()
	v.name = "Artifact_" + id
	v.set_script(load(GSDIR + "artifact_visual.gd"))
	var core := Node3D.new()
	core.name = "Core"
	v.add_child(core)
	_mesh_node(core, "Mesh", func() -> void: _art_core(id))
	var fr := Node3D.new()
	fr.name = "Fragments"
	v.add_child(fr)
	for k in 6:
		var a := TAU * k / 6.0
		var mi := _mesh_node(fr, "F%d" % k, func() -> void: _art_frag(id, k))
		if mi != null:
			mi.position = Vector3(cos(a) * 0.75, sin(k * 1.9) * 0.25, sin(a) * 0.75)
	var l := OmniLight3D.new()
	l.name = "Glow"
	l.light_color = art_color(id)
	l.light_energy = 1.6
	l.omni_range = 4.5
	v.add_child(l)
	_motes(v, "Aura", Vector3.ZERO, Vector3(0.5, 0.5, 0.5), art_color(id), 24, 0.06, 0.15, 2.5)
	return v


# ---------------------------------------------------------------- сохранение

func save_shared_resources(dir: String) -> Error:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir + "textures"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir + "materials"))
	for k in textures:
		var err := _save_res(textures[k], dir + "textures/%s.res" % k)
		if err != OK:
			return err
	for k in mats:
		var err := _save_res(mats[k], dir + "materials/%s.tres" % k)
		if err != OK:
			return err
	return OK


## Владелец для сохранения; внутрь вложенных сцен (instance) не заходим.
func _own(n: Node, root_node: Node) -> void:
	for c in n.get_children():
		c.owner = root_node
		if c.scene_file_path == "":
			_own(c, root_node)


func _pack_save(root_node: Node, path: String) -> Error:
	_own(root_node, root_node)
	var ps := PackedScene.new()
	var err := ps.pack(root_node)
	root_node.free()
	if err != OK:
		return err
	var flags := ResourceSaver.FLAG_COMPRESS if path.ends_with(".scn") else 0
	return ResourceSaver.save(ps, path, flags)


## Игрок-герой (третье лицо, выбранный в меню персонаж) — вложенная сцена game/GameHero.tscn.
func _hero_player(parent: Node, pos: Vector3, yaw: float = 0.0) -> Node3D:
	var p := (load("res://game/GameHero.tscn") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	p.name = "Player"
	p.position = pos
	p.rotation.y = yaw
	parent.add_child(p)
	return p

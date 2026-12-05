extends Control
## Концепт-лист класса: мужчина и женщина спереди, в 3/4 и сзади, оружие крупно, лица крупно, описание.
## Открывается кнопкой «Концепт-лист» на экране выбора; ◀ ▶ — другой класс, «Назад» — к выбору героя.

const HeroData := preload("res://Characters/Heroes/scripts/hero_data.gd")
const SELECT_SCENE := "res://Characters/Heroes/CharacterSelect.tscn"

@export_enum("swordsman", "paladin", "archer") var hero_class := "swordsman"
## true — без кнопок (для сохранения картинки).
@export var for_render := false

const PAPER := Color(0.84, 0.83, 0.8)
const INK := Color(0.13, 0.14, 0.17)


func _ready() -> void:
	if not for_render and Engine.has_meta("sheet_class"):
		hero_class = String(Engine.get_meta("sheet_class"))
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	for c in get_children():
		c.queue_free()
	var bg := ColorRect.new()
	bg.color = PAPER
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var cd: Dictionary = HeroData.CLASSES[hero_class]
	var m_id := HeroData.hero_for(hero_class, false)
	var f_id := HeroData.hero_for(hero_class, true)
	var m: Dictionary = HeroData.HEROES[m_id]
	var f: Dictionary = HeroData.HEROES[f_id]

	var main := VBoxContainer.new()
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.offset_left = 24
	main.offset_right = -24
	main.offset_top = 14
	main.offset_bottom = -14
	main.add_theme_constant_override("separation", 8)
	add_child(main)

	var head := HBoxContainer.new()
	main.add_child(head)
	var t := _label("КОНЦЕПТ-ЛИСТ · %s · %s и %s" % [String(cd["title"]).to_upper(), String(m["name"]).to_upper(), String(f["name"]).to_upper()], 26)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(t)
	head.add_child(_label("%s  ·  рост: %s %d см, %s %d см" % [cd["role"], m["name"], int(round(m["height"] * 100)), f["name"], int(round(f["height"] * 100))], 15))
	if not for_render:
		for txt in ["◀", "▶", "Назад"]:
			var b := Button.new()
			b.text = txt
			b.custom_minimum_size = Vector2(56 if txt.length() == 1 else 110, 38)
			head.add_child(b)
			b.pressed.connect(_on_button.bind(txt))

	# Ряд фигур: мужчина (3 вида) | женщина (3 вида).
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.size_flags_stretch_ratio = 2.1
	row.add_theme_constant_override("separation", 6)
	main.add_child(row)
	var views := [["спереди", 0.0], ["три четверти", 38.0], ["сзади", 180.0]]
	for id in [m_id, f_id]:
		for v in views:
			row.add_child(_view_body(id, v[1], "%s — %s" % [HeroData.HEROES[id]["name"], v[0]]))

	# Нижний ряд: оружие, лица, текст.
	var row2 := HBoxContainer.new()
	row2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row2.add_theme_constant_override("separation", 6)
	main.add_child(row2)
	var wv := _view_weapon(m_id, "Оружие: " + String(cd["weapon"]))
	wv.size_flags_stretch_ratio = 1.6
	row2.add_child(wv)
	row2.add_child(_view_face(m_id, "Лицо — " + String(m["name"])))
	row2.add_child(_view_face(f_id, "Лицо — " + String(f["name"])))
	var txt_box := VBoxContainer.new()
	txt_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt_box.size_flags_stretch_ratio = 0.01
	txt_box.custom_minimum_size = Vector2(560, 0)
	row2.add_child(txt_box)
	var d := _label(String(cd["desc"]), 14)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size.x = 560
	txt_box.add_child(d)
	var p := _label("Характер: " + String(cd["personality"]), 14)
	p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.custom_minimum_size.x = 560
	txt_box.add_child(p)
	var st := ""
	var stats: Dictionary = cd["stats"]
	for k in stats:
		st += "%s  %s\n" % [k, "■".repeat(stats[k]) + "□".repeat(10 - stats[k])]
	txt_box.add_child(_label(st.strip_edges(), 13))


func _label(s: String, size: int) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", INK)
	return l


## Окошко с собственным 3D-миром: свет, фон, герой.
func _make_view(caption: String) -> Array:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 2)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(16, 16)
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(svc)
	var vp := SubViewport.new()
	vp.size = Vector2i(16, 16)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(vp)
	var cap := _label(caption, 14)
	cap.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cap.tooltip_text = caption
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(cap)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = PAPER * 0.93
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.86, 0.9)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.1
	env.ssao_enabled = true
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30, 28, 0)
	key.light_energy = 1.5
	key.shadow_enabled = true
	vp.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, -60, 0)
	fill.light_energy = 0.45
	vp.add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 180, 0)
	rim.light_energy = 0.9
	vp.add_child(rim)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	return [box, vp, cam]


func _hero(id: String, vp: SubViewport) -> Node3D:
	var h: Node3D = (load(HeroData.scene_path(id)) as PackedScene).instantiate()
	h.set("start_animation", &"")
	vp.add_child(h)
	var ap: AnimationPlayer = h.get_node("AnimationPlayer")
	ap.autoplay = &""
	ap.play(&"idle")
	ap.seek(0.0, true)
	ap.pause()
	return h


func _view_body(id: String, angle: float, caption: String) -> Control:
	var v := _make_view(caption)
	var h := _hero(id, v[1])
	h.rotation_degrees.y = -angle
	var cam: Camera3D = v[2]
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = 2.02
	cam.position = Vector3(0, 0.99, 6)
	return v[0]


func _view_face(id: String, caption: String) -> Control:
	var v := _make_view(caption)
	var h := _hero(id, v[1])
	var cam: Camera3D = v[2]
	cam.size = 0.3
	var ht := float(HeroData.HEROES[id]["height"])
	cam.position = Vector3(0, ht * 0.94, 3)
	(v[0] as Control).size_flags_stretch_ratio = 0.8
	return v[0]


func _view_weapon(id: String, caption: String) -> Control:
	var v := _make_view(caption)
	var h := _hero(id, v[1])
	var bone := "WeaponL" if hero_class == "archer" else "WeaponR"
	var mi := h.find_child(bone + "Mesh", true, false) as MeshInstance3D
	var cam: Camera3D = v[2]
	h.visible = false
	if mi == null:
		return v[0]
	var w := MeshInstance3D.new()
	w.mesh = mi.mesh
	var holder := Node3D.new()
	(v[1] as SubViewport).add_child(holder)
	holder.add_child(w)
	# Самая длинная ось оружия — по горизонтали, вторая (изгиб лука, гарда) — по вертикали.
	var ab := mi.mesh.get_aabb()
	var sz := ab.size
	var order := [0, 1, 2]
	order.sort_custom(func(a: int, c: int) -> bool: return sz[a] > sz[c])
	var cols := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	cols[order[0]] = Vector3.RIGHT
	cols[order[1]] = Vector3.UP
	cols[order[2]] = Vector3.BACK
	var b := Basis(cols[0], cols[1], cols[2])
	if b.determinant() < 0.0:
		cols[order[2]] = Vector3.FORWARD
		b = Basis(cols[0], cols[1], cols[2])
	w.transform = Transform3D(b, -(b * ab.get_center()))
	holder.rotation_degrees = Vector3(18, 0, 0)
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = maxf(sz.x, maxf(sz.y, sz.z)) * 1.12
	cam.position = Vector3(0, 0, 4)
	return v[0]


func _on_button(txt: String) -> void:
	var i := HeroData.CLASS_ORDER.find(hero_class)
	match txt:
		"◀":
			hero_class = HeroData.CLASS_ORDER[(i + 2) % 3]
			_build()
		"▶":
			hero_class = HeroData.CLASS_ORDER[(i + 1) % 3]
			_build()
		_:
			get_tree().change_scene_to_file(SELECT_SCENE)

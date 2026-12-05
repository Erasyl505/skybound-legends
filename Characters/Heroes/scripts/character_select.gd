extends Node3D
## Экран выбора героя: класс (Мечник / Паладин / Лучник) → пол (мужчина / женщина) → «Начать».
## Герой стоит на маленьком парящем острове, его можно вращать мышью (зажать ЛКМ и тянуть).

const HeroData := preload("res://Characters/Heroes/scripts/hero_data.gd")
const PLAY_SCENE := "res://Characters/Heroes/PlayFireIsland.tscn"
const SHEET_SCENE := "res://Characters/Heroes/ConceptSheet.tscn"

const ACCENT := {
	"swordsman": Color(0.35, 0.55, 0.95),
	"paladin": Color(0.95, 0.78, 0.35),
	"archer": Color(0.45, 0.85, 0.5),
}

var cls := "swordsman"
var female := false
var hero_node: Node3D
var stage: Node3D
var _drag := false
var _spin := 0.0
var _cache := {}

var class_buttons := {}
var btn_male: Button
var btn_female: Button
var lbl_name: Label
var lbl_role: Label
var lbl_desc: Label
var lbl_pers: Label
var lbl_weapon: Label
var stat_box: VBoxContainer


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if Engine.has_meta("selected_hero"):
		var id := HeroData.selected()
		cls = HeroData.HEROES[id]["cls"]
		female = HeroData.HEROES[id]["female"]
	_build_world()
	_build_ui()
	_refresh()


# ---------------------------------------------------------------- 3D

func _build_world() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.24, 0.42, 0.72)
	sm.sky_horizon_color = Color(0.78, 0.74, 0.7)
	sm.ground_horizon_color = Color(0.7, 0.66, 0.62)
	sm.ground_bottom_color = Color(0.2, 0.26, 0.38)
	sm.sun_angle_max = 20.0
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.fog_enabled = true
	env.fog_light_color = Color(0.75, 0.78, 0.85)
	env.fog_density = 0.004
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 30, 0)
	sun.light_energy = 1.5
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, 200, 0)
	rim.light_energy = 0.9
	rim.light_color = Color(0.7, 0.8, 1.0)
	add_child(rim)
	stage = Node3D.new()
	add_child(stage)
	_build_islet(stage, Vector3.ZERO, 1.6, 1.0)
	# Далёкие парящие острова фоном.
	var far := [[Vector3(-30, -9, -70), 5.0], [Vector3(34, -4, -85), 6.0], [Vector3(-60, 4, -120), 8.0], [Vector3(18, -14, -50), 2.5]]
	for f in far:
		_build_islet(self, f[0], f[1], 0.0)
	var cam := Camera3D.new()
	cam.fov = 30
	add_child(cam)
	cam.look_at_from_position(Vector3(0.1, 1.25, 5.4), Vector3(0.1, 0.92, 0))
	cam.make_current()


## Маленький парящий остров: травяная шапка, каменное «днище» конусом, пара камней.
func _build_islet(parent: Node3D, pos: Vector3, r: float, rough: float) -> void:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color(0.42, 0.38, 0.35)
	rock.roughness = 0.95
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.32, 0.5, 0.24)
	grass.roughness = 0.9
	var top := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r * 0.92
	cm.height = 0.18
	cm.radial_segments = 40
	top.mesh = cm
	top.position.y = -0.09
	top.material_override = grass
	root.add_child(top)
	var cone := MeshInstance3D.new()
	var cc := CylinderMesh.new()
	cc.top_radius = r * 0.93
	cc.bottom_radius = r * 0.08
	cc.height = r * 1.6
	cc.radial_segments = 14
	cc.rings = 3
	cone.mesh = cc
	cone.position.y = -0.18 - r * 0.8
	cone.material_override = rock
	root.add_child(cone)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(r * 1000.0)
	for i in 5:
		var st := MeshInstance3D.new()
		var sp := SphereMesh.new()
		var s := r * rng.randf_range(0.18, 0.32)
		sp.radius = s
		sp.height = s * 1.5
		sp.radial_segments = 8
		sp.rings = 4
		st.mesh = sp
		var a := TAU * i / 5.0 + rng.randf() * 0.6
		st.position = Vector3(cos(a) * r * 0.75, -0.3 - rng.randf() * r * 0.6, sin(a) * r * 0.75)
		st.material_override = rock
		root.add_child(st)
	if rough > 0.0:
		# Каменное кольцо-постамент под героем.
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = r * 0.55
		tm.outer_radius = r * 0.62
		ring.mesh = tm
		ring.scale = Vector3(1, 0.25, 1)
		ring.position.y = 0.0
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color(0.55, 0.52, 0.48)
		ring.material_override = rm
		root.add_child(ring)


func _show_hero(id: String) -> void:
	if hero_node:
		hero_node.queue_free()
	var ps: PackedScene = _cache.get(id)
	if ps == null:
		ps = load(HeroData.scene_path(id))
		_cache[id] = ps
	hero_node = ps.instantiate()
	hero_node.set("start_animation", &"pose")
	hero_node.rotation.y = _spin
	stage.add_child(hero_node)


func _process(dt: float) -> void:
	if hero_node:
		hero_node.rotation.y = _spin
	stage.position.y = sin(Time.get_ticks_msec() * 0.0012) * 0.025


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_drag = e.pressed
	elif e is InputEventMouseMotion and _drag:
		_spin += e.relative.x * 0.01


# ---------------------------------------------------------------- UI

func _panel_style(alpha: float = 0.62) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.06, 0.08, 0.12, alpha)
	s.set_corner_radius_all(10)
	s.set_content_margin_all(16)
	s.border_color = Color(1, 1, 1, 0.12)
	s.set_border_width_all(1)
	return s


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var title := Label.new()
	title.text = "ВЫБОР ГЕРОЯ"
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	title.add_theme_constant_override("outline_size", 8)
	title.position = Vector2(36, 22)
	root.add_child(title)

	# Левая колонка: классы и пол.
	var left := PanelContainer.new()
	left.add_theme_stylebox_override("panel", _panel_style())
	left.anchor_top = 0.0
	left.position = Vector2(32, 96)
	left.custom_minimum_size = Vector2(300, 0)
	root.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	left.add_child(lv)
	var cap := Label.new()
	cap.text = "Класс"
	cap.add_theme_font_size_override("font_size", 20)
	lv.add_child(cap)
	for c in HeroData.CLASS_ORDER:
		var b := Button.new()
		b.text = "  %s\n  %s" % [HeroData.CLASSES[c]["title"], HeroData.CLASSES[c]["role"]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(268, 64)
		b.toggle_mode = true
		b.add_theme_font_size_override("font_size", 17)
		b.pressed.connect(func() -> void: _set_class(c))
		lv.add_child(b)
		class_buttons[c] = b
	var cap2 := Label.new()
	cap2.text = "Пол"
	cap2.add_theme_font_size_override("font_size", 20)
	lv.add_child(cap2)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	lv.add_child(hb)
	btn_male = Button.new()
	btn_male.text = "Мужчина"
	btn_male.toggle_mode = true
	btn_male.custom_minimum_size = Vector2(130, 44)
	btn_male.pressed.connect(func() -> void: _set_female(false))
	hb.add_child(btn_male)
	btn_female = Button.new()
	btn_female.text = "Женщина"
	btn_female.toggle_mode = true
	btn_female.custom_minimum_size = Vector2(130, 44)
	btn_female.pressed.connect(func() -> void: _set_female(true))
	hb.add_child(btn_female)
	var hint := Label.new()
	hint.text = "Зажмите ЛКМ на герое и тяните,\nчтобы повернуть его."
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
	lv.add_child(hint)

	# Правая колонка: описание и характеристики.
	var right := PanelContainer.new()
	right.add_theme_stylebox_override("panel", _panel_style())
	right.anchor_left = 1.0
	right.anchor_right = 1.0
	right.offset_left = -450
	right.offset_right = -32
	right.offset_top = 84
	root.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 5)
	right.add_child(rv)
	lbl_name = Label.new()
	lbl_name.add_theme_font_size_override("font_size", 30)
	rv.add_child(lbl_name)
	lbl_role = Label.new()
	lbl_role.add_theme_font_size_override("font_size", 18)
	rv.add_child(lbl_role)
	lbl_desc = Label.new()
	lbl_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_desc.custom_minimum_size = Vector2(380, 0)
	lbl_desc.add_theme_font_size_override("font_size", 14)
	rv.add_child(lbl_desc)
	lbl_pers = Label.new()
	lbl_pers.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_pers.custom_minimum_size = Vector2(380, 0)
	lbl_pers.add_theme_font_size_override("font_size", 13)
	lbl_pers.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	rv.add_child(lbl_pers)
	lbl_weapon = Label.new()
	lbl_weapon.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_weapon.custom_minimum_size = Vector2(380, 0)
	lbl_weapon.add_theme_font_size_override("font_size", 14)
	rv.add_child(lbl_weapon)
	stat_box = VBoxContainer.new()
	stat_box.add_theme_constant_override("separation", 4)
	rv.add_child(stat_box)

	# Кнопки под характеристиками.
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	rv.add_child(gap)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	rv.add_child(bottom)
	var sheet := Button.new()
	sheet.text = "Концепт-лист"
	sheet.custom_minimum_size = Vector2(150, 50)
	sheet.add_theme_font_size_override("font_size", 18)
	sheet.pressed.connect(_open_sheet)
	bottom.add_child(sheet)
	var start := Button.new()
	start.text = "НАЧАТЬ ИГРУ"
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.custom_minimum_size = Vector2(0, 50)
	start.add_theme_font_size_override("font_size", 24)
	start.pressed.connect(_start)
	bottom.add_child(start)


func _set_class(c: String) -> void:
	cls = c
	_refresh()


func _set_female(f: bool) -> void:
	female = f
	_refresh()


func _refresh() -> void:
	var id := HeroData.hero_for(cls, female)
	HeroData.select(id)
	var cd: Dictionary = HeroData.CLASSES[cls]
	var acc: Color = ACCENT[cls]
	for c in class_buttons:
		(class_buttons[c] as Button).button_pressed = (c == cls)
	btn_male.button_pressed = not female
	btn_female.button_pressed = female
	var info: Dictionary = HeroData.HEROES[id]
	lbl_name.text = "%s — %s" % [info["name"], cd["title"]]
	lbl_name.add_theme_color_override("font_color", acc)
	lbl_role.text = "%s · рост %d см" % [cd["role"], int(round(float(info["height"]) * 100.0))]
	lbl_desc.text = cd["desc"]
	lbl_pers.text = "Характер: " + String(cd["personality"])
	lbl_weapon.text = "Оружие: " + String(cd["weapon"])
	for ch in stat_box.get_children():
		ch.queue_free()
	var stats: Dictionary = cd["stats"]
	for k in stats:
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = k
		l.custom_minimum_size = Vector2(110, 0)
		row.add_child(l)
		var bar := ProgressBar.new()
		bar.max_value = 10
		bar.value = stats[k]
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(250, 14)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fill := StyleBoxFlat.new()
		fill.bg_color = acc
		fill.set_corner_radius_all(3)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(1, 1, 1, 0.1)
		bg.set_corner_radius_all(3)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", bg)
		row.add_child(bar)
		stat_box.add_child(row)
	_show_hero(id)


func _start() -> void:
	HeroData.select(HeroData.hero_for(cls, female))
	get_tree().change_scene_to_file(PLAY_SCENE)


func _open_sheet() -> void:
	Engine.set_meta("sheet_class", cls)
	get_tree().change_scene_to_file(SHEET_SCENE)

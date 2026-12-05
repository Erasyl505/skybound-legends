extends Node
## Главное меню и выбор героя прямо на Первом острове.
##  • камера медленно облетает парящий остров, слева — «Начать приключение / Продолжить / Настройки / Выйти»;
##  • «Начать» — камера перелетает к каменному постаменту у деревни, там стоит герой: класс, пол, описание;
##  • «В путь!» — герой появляется на острове, начинается игра.
## Создаётся корнем острова (island_world.gd), пока GameState.menu_done == false.

const UIStyle := preload("res://game/scripts/ui_style.gd")
const HeroData := preload("res://Characters/Heroes/scripts/hero_data.gd")
const HERO_SCENE := "res://game/GameHero.tscn"
const RDB := preload("res://game/rpg/rpg_db.gd")
const INTRO_SCENE := "res://game/Intro.tscn"

const ACCENT := {
	"swordsman": Color(0.45, 0.65, 1.0),
	"paladin": Color(1.0, 0.8, 0.38),
	"archer": Color(0.5, 0.92, 0.55),
}

## Центр облёта (над деревней) и параметры камеры.
@export var orbit_center := Vector3(-20, 30, 60)
@export var orbit_radius := 640.0
@export var orbit_height := 230.0
## Постамент выбора героя: точка на земле и куда смотрит герой (на камеру).
@export var podium_xz := Vector2(0, 262)
@export var podium_cam_dir := Vector2(0.22, 1.0)

var world: Node3D
var player: Node
var cam: Camera3D
var ui: CanvasLayer
var fade: ColorRect
var main_box: Control
var select_box: Control
var settings_box: Control
var confirm_box: Control
var title_box: Control

var mode := "main"
var _ang := 0.0
var _cam_from: Transform3D
var _cam_to: Transform3D
var _fly := -1.0
var _fly_time := 2.4
var _podium: Node3D
var _stage: Node3D
var _hero: Node3D
var _hero_cache := {}
var _spin := 0.0
var _drag := false
var cls := "swordsman"
var _change_only := false
var female := false
var _class_btns := {}
var _btn_m: Button
var _btn_f: Button
var _lbl_name: Label
var _lbl_role: Label
var _lbl_desc: Label
var _lbl_extra: Label
var _stats: VBoxContainer
var _t := 0.0


func _ready() -> void:
	world = get_parent() as Node3D
	player = get_tree().get_first_node_in_group("player")
	_freeze_player(true)
	var gs := _gs()
	if gs != null and String(gs.get("hero")) != "" and HeroData.HEROES.has(String(gs.get("hero"))):
		var id := String(gs.get("hero"))
		cls = HeroData.HEROES[id]["cls"]
		female = HeroData.HEROES[id]["female"]
	cam = Camera3D.new()
	cam.name = "MenuCamera"
	cam.far = 8000.0
	cam.fov = 55.0
	world.add_child(cam)
	cam.make_current()
	_ang = 0.35
	_place_orbit(0.0)
	_build_podium()
	_build_ui()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show("main")
	fade.color.a = 1.0
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 0.0, 1.6)


func _gs() -> Node:
	return get_node_or_null("/root/GameState")


func _freeze_player(on: bool) -> void:
	if player == null or not is_instance_valid(player):
		return
	player.set("frozen", on)
	(player as Node3D).visible = not on
	var hud := player.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = not on


# ---------------------------------------------------------------- камера

func _orbit_xform(a: float) -> Transform3D:
	var p := orbit_center + Vector3(sin(a) * orbit_radius, orbit_height, cos(a) * orbit_radius)
	var look := orbit_center + Vector3(0, -30, 0)
	return Transform3D(Basis(), p).looking_at(look, Vector3.UP)


func _place_orbit(dt: float) -> void:
	_ang += dt * 0.022
	cam.global_transform = _orbit_xform(_ang)


func _podium_cam_xform() -> Transform3D:
	var base := _podium.global_position
	var d := Vector3(podium_cam_dir.x, 0, podium_cam_dir.y).normalized()
	var side := d.cross(Vector3.UP).normalized()
	# камера чуть сбоку, герой — в левой трети кадра, деревня позади
	var p := base + d * 3.5 + Vector3(0, 1.6, 0)
	return Transform3D(Basis(), p).looking_at(base + Vector3(0, 1.12, 0) - side * 0.55, Vector3.UP)


func _fly_to(t: Transform3D, seconds: float) -> void:
	_cam_from = cam.global_transform
	_cam_to = t
	_fly = 0.0
	_fly_time = seconds


func _process(dt: float) -> void:
	_t += dt
	if _fly >= 0.0:
		_fly += dt / _fly_time
		var k := clampf(_fly, 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		var o := _cam_from.origin.lerp(_cam_to.origin, k)
		# дуга вверх во время перелёта
		o.y += sin(k * PI) * 60.0 * (1.0 if mode == "select" else 0.5)
		var q := Quaternion(_cam_from.basis.orthonormalized()).slerp(Quaternion(_cam_to.basis.orthonormalized()), k)
		cam.global_transform = Transform3D(Basis(q), o)
		if _fly >= 1.0:
			_fly = -1.0
	elif mode == "main" or mode == "settings" or mode == "confirm":
		_place_orbit(dt)
	if _hero != null:
		_hero.rotation.y = _spin + _face_yaw()
	if _stage != null:
		_stage.rotation.y += dt * 0.15
	if title_box != null:
		title_box.modulate.a = 0.92 + sin(_t * 1.3) * 0.08


func _face_yaw() -> float:
	var d := Vector3(podium_cam_dir.x, 0, podium_cam_dir.y).normalized()
	return atan2(d.x, d.z)


func _unhandled_input(e: InputEvent) -> void:
	if mode != "select":
		return
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_drag = (e as InputEventMouseButton).pressed
	elif e is InputEventMouseMotion and _drag:
		_spin += (e as InputEventMouseMotion).relative.x * 0.01


# ---------------------------------------------------------------- постамент выбора

func _ground(x: float, z: float) -> float:
	var sp := world.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 400, z), Vector3(x, -200, z))
	if player is CollisionObject3D:
		q.exclude = [(player as CollisionObject3D).get_rid()]
	var r := sp.intersect_ray(q)
	return float(r["position"].y) if not r.is_empty() else 24.0


func _build_podium() -> void:
	_podium = Node3D.new()
	_podium.name = "HeroPodium"
	world.add_child(_podium)
	_podium.global_position = Vector3(podium_xz.x, _ground(podium_xz.x, podium_xz.y) - 0.05, podium_xz.y)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.5, 0.48, 0.45)
	stone.roughness = 0.9
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color(0.85, 0.66, 0.32)
	trim.metallic = 0.85
	trim.roughness = 0.35
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.85, 0.5)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.75, 0.35)
	glow.emission_energy_multiplier = 2.2
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for e: Array in [[1.55, 1.75, 0.35, 0.0, stone], [1.32, 1.4, 0.14, 0.35, stone], [1.42, 1.42, 0.05, 0.47, trim]]:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = e[0]
		cm.bottom_radius = e[1]
		cm.height = e[2]
		cm.radial_segments = 40
		cm.material = e[4]
		mi.mesh = cm
		mi.position.y = float(e[3]) + float(e[2]) * 0.5
		_podium.add_child(mi)
	_stage = Node3D.new()
	_stage.position.y = 0.52
	_podium.add_child(_stage)
	# светящийся рунный круг
	for i in 12:
		var a := TAU * i / 12.0
		var r := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.22, 0.012, 0.05)
		bm.material = glow
		r.mesh = bm
		r.position = Vector3(cos(a) * 1.18, 0.0, sin(a) * 1.18)
		r.rotation.y = -a
		_stage.add_child(r)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.0
	tm.outer_radius = 1.04
	tm.rings = 48
	tm.material = glow
	ring.mesh = tm
	ring.scale = Vector3(1, 0.2, 1)
	_stage.add_child(ring)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.85, 0.6)
	l.light_energy = 1.6
	l.omni_range = 6.0
	l.position = Vector3(0, 2.6, 0)
	_podium.add_child(l)
	var key := SpotLight3D.new()
	key.light_color = Color(1.0, 0.93, 0.82)
	key.light_energy = 3.0
	key.spot_range = 12.0
	key.spot_angle = 28.0
	var d := Vector3(podium_cam_dir.x, 0, podium_cam_dir.y).normalized()
	_podium.add_child(key)
	key.global_position = _podium.global_position + d * 4.0 + Vector3(0, 4.5, 0)
	key.look_at(_podium.global_position + Vector3(0, 1.0, 0), Vector3.UP)
	_podium.visible = false


func _show_hero() -> void:
	var id := HeroData.hero_for(cls, female)
	if _hero != null:
		_hero.queue_free()
	var ps: PackedScene = _hero_cache.get(id)
	if ps == null:
		ps = load(HeroData.scene_path(id))
		_hero_cache[id] = ps
	_hero = ps.instantiate()
	_hero.set("start_animation", &"pose")
	_podium.add_child(_hero)
	_hero.position.y = 0.52


# ---------------------------------------------------------------- интерфейс

func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 30
	add_child(ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)
	# лёгкое затемнение краёв (виньетка)
	var vig := TextureRect.new()
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vig.texture = _vignette()
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	root.add_child(vig)
	_build_main(root)
	_build_select(root)
	settings_box = load("res://game/scripts/settings_panel.gd").new()
	settings_box.anchor_left = 0.5
	settings_box.anchor_right = 0.5
	settings_box.anchor_top = 0.5
	settings_box.anchor_bottom = 0.5
	settings_box.offset_left = -120
	settings_box.offset_top = -320
	settings_box.connect("closed", func() -> void: _show("main"))
	root.add_child(settings_box)
	_build_confirm(root)
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)


func _vignette() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0, 0, 0, 0.72))
	g.set_offset(0, 0.55)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 1.05)
	gt.width = 256
	gt.height = 256
	return gt


func _build_main(root: Control) -> void:
	main_box = Control.new()
	main_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	main_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(main_box)
	# тёмная полоса слева под меню
	var band := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.02, 0.015, 0.02, 0.82))
	g.set_color(1, Color(0.02, 0.015, 0.02, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	band.texture = gt
	band.stretch_mode = TextureRect.STRETCH_SCALE
	band.anchor_bottom = 1.0
	band.offset_right = 760
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_box.add_child(band)
	title_box = VBoxContainer.new()
	title_box.position = Vector2(80, 70)
	main_box.add_child(title_box)
	var small := Label.new()
	small.text = "ХРОНИКИ НЕБЕСНЫХ КОРОЛЕВСТВ"
	UIStyle.text(small, 20, Color(0.85, 0.75, 0.55), true)
	title_box.add_child(small)
	var t := Label.new()
	t.text = "SKYBOUND\nLEGENDS"
	UIStyle.text(t, 68, UIStyle.GOLD, true)
	t.add_theme_constant_override("outline_size", 10)
	t.add_theme_color_override("font_outline_color", Color(0.12, 0.06, 0.0, 0.9))
	t.add_theme_constant_override("line_spacing", -12)
	title_box.add_child(t)
	var sub := Label.new()
	sub.text = "THE SHATTERED KINGDOM · Расколотое королевство"
	UIStyle.text(sub, 21, Color(0.92, 0.86, 0.74))
	title_box.add_child(sub)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.position = Vector2(84, 318)
	v.custom_minimum_size = Vector2(380, 0)
	main_box.add_child(v)
	var gs := _gs()
	var has := gs != null and bool(gs.call("has_progress")) and String(gs.get("hero")) != ""
	_menu_btn(v, "Начать игру").pressed.connect(_new_game)
	var cont := _menu_btn(v, "Продолжить")
	cont.pressed.connect(_continue)
	cont.disabled = not has
	if has:
		var info: Dictionary = gs.call("save_info")
		if not info.is_empty():
			cont.tooltip_text = "Сохранение от %s" % String(info.get("time", ""))
	var pick := _menu_btn(v, "Выбор персонажа")
	pick.pressed.connect(func() -> void: _go_select(has))
	_menu_btn(v, "Настройки").pressed.connect(func() -> void: _open_settings("general"))
	_menu_btn(v, "Настройки графики").pressed.connect(func() -> void: _open_settings("graphics"))
	_menu_btn(v, "Настройки звука").pressed.connect(func() -> void: _open_settings("audio"))
	_menu_btn(v, "Управление").pressed.connect(func() -> void: _open_settings("controls"))
	_menu_btn(v, "Выход").pressed.connect(func() -> void: get_tree().quit())
	var foot := Label.new()
	foot.text = "SKYBOUND LEGENDS: THE SHATTERED KINGDOM · Godot 4"
	UIStyle.text(foot, 14, Color(0.8, 0.75, 0.65, 0.7))
	foot.anchor_top = 1.0
	foot.anchor_bottom = 1.0
	foot.offset_left = 84
	foot.offset_top = -46
	main_box.add_child(foot)


func _menu_btn(parent: Control, text: String) -> Button:
	var b := Button.new()
	b.text = text
	UIStyle.menu_button(b, 24)
	b.custom_minimum_size = Vector2(380, 50)
	b.mouse_entered.connect(func() -> void:
		var tw := b.create_tween()
		tw.tween_property(b, "position:x", 14.0, 0.12))
	b.mouse_exited.connect(func() -> void:
		var tw := b.create_tween()
		tw.tween_property(b, "position:x", 0.0, 0.12))
	parent.add_child(b)
	return b


func _build_confirm(root: Control) -> void:
	confirm_box = PanelContainer.new()
	confirm_box.add_theme_stylebox_override("panel", UIStyle.dark_panel(0.92))
	confirm_box.anchor_left = 0.5
	confirm_box.anchor_right = 0.5
	confirm_box.anchor_top = 0.5
	confirm_box.anchor_bottom = 0.5
	confirm_box.offset_left = -260
	confirm_box.offset_right = 260
	confirm_box.offset_top = -110
	root.add_child(confirm_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	confirm_box.add_child(v)
	var l := Label.new()
	l.text = "Начать новую игру?\nСохранённый прогресс (уровень, предметы, задания, артефакты) будет перезаписан."
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(470, 0)
	UIStyle.text(l, 20)
	v.add_child(l)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 20)
	v.add_child(h)
	var yes := Button.new()
	yes.text = "Да, заново"
	UIStyle.menu_button(yes, 22)
	yes.pressed.connect(func() -> void:
		_go_select(false))
	h.add_child(yes)
	var no := Button.new()
	no.text = "Отмена"
	UIStyle.menu_button(no, 22)
	no.pressed.connect(func() -> void: _show("main"))
	h.add_child(no)


func _build_select(root: Control) -> void:
	select_box = Control.new()
	select_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	select_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(select_box)
	var head := Label.new()
	head.text = "Выбор героя"
	UIStyle.text(head, 46, UIStyle.GOLD, true)
	head.add_theme_constant_override("outline_size", 8)
	head.position = Vector2(60, 34)
	select_box.add_child(head)
	# слева: классы и пол
	var left := PanelContainer.new()
	left.add_theme_stylebox_override("panel", UIStyle.dark_panel(0.72))
	left.position = Vector2(40, 118)
	left.custom_minimum_size = Vector2(320, 0)
	select_box.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	left.add_child(lv)
	var cl := Label.new()
	cl.text = "Класс"
	UIStyle.text(cl, 22, UIStyle.GOLD, true)
	lv.add_child(cl)
	for c: String in HeroData.CLASS_ORDER:
		var b := Button.new()
		b.toggle_mode = true
		b.text = "%s\n%s" % [RDB.CLASSES[c]["title"], HeroData.CLASSES[c]["role"]]
		UIStyle.menu_button(b, 19)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(280, 66)
		b.pressed.connect(func() -> void:
			cls = c
			_refresh())
		lv.add_child(b)
		_class_btns[c] = b
	var gl := Label.new()
	gl.text = "Герой"
	UIStyle.text(gl, 22, UIStyle.GOLD, true)
	lv.add_child(gl)
	var gh := HBoxContainer.new()
	gh.add_theme_constant_override("separation", 10)
	lv.add_child(gh)
	_btn_m = Button.new()
	_btn_m.toggle_mode = true
	UIStyle.menu_button(_btn_m, 19)
	_btn_m.custom_minimum_size = Vector2(135, 46)
	_btn_m.pressed.connect(func() -> void:
		female = false
		_refresh())
	gh.add_child(_btn_m)
	_btn_f = Button.new()
	_btn_f.toggle_mode = true
	UIStyle.menu_button(_btn_f, 19)
	_btn_f.custom_minimum_size = Vector2(135, 46)
	_btn_f.pressed.connect(func() -> void:
		female = true
		_refresh())
	gh.add_child(_btn_f)
	var tip := Label.new()
	tip.text = "Зажмите ЛКМ и тяните,\nчтобы повернуть героя."
	UIStyle.text(tip, 15, Color(0.85, 0.8, 0.7))
	lv.add_child(tip)
	# справа: описание героя на свитке
	var right := PanelContainer.new()
	right.add_theme_stylebox_override("panel", UIStyle.scroll_box(62, 30))
	right.anchor_left = 1.0
	right.anchor_right = 1.0
	right.offset_left = -560
	right.offset_right = -24
	right.offset_top = 96
	select_box.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	right.add_child(rv)
	_lbl_name = Label.new()
	_lbl_name.add_theme_font_override("font", UIStyle.font(true))
	_lbl_name.add_theme_font_size_override("font_size", 34)
	rv.add_child(_lbl_name)
	_lbl_role = _ink(rv, 18, true)
	_lbl_desc = _ink(rv, 16, false)
	_lbl_extra = _ink(rv, 15, false)
	_stats = VBoxContainer.new()
	_stats.add_theme_constant_override("separation", 3)
	rv.add_child(_stats)
	# внизу: назад / в путь
	var bottom := HBoxContainer.new()
	bottom.anchor_left = 1.0
	bottom.anchor_right = 1.0
	bottom.anchor_top = 1.0
	bottom.anchor_bottom = 1.0
	bottom.offset_left = -520
	bottom.offset_right = -36
	bottom.offset_top = -100
	bottom.offset_bottom = -36
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_theme_constant_override("separation", 14)
	select_box.add_child(bottom)
	var back := Button.new()
	back.text = "Назад"
	UIStyle.menu_button(back, 22)
	back.custom_minimum_size = Vector2(150, 60)
	back.pressed.connect(_back_to_main)
	bottom.add_child(back)
	var go := Button.new()
	go.name = "StartButton"
	go.text = "Подтвердить выбор"
	UIStyle.menu_button(go, 30)
	go.custom_minimum_size = Vector2(260, 60)
	go.pressed.connect(_start_game)
	bottom.add_child(go)


func _ink(parent: Control, size: int, bold: bool) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", UIStyle.font(bold))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", UIStyle.INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(400, 0)
	parent.add_child(l)
	return l


func _refresh() -> void:
	var id := HeroData.hero_for(cls, female)
	var cd: Dictionary = HeroData.CLASSES[cls]
	var info: Dictionary = HeroData.HEROES[id]
	for c: String in _class_btns:
		(_class_btns[c] as Button).button_pressed = c == cls
	_btn_m.button_pressed = not female
	_btn_f.button_pressed = female
	_btn_m.text = String(HeroData.HEROES[HeroData.hero_for(cls, false)]["name"])
	_btn_f.text = String(HeroData.HEROES[HeroData.hero_for(cls, true)]["name"])
	_lbl_name.text = "%s — %s" % [info["name"], cd["title"]]
	_lbl_name.add_theme_color_override("font_color", (ACCENT[cls] as Color).darkened(0.45))
	_lbl_role.text = "%s · рост %d см" % [cd["role"], int(round(float(info["height"]) * 100.0))]
	_lbl_desc.text = String(cd["desc"])
	_lbl_extra.text = "Характер: %s\nОружие: %s\nУмение: %s" % [cd["personality"], cd["weapon"], cd["skill"]]
	for ch in _stats.get_children():
		ch.queue_free()
	var stats: Dictionary = cd["stats"]
	for k: String in stats:
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = k
		l.custom_minimum_size = Vector2(120, 0)
		l.add_theme_font_override("font", UIStyle.font(true))
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", UIStyle.INK)
		row.add_child(l)
		var bar := ProgressBar.new()
		bar.max_value = 10
		bar.value = stats[k]
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(260, 12)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fill := StyleBoxFlat.new()
		fill.bg_color = (ACCENT[cls] as Color).darkened(0.25)
		fill.set_corner_radius_all(3)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.35, 0.22, 0.1, 0.25)
		bg.set_corner_radius_all(3)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", bg)
		row.add_child(bar)
		_stats.add_child(row)
	_show_hero()


func _show(m: String) -> void:
	mode = m
	main_box.visible = m == "main" or m == "confirm" or m == "settings"
	select_box.visible = m == "select"
	settings_box.visible = m == "settings"
	confirm_box.visible = m == "confirm"


# ---------------------------------------------------------------- действия

func _open_settings(tab: String) -> void:
	_show("settings")
	settings_box.call("open_tab", tab)


func _new_game() -> void:
	var gs := _gs()
	if gs != null and bool(gs.call("has_progress")):
		_show("confirm")
	else:
		_go_select(false)


## change_only — сменить облик героя в текущем сохранении (класс менять нельзя: он задаёт прокачку).
func _go_select(change_only: bool = false) -> void:
	_change_only = change_only
	var rpg := get_node_or_null("/root/RPG")
	if change_only and rpg != null and String(rpg.get("cls")) != "":
		cls = String(rpg.get("cls"))
	for c: String in _class_btns:
		(_class_btns[c] as Button).disabled = change_only and c != cls
	var go := select_box.find_child("StartButton", true, false) as Button
	if go != null:
		go.text = "Сохранить облик" if change_only else "Подтвердить выбор"
	_podium.visible = true
	_refresh()
	_show("select")
	main_box.visible = false
	select_box.modulate.a = 0.0
	_fly_to(_podium_cam_xform(), 3.2)
	var tw := create_tween()
	tw.tween_interval(2.4)
	tw.tween_property(select_box, "modulate:a", 1.0, 0.8)


func _back_to_main() -> void:
	_show("main")
	_fly_to(_orbit_xform(_ang), 2.6)
	_podium.visible = true


func _continue() -> void:
	var gs := _gs()
	var id := String(gs.get("hero")) if gs != null else "kai"
	if not HeroData.HEROES.has(id):
		id = "kai"
	cls = HeroData.HEROES[id]["cls"]
	female = HeroData.HEROES[id]["female"]
	_begin(false)


func _start_game() -> void:
	if _change_only:
		var gs := _gs()
		var id := HeroData.hero_for(cls, female)
		HeroData.select(id)
		if gs != null:
			gs.set("hero", id)
			gs.call("save_game")
			gs.call("notify", "Облик героя изменён. Нажмите «Продолжить», чтобы вернуться в мир.", 4.0)
		for c: String in _class_btns:
			(_class_btns[c] as Button).disabled = false
		_change_only = false
		_back_to_main()
		return
	_begin(true)


## fresh — новая игра: класс → вступление в библиотеке → рассвет и пробуждение дома. Иначе — продолжение с сохранения.
func _begin(fresh: bool) -> void:
	var id := HeroData.hero_for(cls, female)
	HeroData.select(id)
	var gs := _gs()
	var rpg := get_node_or_null("/root/RPG")
	if fresh and gs != null:
		gs.call("reset_progress")
		if rpg != null:
			rpg.call("new_game", cls)
			rpg.call("start_quest", "c0_home", true)
	if gs != null:
		gs.set("hero", id)
		gs.set("menu_done", true)
		if fresh:
			gs.call("save_game")
	mode = "starting"
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.8)
	tw.tween_callback(func() -> void:
		if fresh:
			get_tree().change_scene_to_file(INTRO_SCENE)
		elif gs == null or not bool(gs.call("continue_game")):
			_spawn_hero(false)
			var tw2 := create_tween()
			tw2.tween_property(fade, "color:a", 0.0, 1.0)
			tw2.tween_callback(queue_free))


func _spawn_hero(fresh: bool) -> void:
	var at := Transform3D.IDENTITY
	var parent: Node = world
	if player != null and is_instance_valid(player):
		at = (player as Node3D).global_transform
		parent = player.get_parent()
		var nm := player.name
		parent.remove_child(player)
		player.queue_free()
		player = null
		var hero := (load(HERO_SCENE) as PackedScene).instantiate() as Node3D
		hero.name = nm
		hero.transform = at
		parent.add_child(hero)
	else:
		var hero := (load(HERO_SCENE) as PackedScene).instantiate() as Node3D
		parent.add_child(hero)
	if _podium != null:
		_podium.queue_free()
	if cam != null:
		cam.queue_free()
	main_box.visible = false
	select_box.visible = false
	var gs := _gs()
	if gs != null:
		var msg := "Добро пожаловать на Первый остров! Деревня ждёт героя. Говорят, на севере, за старыми вратами, спит Король-Скелет…" if fresh else "С возвращением, герой. Ваш путь продолжается."
		gs.call("notify", msg, 7.0)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

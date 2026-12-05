extends Node3D
## Вступление SKYBOUND LEGENDS: древняя библиотека, голос рассказчика с субтитрами (10 реплик),
## раскрытая летопись, свет трёх сил (Природа, Огонь, Лёд), тень Азрака, в конце вспыхивает символ рода AURELION.
## Пробел / Enter / Esc — пропустить. Показывается один раз при новой игре (флаг intro_seen), при загрузке не повторяется.
## Затем — рассвет над Изумрудной Гаванью и пробуждение героя дома (World._wake_sequence).

const UIStyle := preload("res://game/scripts/ui_style.gd")
const FX := preload("res://game/rpg/fx.gd")
const NEXT_SCENE := "res://game/First_Island_World.scn"
const LINES := ["n_intro_01", "n_intro_02", "n_intro_03", "n_intro_04", "n_intro_05", "n_intro_06", "n_intro_07", "n_intro_08", "n_intro_09", "n_intro_10"]
## Цвет света сцены для каждой реплики: мир, три силы, тьма, раскол, род, битва, печать, забвение, пробуждение.
const TINTS := [Color(1.0, 0.8, 0.55), Color(0.7, 1.0, 0.75), Color(0.6, 0.35, 0.9), Color(0.5, 0.2, 0.7), Color(0.9, 0.45, 0.3),
	Color(1.0, 0.85, 0.45), Color(1.0, 0.6, 0.35), Color(0.55, 0.8, 1.0), Color(0.8, 0.75, 0.7), Color(1.0, 0.85, 0.5)]

var _cam: Camera3D
var _key: OmniLight3D
var _book: Node3D
var _emblem: Node3D
var _orbs: Array = []
var _shadow: MeshInstance3D
var _t := 0.0
var _total := 60.0
var _times: Array = []
var _idx := -1
var _done := false
var _fade: ColorRect
var _skip: Label
var _title: Label
var _au: Node


func _ready() -> void:
	_au = get_node_or_null("/root/Audio")
	_build_room()
	_build_ui()
	if _au != null:
		_au.call("music", "intro", 1.0)
	var acc := 1.5
	for id: String in LINES:
		_times.append(acc)
		acc += (float(_au.call("line_length", id)) if _au != null else 5.0) + 0.7
	_total = acc + 6.0
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if DisplayServer.get_name() != "headless" else Input.MOUSE_MODE_VISIBLE


func _mat(c: Color, rough: float = 0.85, emit: Color = Color(0, 0, 0), e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if e > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = e
	return m


func _box(size: Vector3, pos: Vector3, m: Material, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi


func _build_room() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.015, 0.02)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.2, 0.18)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 1.1
	env.glow_bloom = 0.15
	env.fog_enabled = true
	env.fog_light_color = Color(0.3, 0.22, 0.15)
	env.fog_density = 0.02
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var wood := _mat(Color(0.28, 0.17, 0.09))
	var dark := _mat(Color(0.16, 0.1, 0.06))
	var stone := _mat(Color(0.32, 0.3, 0.28))
	_box(Vector3(30, 0.2, 30), Vector3(0, -0.1, 0), stone)
	_box(Vector3(30, 12, 0.4), Vector3(0, 6, -9), stone)
	# книжные шкафы с разноцветными корешками
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for side in [-1, 1]:
		for i in 4:
			var shelf := Node3D.new()
			shelf.position = Vector3(side * 6.5, 0, -7.5 + i * 3.6)
			shelf.rotation.y = -side * PI * 0.5
			add_child(shelf)
			_box(Vector3(3.2, 6.0, 0.8), Vector3(0, 3, -0.25), dark, shelf)
			for row in 5:
				_box(Vector3(3.0, 0.08, 0.7), Vector3(0, 0.6 + row * 1.15, 0.05), wood, shelf)
				var x := -1.4
				while x < 1.35:
					var w := rng.randf_range(0.08, 0.18)
					var h := rng.randf_range(0.6, 0.95)
					var c := Color.from_hsv(rng.randf(), rng.randf_range(0.3, 0.6), rng.randf_range(0.25, 0.5))
					_box(Vector3(w, h, 0.5), Vector3(x + w * 0.5, 0.64 + row * 1.15 + h * 0.5, 0.15), _mat(c), shelf)
					x += w + 0.015
	# пюпитр и летопись
	_box(Vector3(1.6, 1.1, 1.0), Vector3(0, 0.55, 0), wood)
	_book = Node3D.new()
	_book.position = Vector3(0, 1.18, 0)
	_book.rotation.x = -0.25
	add_child(_book)
	var page := _mat(Color(0.92, 0.85, 0.68), 0.9, Color(1.0, 0.85, 0.55), 0.15)
	for s in [-1, 1]:
		var p := _box(Vector3(0.62, 0.04, 0.82), Vector3(s * 0.32, 0, 0), page, _book)
		p.rotation.z = s * 0.08
	_box(Vector3(1.32, 0.03, 0.88), Vector3(0, -0.03, 0), _mat(Color(0.35, 0.08, 0.06)), _book)
	# свечи
	for p: Vector3 in [Vector3(-0.7, 1.12, 0.3), Vector3(0.7, 1.12, 0.3), Vector3(-4, 0, -3), Vector3(4, 0, 2)]:
		var h := 0.25 if p.y > 0.5 else 1.4
		_box(Vector3(0.08, h, 0.08), p + Vector3(0, h * 0.5, 0), _mat(Color(0.95, 0.92, 0.85)))
		var fl := OmniLight3D.new()
		fl.light_color = Color(1.0, 0.7, 0.35)
		fl.light_energy = 0.9
		fl.omni_range = 5.0
		fl.position = p + Vector3(0, h + 0.12, 0)
		add_child(fl)
		var flame := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.04
		sm.height = 0.12
		flame.mesh = sm
		flame.material_override = FX.mat(Color(1.0, 0.8, 0.4))
		flame.position = fl.position
		add_child(flame)
	_key = OmniLight3D.new()
	_key.light_color = Color(1.0, 0.8, 0.55)
	_key.light_energy = 2.0
	_key.omni_range = 9.0
	_key.position = Vector3(0, 2.6, 0.4)
	add_child(_key)
	var dust := FX.aura(self, Color(1.0, 0.85, 0.6), 3.0, 60, 2.5, 0.02)
	dust.position = Vector3(0, 1.0, 0)
	# три силы — светящиеся сферы над книгой
	for c: Color in [Color(0.45, 1.0, 0.5), Color(1.0, 0.45, 0.15), Color(0.5, 0.8, 1.0)]:
		var o := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.12
		sm.height = 0.24
		o.mesh = sm
		o.material_override = FX.mat(c)
		o.visible = false
		add_child(o)
		var l := OmniLight3D.new()
		l.light_color = c
		l.light_energy = 1.2
		l.omni_range = 3.0
		o.add_child(l)
		_orbs.append(o)
	# тень Азрака
	_shadow = MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.6
	cap.height = 3.4
	_shadow.mesh = cap
	_shadow.material_override = FX.mat(Color(0.12, 0.02, 0.2), true, 0.0)
	_shadow.position = Vector3(0, 2.2, -5.5)
	add_child(_shadow)
	# символ рода AURELION: золотое кольцо, солнце, пламя и снежинка
	_emblem = Node3D.new()
	_emblem.position = Vector3(0, 2.3, -1.2)
	_emblem.scale = Vector3.ONE * 0.01
	add_child(_emblem)
	var gold := _mat(Color(1.0, 0.8, 0.35), 0.3, Color(1.0, 0.75, 0.3), 2.5)
	gold.metallic = 0.9
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.0
	ring.mesh = tm
	ring.material_override = gold
	ring.rotation.x = PI * 0.5
	_emblem.add_child(ring)
	for i in 3:
		var a := TAU * i / 3.0 - PI * 0.5
		var gem := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.32, 0.42, 0.08)
		gem.mesh = pm
		gem.material_override = _mat([Color(0.4, 1, 0.5), Color(1, 0.45, 0.15), Color(0.55, 0.85, 1)][i], 0.2, [Color(0.4, 1, 0.5), Color(1, 0.45, 0.15), Color(0.55, 0.85, 1)][i], 3.0)
		gem.position = Vector3(cos(a), sin(a), 0) * 0.55
		gem.rotation.z = a + PI * 0.5
		_emblem.add_child(gem)
	var core := MeshInstance3D.new()
	var cs := SphereMesh.new()
	cs.radius = 0.18
	cs.height = 0.36
	core.mesh = cs
	core.material_override = gold
	_emblem.add_child(core)
	var el := OmniLight3D.new()
	el.light_color = Color(1.0, 0.8, 0.4)
	el.light_energy = 0.0
	el.omni_range = 14.0
	el.name = "EmblemLight"
	_emblem.add_child(el)
	_cam = Camera3D.new()
	_cam.fov = 55.0
	_cam.position = Vector3(0, 2.2, 5.5)
	add_child(_cam)
	_cam.make_current()
	_cam.look_at(Vector3(0, 1.3, 0), Vector3.UP)


func _build_ui() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 30
	add_child(cl)
	_title = Label.new()
	_title.text = "SKYBOUND LEGENDS\nTHE SHATTERED KINGDOM"
	UIStyle.text(_title, 56, Color(1.0, 0.85, 0.45), true)
	_title.add_theme_constant_override("outline_size", 10)
	_title.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.0))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_title.offset_left = -600
	_title.offset_right = 600
	_title.offset_top = 110
	_title.modulate.a = 0.0
	cl.add_child(_title)
	_skip = Label.new()
	_skip.text = "Пробел / Enter — пропустить вступление"
	UIStyle.text(_skip, 16, Color(1, 0.95, 0.85, 0.7))
	_skip.anchor_left = 1.0
	_skip.anchor_right = 1.0
	_skip.anchor_top = 1.0
	_skip.anchor_bottom = 1.0
	_skip.offset_left = -400
	_skip.offset_top = -40
	cl.add_child(_skip)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(_fade)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, 2.0)


func _unhandled_input(e: InputEvent) -> void:
	if _done:
		return
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE, KEY_KP_ENTER]:
		_finish(true)
	elif e is InputEventMouseButton and e.pressed:
		_finish(true)


func _process(dt: float) -> void:
	if _done:
		return
	_t += dt
	# реплики рассказчика
	while _idx + 1 < _times.size() and _t >= float(_times[_idx + 1]):
		_idx += 1
		if _au != null:
			_au.call("say", LINES[_idx], "")
	var tint: Color = TINTS[clampi(_idx, 0, TINTS.size() - 1)]
	_key.light_color = _key.light_color.lerp(tint, minf(1.0, dt * 1.5))
	_key.light_energy = 2.0 + sin(_t * 3.1) * 0.15
	# камера медленно наезжает на книгу и поднимается к символу
	var k := clampf(_t / _total, 0.0, 1.0)
	_cam.position = Vector3(sin(_t * 0.08) * 1.2, 2.2 + k * 0.4, 5.5 - k * 2.6)
	_cam.look_at(Vector3(0, 1.3 + k * 1.0, 0), Vector3.UP)
	# три силы (реплики 2, 7, 8)
	var show_orbs := _idx in [1, 5, 6, 7]
	for i in _orbs.size():
		var o: MeshInstance3D = _orbs[i]
		o.visible = show_orbs
		var a := _t * 0.9 + TAU * i / 3.0
		var r := 0.9 if _idx != 7 else 0.5
		o.position = Vector3(cos(a) * r, 1.9 + sin(_t * 2.0 + i) * 0.1, sin(a) * r)
	# тень Азрака (реплики 3–4, 7–8)
	var sh_a := 0.75 if _idx in [2, 3, 6] else (0.35 if _idx == 7 else 0.0)
	var m := _shadow.material_override as StandardMaterial3D
	m.albedo_color.a = lerpf(m.albedo_color.a, sh_a, minf(1.0, dt * 1.2))
	# символ AURELION на последней реплике
	if _idx >= 9:
		var e := clampf((_t - float(_times[9])) / 4.0, 0.0, 1.0)
		_emblem.scale = Vector3.ONE * lerpf(0.01, 1.0, e * e * (3.0 - 2.0 * e))
		_emblem.rotation.y = sin(_t * 0.6) * 0.3
		(_emblem.get_node("EmblemLight") as OmniLight3D).light_energy = e * 4.0
		_title.modulate.a = clampf((_t - float(_times[9]) - 3.0) / 2.0, 0.0, 1.0)
	if _t >= _total:
		_finish(false)


func _finish(skipped: bool) -> void:
	if _done:
		return
	_done = true
	if _au != null and skipped:
		_au.call("stop_voice")
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.call("set_flag", "intro_seen", true)
		gs.set("menu_done", true)
		gs.set("spawn_point", "@wake")
	var tw := create_tween()
	tw.tween_property(_fade, "color", Color(1, 0.95, 0.85, 1) if not skipped else Color(0, 0, 0, 1), 1.2)
	tw.tween_property(_fade, "color", Color(0, 0, 0, 1), 0.6)
	tw.tween_callback(func() -> void: get_tree().change_scene_to_file(NEXT_SCENE))

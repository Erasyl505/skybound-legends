extends Node
## GameState (автозагрузка): прогресс игрока, который не теряется между островами и сохраняется на диск.
##  • артефакты в книге заданий (собраны навсегда);
##  • побеждённые боссы (каждый даёт свой артефакт только один раз за сохранение);
##  • вставленные в Великие врата артефакты и открыты ли врата;
##  • прочие отметки (Король-Скелет, финальный босс).
## Файл: %APPDATA%/FloatingIslandsRPG/save.json — общий для всех островов (проектов) игры.
## F5 — сохранить вручную. Игра также сохраняется сама после каждого важного события.

signal changed

const SAVE_DIR := "FloatingIslandsRPG"
const SAVE_VERSION := 2
const AUTOSAVE_SECONDS := 90.0

## Три легендарных артефакта: стабильные id, босс-источник, остров, стихия гнезда, цвет.
const ARTIFACTS := {
	"core_magma_tyrant": {
		"name": "Сердце Углей", "boss": "magma_golem", "boss_name": "Магмовый Голем",
		"island": "Изумрудная Гавань — Подземелье нежити", "element": "fire", "symbol": "Огонь", "color": Color(1.0, 0.45, 0.12),
	},
	"heart_colossus": {
		"name": "Артефакт Природы", "boss": "magma_lord", "boss_name": "Магма-Лорд",
		"island": "Пепельное Владычество — Святилище вулкана", "element": "stone", "symbol": "Природа", "color": Color(0.45, 0.95, 0.42),
	},
	"heart_frost_yeti": {
		"name": "Артефакт Льда", "boss": "frost_titan", "boss_name": "Ледяной Титан",
		"island": "Королевство Вечного Льда — Ледяное святилище", "element": "ice", "symbol": "Лёд", "color": Color(0.55, 0.82, 1.0),
	},
}
const ORDER := ["core_magma_tyrant", "heart_colossus", "heart_frost_yeti"]

var artifacts := {}
var bosses := {}
var sockets := {}
var gate_open := false
var flags := {}
## Куда поставить игрока в следующей сцене (имя Marker3D/узла); пусто — стартовая точка сцены.
var spawn_point := ""
var save_path := ""
## Выбранный герой (kai, mei, ryujin, hana, ren, yuna) — хранится в сохранении.
var hero := ""
## Главное меню уже пройдено в этой сессии (при возврате из гробницы меню не показывается).
var menu_done := false
## Настройки игрока (user://settings.cfg).
var settings := {"volume": 0.8, "sensitivity": 1.0, "fullscreen": false, "quality": 2, "vsync": true,
	"music_vol": 0.7, "sfx_vol": 0.9, "voice_vol": 1.0, "subtitles": true, "fov": 65.0, "shadows": true,
	"view_dist": 1.0, "invert_y": false, "keybinds": {}, "minimap": true}
var _autosave_t := 0.0
var last_save_ok := true

const UIStyle := preload("res://game/scripts/ui_style.gd")
const SETTINGS_PATH := "user://settings.cfg"
const MENU_SCENE := "res://game/First_Island_World.scn"

var _ui: CanvasLayer
var _prompt: Label
var _prompt_frame := -1
var _panel: VBoxContainer
var _panel_box: PanelContainer
var _note: Label
var _note_t := 0.0
var _pause: Control
var _pause_settings: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	save_path = OS.get_data_dir().path_join(SAVE_DIR).path_join("save.json")
	# Tab в игре — книга артефактов; у героев на Tab был выход к экрану выбора — отключаем его.
	if not InputMap.has_action("hero_select"):
		InputMap.add_action("hero_select")
	load_game()
	load_settings()
	_build_ui()
	get_tree().node_added.connect(_on_node_added)


# ---------------------------------------------------------------- настройки

func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		for k: String in settings.keys():
			settings[k] = cf.get_value("game", k, settings[k])
	apply_settings()


func save_settings() -> void:
	var cf := ConfigFile.new()
	for k: String in settings.keys():
		cf.set_value("game", k, settings[k])
	cf.save(SETTINGS_PATH)


func set_setting(k: String, v: Variant) -> void:
	settings[k] = v
	apply_settings()
	save_settings()


func apply_settings() -> void:
	var vol := clampf(float(settings["volume"]), 0.0, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(vol, 0.0001)))
	AudioServer.set_bus_mute(0, vol <= 0.001)
	if DisplayServer.get_name() != "headless":
		var fs := bool(settings["fullscreen"])
		var cur := DisplayServer.window_get_mode()
		var is_fs := cur == DisplayServer.WINDOW_MODE_FULLSCREEN or cur == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		if fs != is_fs:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fs else DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(settings["vsync"]) else DisplayServer.VSYNC_DISABLED)
	var au := get_node_or_null("/root/Audio")
	if au != null:
		au.call("apply_volumes")
	apply_keybinds()
	var q := clampi(int(settings["quality"]), 0, 2)
	var vp := get_viewport()
	vp.scaling_3d_scale = [0.7, 0.85, 1.0][q]
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X][q]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q >= 1 else Viewport.SCREEN_SPACE_AA_DISABLED
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096][q], true)
	if get_tree().current_scene != null:
		_apply_env_quality(get_tree().current_scene)
		for l in get_tree().current_scene.find_children("*", "DirectionalLight3D", true, false):
			(l as DirectionalLight3D).shadow_enabled = bool(settings.get("shadows", true))
	for p in get_tree().get_nodes_in_group("player"):
		_apply_player_settings(p)


func _apply_env_quality(root: Node) -> void:
	if root == null or not is_instance_valid(root):
		return
	var q := int(settings["quality"])
	var list: Array = root.find_children("*", "WorldEnvironment", true, false)
	if root is WorldEnvironment:
		list.append(root)
	for we in list:
		var env := (we as WorldEnvironment).environment
		if env == null:
			continue
		if not env.has_meta("q_ssao"):
			env.set_meta("q_ssao", env.ssao_enabled)
			env.set_meta("q_ssil", env.ssil_enabled)
			env.set_meta("q_vol", env.volumetric_fog_enabled)
			env.set_meta("q_sdfgi", env.sdfgi_enabled)
		env.ssao_enabled = bool(env.get_meta("q_ssao")) and q >= 1
		env.ssil_enabled = bool(env.get_meta("q_ssil")) and q >= 2
		env.volumetric_fog_enabled = bool(env.get_meta("q_vol")) and q >= 1
		env.sdfgi_enabled = bool(env.get_meta("q_sdfgi")) and q >= 2


func _apply_player_settings(p: Node) -> void:
	p.set_meta("base_fov", clampf(float(settings.get("fov", 65.0)), 50.0, 95.0))
	p.set_meta("invert_y", bool(settings.get("invert_y", false)))
	if "mouse_sensitivity" in p:
		p.set("mouse_sensitivity", 0.0025 * float(settings["sensitivity"]))
	var cam := p.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if cam != null:
		cam.far = 6000.0 * clampf(float(settings.get("view_dist", 1.0)), 0.4, 1.0)


## Переназначенные клавиши: действие -> physical_keycode (отрицательное число — кнопка мыши).
func apply_keybinds() -> void:
	var kb: Dictionary = settings.get("keybinds", {})
	for a: String in kb:
		if not InputMap.has_action(a):
			continue
		var code := int(kb[a])
		InputMap.action_erase_events(a)
		if code < 0:
			var m := InputEventMouseButton.new()
			m.button_index = (-code) as MouseButton
			InputMap.action_add_event(a, m)
		else:
			var k := InputEventKey.new()
			k.physical_keycode = code as Key
			InputMap.action_add_event(a, k)


func _on_node_added(n: Node) -> void:
	if n is WorldEnvironment:
		_apply_env_quality.call_deferred(n)
	elif n is CharacterBody3D:
		_after_player_ready.call_deferred(n)


func _after_player_ready(n: Node) -> void:
	if is_instance_valid(n) and n.is_in_group("player"):
		_apply_player_settings(n)


# ---------------------------------------------------------------- правила прогресса

func artifact_name(id: String) -> String:
	return String(ARTIFACTS[id]["name"]) if ARTIFACTS.has(id) else id


func is_artifact(id: String) -> bool:
	return ARTIFACTS.has(id)


func has_artifact(id: String) -> bool:
	return bool(artifacts.get(id, false))


func is_inserted(id: String) -> bool:
	return bool(sockets.get(id, false))


func boss_defeated(boss_id: String) -> bool:
	return bool(bosses.get(boss_id, false))


## Босс повержен. true — нужно выдать награду (артефакт ещё не собран).
func defeat_boss(boss_id: String) -> bool:
	var first := not boss_defeated(boss_id)
	bosses[boss_id] = true
	if first:
		save_game()
		changed.emit()
	for id: String in ARTIFACTS:
		if ARTIFACTS[id]["boss"] == boss_id:
			return not has_artifact(id)
	return false


## Подобрать артефакт. Работает только после победы над «своим» боссом — других источников нет.
func collect_artifact(id: String) -> bool:
	if not is_artifact(id) or has_artifact(id):
		return false
	if not boss_defeated(String(ARTIFACTS[id]["boss"])):
		return false
	artifacts[id] = true
	save_game()
	changed.emit()
	return true


## Можно ли вставить предмет item_id в гнездо socket_id.
## Ответ: "ok", "wrong" (не тот предмет), "missing" (нет артефакта), "done" (уже вставлен).
func check_insert(socket_id: String, item_id: String) -> String:
	if is_inserted(socket_id):
		return "done"
	if item_id != socket_id or not is_artifact(item_id):
		return "wrong"
	if not has_artifact(item_id):
		return "missing"
	return "ok"


func insert_artifact(socket_id: String, item_id: String) -> String:
	var r := check_insert(socket_id, item_id)
	if r != "ok":
		return r
	sockets[socket_id] = true
	save_game()
	changed.emit()
	return "ok"


func all_inserted() -> bool:
	for id: String in ORDER:
		if not is_inserted(id):
			return false
	return true


func set_gate_open() -> void:
	if not all_inserted():
		return
	gate_open = true
	flags["final_dungeon_available"] = true
	save_game()
	changed.emit()


func set_flag(key: String, value: Variant = true) -> void:
	flags[key] = value
	save_game()
	changed.emit()


func get_flag(key: String, def: Variant = false) -> Variant:
	return flags.get(key, def)


# ---------------------------------------------------------------- переходы между сценами

func travel(scene_path: String, spawn: String = "") -> void:
	spawn_point = spawn
	save_game()
	get_tree().call_deferred("change_scene_to_file", scene_path)


# ---------------------------------------------------------------- сохранение

func to_dict() -> Dictionary:
	var rpg := get_node_or_null("/root/RPG")
	_save_scene()
	_save_pos()
	var d := {"version": SAVE_VERSION, "artifacts": artifacts, "bosses": bosses, "sockets": sockets,
		"gate_open": gate_open, "flags": flags, "hero": hero, "rpg": rpg.call("to_dict") if rpg != null else {},
		"time": Time.get_datetime_string_from_system(false, true)}
	return d


func _save_scene() -> void:
	var cs := get_tree().current_scene
	if cs == null or cs.scene_file_path == "" or cs.scene_file_path.ends_with("Intro.tscn"):
		return
	flags["last_scene"] = cs.scene_file_path


func _save_pos() -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null or ("frozen" in p and bool(p.get("frozen"))) or ("state" in p and String(p.get("state")) == "dead"):
		return
	if "is_on_floor" in p and not (p as CharacterBody3D).is_on_floor():
		return
	var v := p.global_position
	flags["last_pos"] = [v.x, v.y, v.z]


## Есть ли что продолжать (выбран герой или есть прогресс).
func has_progress() -> bool:
	var rpg := get_node_or_null("/root/RPG")
	return rpg != null and String(rpg.get("cls")) != "" and hero != ""


func from_dict(d: Dictionary) -> void:
	hero = String(d.get("hero", ""))
	artifacts = (d.get("artifacts", {}) as Dictionary).duplicate()
	bosses = (d.get("bosses", {}) as Dictionary).duplicate()
	sockets = (d.get("sockets", {}) as Dictionary).duplicate()
	gate_open = bool(d.get("gate_open", false))
	flags = (d.get("flags", {}) as Dictionary).duplicate()
	# защита от испорченного файла: вставленным может быть только собранный артефакт
	for id: String in sockets.keys():
		if not is_artifact(id) or not has_artifact(id):
			sockets.erase(id)
	if gate_open and not all_inserted():
		gate_open = false
	var rpg := get_node_or_null("/root/RPG")
	if rpg != null:
		var rd: Dictionary = d.get("rpg", {})
		if int(d.get("version", 1)) < 2 and rd.is_empty() and hero != "":
			# сохранение первой версии: создаём героя этого класса, переносим артефакты
			var HD: Script = load("res://Characters/Heroes/scripts/hero_data.gd")
			var heroes: Dictionary = HD.get("HEROES")
			var c := String(heroes[hero]["cls"]) if heroes.has(hero) else "swordsman"
			rpg.call("new_game", c)
			for id: String in ARTIFACTS:
				if has_artifact(id):
					bosses[String(ARTIFACTS[id]["boss"])] = true
			flags["intro_done"] = true
			flags["village_done"] = true
			rpg.call("start_quest", "c1_guild", true)
		else:
			rpg.call("from_dict", rd)


func save_game(slot: String = "save") -> bool:
	var rpg := get_node_or_null("/root/RPG")
	if rpg == null or String(rpg.get("cls")) == "":
		return false
	var path := save_path.get_base_dir().path_join(slot + ".json")
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var txt := JSON.stringify(to_dict(), "\t")
	var wrapped := JSON.stringify({"checksum": txt.sha256_text(), "data": txt})
	# пишем во временный файл, прошлую версию храним как .bak — сбой записи не уничтожит прогресс
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("GameState: не удалось сохранить " + path)
		last_save_ok = false
		return false
	f.store_string(wrapped)
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".bak")
	DirAccess.rename_absolute(tmp, path)
	_autosave_t = 0.0
	last_save_ok = true
	return true


## Прочитать файл сохранения с проверкой целостности. Пустой словарь — файла нет или он повреждён.
func read_save(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (raw is Dictionary):
		return {}
	var r: Dictionary = raw
	if r.has("checksum") and r.has("data"):
		var txt := String(r["data"])
		if txt.sha256_text() != String(r["checksum"]):
			push_warning("GameState: контрольная сумма не совпала: " + path)
			return {}
		var d: Variant = JSON.parse_string(txt)
		return d if d is Dictionary else {}
	return r  # старый формат (версия 1)


func save_exists(slot: String = "save") -> bool:
	return not read_save(save_path.get_base_dir().path_join(slot + ".json")).is_empty()


func save_info(slot: String = "save") -> Dictionary:
	var d := read_save(save_path.get_base_dir().path_join(slot + ".json"))
	if d.is_empty():
		return {}
	var r: Dictionary = d.get("rpg", {})
	return {"time": String(d.get("time", "")), "level": int(r.get("level", 1)), "cls": String(r.get("cls", "")), "hero": String(d.get("hero", ""))}


func load_game(slot: String = "save") -> bool:
	var path := save_path.get_base_dir().path_join(slot + ".json")
	var d := read_save(path)
	if d.is_empty() and FileAccess.file_exists(path + ".bak"):
		d = read_save(path + ".bak")
		if not d.is_empty():
			call_deferred("notify", "Основное сохранение повреждено — загружена резервная копия.", 6.0)
	if d.is_empty():
		return false
	from_dict(d)
	changed.emit()
	return true


## Загрузить сохранение и перейти в сохранённую сцену (на сохранённое место).
func continue_game(slot: String = "save") -> bool:
	if not load_game(slot):
		return false
	menu_done = true
	var sc := String(flags.get("last_scene", MENU_SCENE))
	if not ResourceLoader.exists(sc):
		sc = MENU_SCENE
	spawn_point = "@pos"
	get_tree().paused = false
	get_tree().call_deferred("change_scene_to_file", sc)
	return true


## Начать заново (стирает прогресс).
func reset_progress() -> void:
	from_dict({"version": SAVE_VERSION})
	var rpg := get_node_or_null("/root/RPG")
	if rpg != null:
		rpg.set("cls", "")
	spawn_point = ""
	save_game()
	changed.emit()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		var k := (e as InputEventKey).physical_keycode
		if k == KEY_ESCAPE and get_tree().paused and _pause.visible:
			set_paused(false)
			get_viewport().set_input_as_handled()
			return
		if not _in_game():
			return
		if k == KEY_F5:
			if save_game():
				notify("Игра сохранена.")
		elif k == KEY_TAB:
			var hud := get_tree().get_first_node_in_group("rpg_hud")
			if hud != null:
				hud.call("toggle_window", "artifacts")
			else:
				_panel_box.visible = not _panel_box.visible
		elif k == KEY_ESCAPE or k == KEY_P:
			set_paused(true)
			get_viewport().set_input_as_handled()


## Идёт игра (есть управляемый герой и не открыто главное меню).
func _in_game() -> bool:
	var p := get_tree().get_first_node_in_group("player")
	if p == null:
		return false
	if "frozen" in p and bool(p.get("frozen")):
		return false
	return true


# ---------------------------------------------------------------- пауза

func set_paused(on: bool) -> void:
	get_tree().paused = on
	_pause.visible = on
	_pause_settings.visible = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


func _build_pause() -> void:
	_pause = Control.new()
	_pause.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.visible = false
	_ui.add_child(_pause)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(dim)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UIStyle.dark_panel(0.9))
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = -440
	box.offset_right = -40
	box.offset_top = -230
	_pause.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	box.add_child(v)
	var t := Label.new()
	t.text = "Пауза"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIStyle.text(t, 38, UIStyle.GOLD, true)
	v.add_child(t)
	for e: Array in [["Продолжить", func() -> void: set_paused(false)],
			["Настройки", func() -> void: _pause_settings.visible = not _pause_settings.visible],
			["Сохранить игру", func() -> void:
				if save_game() and save_game("manual"):
					notify("Игра сохранена (основной и ручной слоты).")],
			["Загрузить ручное сохранение", func() -> void:
				if not save_exists("manual"):
					notify("Ручного сохранения пока нет.")
					return
				set_paused(false)
				continue_game("manual")],
			["Главное меню", func() -> void:
				save_game()
				set_paused(false)
				menu_done = false
				spawn_point = ""
				get_tree().change_scene_to_file(MENU_SCENE)],
			["Выйти из игры", func() -> void:
				save_game()
				get_tree().quit()]]:
		var b := Button.new()
		b.text = e[0]
		UIStyle.menu_button(b, 24)
		b.pressed.connect(e[1])
		v.add_child(b)
	_pause_settings = load("res://game/scripts/settings_panel.gd").new()
	_pause_settings.visible = false
	_pause_settings.anchor_left = 0.5
	_pause_settings.anchor_right = 0.5
	_pause_settings.anchor_top = 0.5
	_pause_settings.anchor_bottom = 0.5
	_pause_settings.offset_left = 0
	_pause_settings.offset_top = -230
	_pause.add_child(_pause_settings)


# ---------------------------------------------------------------- интерфейс: свитки сообщений, книга артефактов

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 20
	add_child(_ui)
	# подсказка взаимодействия — свиток внизу экрана
	_prompt = Label.new()
	UIStyle.scroll_label(_prompt, 18)
	_prompt.add_theme_stylebox_override("normal", UIStyle.scroll_box(46.0, 14.0))
	_prompt.anchor_left = 0.5
	_prompt.anchor_right = 0.5
	_prompt.anchor_top = 1.0
	_prompt.anchor_bottom = 1.0
	_prompt.offset_left = -290
	_prompt.offset_right = 290
	_prompt.offset_top = -122
	_prompt.offset_bottom = -62
	_prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt.visible = false
	_ui.add_child(_prompt)
	# сообщения — свиток сверху, разворачивается при появлении
	_note = Label.new()
	UIStyle.scroll_label(_note, 23)
	_note.anchor_left = 0.5
	_note.anchor_right = 0.5
	_note.offset_left = -420
	_note.offset_right = 420
	_note.offset_top = 168
	_note.offset_bottom = 262
	_note.pivot_offset = Vector2(420, 47)
	_note.modulate.a = 0.0
	_ui.add_child(_note)
	# книга артефактов (Tab) — свиток справа
	_panel_box = PanelContainer.new()
	_panel_box.add_theme_stylebox_override("panel", UIStyle.scroll_box(56, 26))
	_panel_box.anchor_left = 1.0
	_panel_box.anchor_right = 1.0
	_panel_box.offset_left = -540
	_panel_box.offset_right = -14
	_panel_box.offset_top = 190
	_panel_box.visible = false
	_ui.add_child(_panel_box)
	_panel = VBoxContainer.new()
	_panel.add_theme_constant_override("separation", 4)
	_panel_box.add_child(_panel)
	changed.connect(_refresh_panel)
	_refresh_panel()
	_build_pause()


func _refresh_panel() -> void:
	if _panel == null:
		return
	for c in _panel.get_children():
		c.queue_free()
	var head := Label.new()
	head.text = "Легендарные артефакты"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_override("font", UIStyle.font(true))
	head.add_theme_font_size_override("font_size", 21)
	head.add_theme_color_override("font_color", UIStyle.INK)
	_panel.add_child(head)
	for id: String in ORDER:
		var a: Dictionary = ARTIFACTS[id]
		var l := Label.new()
		var st := "в гнезде врат" if is_inserted(id) else ("собран" if has_artifact(id) else "хранит " + String(a["boss_name"]))
		l.text = "%s %s — %s" % ["◆" if has_artifact(id) else "◇", a["name"], st]
		l.add_theme_font_override("font", UIStyle.font(has_artifact(id)))
		l.add_theme_font_size_override("font_size", 16)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(400, 0)
		var col: Color = (a["color"] as Color).darkened(0.55) if has_artifact(id) else UIStyle.INK_SOFT
		l.add_theme_color_override("font_color", col)
		_panel.add_child(l)
	var hint := Label.new()
	hint.text = "Tab — закрыть"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.add_theme_font_override("font", UIStyle.font())
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(UIStyle.INK_SOFT, 0.75))
	_panel.add_child(hint)


## Показать подсказку взаимодействия на этот кадр (вызывать каждый кадр, пока она нужна).
func prompt(text: String) -> void:
	_prompt.text = text
	_prompt.visible = true
	_prompt_frame = Engine.get_process_frames()


## Сообщение-свиток вверху экрана (разворачивается, держится, сворачивается).
func notify(text: String, seconds: float = 4.0) -> void:
	_note.text = text
	_note_t = maxf(seconds, 1.0)
	_note_full = _note_t
	_note.modulate.a = 1.0


var _note_full := 0.0


func _process(delta: float) -> void:
	if _in_game() and not get_tree().paused:
		_autosave_t += delta
		if _autosave_t >= AUTOSAVE_SECONDS:
			_autosave_t = 0.0
			if save_game():
				var hud := get_tree().get_first_node_in_group("rpg_hud")
				if hud != null:
					hud.call("flash_save")
	if _prompt.visible and Engine.get_process_frames() - _prompt_frame > 1:
		_prompt.visible = false
	if _note_t > 0.0:
		_note_t -= delta
		var age := _note_full - _note_t
		# разворачивание свитка по ширине при появлении и сворачивание в конце
		var open := clampf(minf(age / 0.28, _note_t / 0.35), 0.0, 1.0)
		var e := 1.0 - pow(1.0 - open, 3.0)
		_note.scale = Vector2(0.08 + 0.92 * e, 1.0)
		_note.modulate.a = clampf(open * 3.0, 0.0, 1.0)
	elif _note.modulate.a > 0.0:
		_note.modulate.a = 0.0

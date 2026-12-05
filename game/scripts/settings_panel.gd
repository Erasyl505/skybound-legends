extends PanelContainer
## Панель настроек (главное меню и пауза). Вкладки: Общие, Графика, Звук, Управление (переназначение клавиш).
## Значения хранит GameState (user://settings.cfg) и применяет сразу.

const UIStyle := preload("res://game/scripts/ui_style.gd")

signal closed

## Действия, которые можно переназначить: [действие, подпись].
const BINDABLE := [
	["move_forward", "Вперёд"], ["move_back", "Назад"], ["move_left", "Влево"], ["move_right", "Вправо"],
	["sprint", "Бег"], ["jump", "Прыжок"], ["dodge", "Уклон"], ["interact", "Действие / разговор"],
	["special", "Особый приём"], ["ability", "Умение класса"],
	["potion_hp", "Зелье здоровья"], ["potion_sp", "Зелье энергии"], ["skill_1", "Навык 1"], ["skill_2", "Навык 2"], ["skill_3", "Навык 3"],
	["ui_inventory", "Инвентарь"], ["ui_stats", "Характеристики"], ["ui_skills", "Навыки"], ["ui_quests", "Журнал заданий"],
	["ui_map", "Карта"], ["pet_cmd", "Команда питомцу"],
]

var tab := "general"
var _body: VBoxContainer
var _tabs: HBoxContainer
var _wait_action := ""
var _wait_btn: Button


func _init() -> void:
	custom_minimum_size = Vector2(620, 0)
	add_theme_stylebox_override("panel", UIStyle.dark_panel(0.92))
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	add_child(v)
	var t := Label.new()
	t.text = "Настройки"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIStyle.text(t, 32, UIStyle.GOLD, true)
	v.add_child(t)
	_tabs = HBoxContainer.new()
	_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	_tabs.add_theme_constant_override("separation", 6)
	v.add_child(_tabs)
	for e: Array in [["general", "Общие"], ["graphics", "Графика"], ["audio", "Звук"], ["controls", "Управление"]]:
		var b := Button.new()
		b.text = String(e[1])
		UIStyle.menu_button(b, 18)
		b.custom_minimum_size = Vector2(140, 40)
		b.pressed.connect(open_tab.bind(String(e[0])))
		b.set_meta("tab", String(e[0]))
		_tabs.add_child(b)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(580, 430)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 12)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_body)
	var b := Button.new()
	b.text = "Готово"
	UIStyle.menu_button(b, 22)
	b.pressed.connect(func() -> void:
		_wait_action = ""
		visible = false
		closed.emit())
	v.add_child(b)
	open_tab(tab)


## Открыть вкладку: general, graphics, audio, controls.
func open_tab(t: String) -> void:
	tab = t
	_wait_action = ""
	for b in _tabs.get_children():
		(b as Button).modulate = Color(1.35, 1.2, 0.8) if String(b.get_meta("tab")) == t else Color(1, 1, 1)
	for c in _body.get_children():
		c.queue_free()
	var gs := get_node_or_null("/root/GameState")
	var st: Dictionary = gs.get("settings") if gs != null else {}
	match t:
		"general":
			_slider(_body, "Чувствительность мыши", float(st.get("sensitivity", 1.0)), 0.3, 2.5, func(x: float) -> void: _change("sensitivity", x), false)
			_check(_body, "Инвертировать ось Y", bool(st.get("invert_y", false)), func(on: bool) -> void: _change("invert_y", on))
			_check(_body, "Субтитры", bool(st.get("subtitles", true)), func(on: bool) -> void: _change("subtitles", on))
			_check(_body, "Миникарта", bool(st.get("minimap", true)), func(on: bool) -> void: _change("minimap", on))
			var note := Label.new()
			note.text = "Игра сохраняется автоматически каждые 90 секунд и при переходах между локациями. F5 — быстрое сохранение, в меню паузы — ручное сохранение и загрузка."
			note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			note.custom_minimum_size = Vector2(560, 0)
			UIStyle.text(note, 15, Color(0.8, 0.76, 0.68))
			_body.add_child(note)
		"graphics":
			var qrow := HBoxContainer.new()
			var ql := Label.new()
			ql.text = "Качество графики"
			ql.custom_minimum_size = Vector2(250, 0)
			UIStyle.text(ql, 19)
			qrow.add_child(ql)
			var opt := OptionButton.new()
			for n in ["Низкое", "Среднее", "Высокое"]:
				opt.add_item(n)
			opt.selected = clampi(int(st.get("quality", 2)), 0, 2)
			opt.add_theme_font_override("font", UIStyle.font())
			opt.add_theme_font_size_override("font_size", 18)
			opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			opt.item_selected.connect(func(i: int) -> void: _change("quality", i))
			qrow.add_child(opt)
			_body.add_child(qrow)
			_slider(_body, "Поле зрения (FOV)", float(st.get("fov", 65.0)) / 100.0, 0.5, 0.95, func(x: float) -> void: _change("fov", x * 100.0), false, "%d°", 100.0)
			_slider(_body, "Дальность прорисовки", float(st.get("view_dist", 1.0)), 0.4, 1.0, func(x: float) -> void: _change("view_dist", x), true)
			_check(_body, "Тени", bool(st.get("shadows", true)), func(on: bool) -> void: _change("shadows", on))
			_check(_body, "Полноэкранный режим", bool(st.get("fullscreen", false)), func(on: bool) -> void: _change("fullscreen", on))
			_check(_body, "Вертикальная синхронизация", bool(st.get("vsync", true)), func(on: bool) -> void: _change("vsync", on))
		"audio":
			_slider(_body, "Общая громкость", float(st.get("volume", 0.8)), 0.0, 1.0, func(x: float) -> void: _change("volume", x), true)
			_slider(_body, "Музыка", float(st.get("music_vol", 0.7)), 0.0, 1.0, func(x: float) -> void: _change("music_vol", x), true)
			_slider(_body, "Звуковые эффекты", float(st.get("sfx_vol", 0.9)), 0.0, 1.0, func(x: float) -> void: _change("sfx_vol", x), true)
			_slider(_body, "Голоса и озвучка", float(st.get("voice_vol", 1.0)), 0.0, 1.0, func(x: float) -> void: _change("voice_vol", x), true)
		"controls":
			var hint := Label.new()
			hint.text = "Нажмите на клавишу действия, затем новую клавишу (или кнопку мыши). Esc — отмена."
			hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hint.custom_minimum_size = Vector2(560, 0)
			UIStyle.text(hint, 15, Color(0.8, 0.76, 0.68))
			_body.add_child(hint)
			for e: Array in BINDABLE:
				if not InputMap.has_action(String(e[0])):
					continue
				var row := HBoxContainer.new()
				var l := Label.new()
				l.text = String(e[1])
				l.custom_minimum_size = Vector2(300, 0)
				UIStyle.text(l, 18)
				row.add_child(l)
				var b := Button.new()
				b.text = _key_name(String(e[0]))
				UIStyle.menu_button(b, 17)
				b.custom_minimum_size = Vector2(220, 36)
				b.pressed.connect(func() -> void:
					_wait_action = String(e[0])
					_wait_btn = b
					b.text = "… нажмите клавишу …")
				row.add_child(b)
				_body.add_child(row)
			var r := Button.new()
			r.text = "Сбросить управление"
			UIStyle.menu_button(r, 17)
			r.pressed.connect(func() -> void:
				_change("keybinds", {})
				r.text = "Сброшено — стандартные клавиши вернутся после перезапуска игры")
			_body.add_child(r)
			var lst := Label.new()
			lst.text = "Мышь: ЛКМ — атака · ПКМ — блок/прицел · колесо — камера.  Tab — артефакты · F5 — сохранить · Esc — пауза."
			lst.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lst.custom_minimum_size = Vector2(560, 0)
			UIStyle.text(lst, 14, Color(0.8, 0.76, 0.68))
			_body.add_child(lst)


func _key_name(action: String) -> String:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var k := (ev as InputEventKey).physical_keycode
			if k == KEY_NONE:
				k = (ev as InputEventKey).keycode
			return OS.get_keycode_string(k)
		if ev is InputEventMouseButton:
			return "Мышь %d" % int((ev as InputEventMouseButton).button_index)
	return "—"


func _input(e: InputEvent) -> void:
	if _wait_action == "" or not visible:
		return
	var code := 0
	if e is InputEventKey and e.pressed and not e.echo:
		var k := (e as InputEventKey).physical_keycode
		if k == KEY_ESCAPE:
			_wait_action = ""
			open_tab("controls")
			get_viewport().set_input_as_handled()
			return
		code = int(k)
	elif e is InputEventMouseButton and e.pressed:
		code = -int((e as InputEventMouseButton).button_index)
	if code == 0:
		return
	get_viewport().set_input_as_handled()
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		var kb: Dictionary = (gs.get("settings") as Dictionary).get("keybinds", {}).duplicate()
		# клавиша, занятая другим действием, освобождается
		for a: String in kb.keys():
			if int(kb[a]) == code and a != _wait_action:
				kb.erase(a)
		kb[_wait_action] = code
		gs.call("set_setting", "keybinds", kb)
	_wait_action = ""
	open_tab.call_deferred("controls")


func _change(k: String, val: Variant) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.call("set_setting", k, val)


func _slider(parent: Control, title: String, val: float, lo: float, hi: float, cb: Callable, pct: bool, fmt: String = "", mul: float = 1.0) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = title
	l.custom_minimum_size = Vector2(250, 0)
	UIStyle.text(l, 19)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.01
	s.value = val
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(s)
	var n := Label.new()
	n.custom_minimum_size = Vector2(64, 0)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UIStyle.text(n, 17, UIStyle.GOLD)
	row.add_child(n)
	var upd := func(x: float) -> void:
		if fmt != "":
			n.text = fmt % int(round(x * mul))
		else:
			n.text = ("%d%%" % int(round(x * 100.0))) if pct else ("%.1f×" % x)
	upd.call(val)
	s.value_changed.connect(func(x: float) -> void:
		upd.call(x)
		cb.call(x))
	parent.add_child(row)


func _check(parent: Control, title: String, on: bool, cb: Callable) -> void:
	var c := CheckButton.new()
	c.text = title
	c.button_pressed = on
	c.add_theme_font_override("font", UIStyle.font())
	c.add_theme_font_size_override("font_size", 19)
	c.add_theme_color_override("font_color", Color(0.93, 0.88, 0.78))
	c.toggled.connect(cb)
	parent.add_child(c)

extends "res://Characters/Heroes/scripts/hero_hud.gd"
## Интерфейс героя в игре: подсказки управления свёрнуты в одну строку (F1 — показать все).

const GAME_COMMON := "WASD — движение · Shift — спринт · Пробел — прыжок · Alt/C — уклон · E — действие · 1/2 — зелья · 3/4/5 — навыки · I — инвентарь · U — характеристики · K — навыки · J — задания · M — карта · Tab — артефакты · Y — питомец · F5 — сохранить · Esc — пауза"

var _hints: Array[Label] = []
var _short: Label
var _f1_was := false


func _ready() -> void:
	await super._ready()
	for l in find_children("*", "Label", true, false):
		var lb := l as Label
		if lb.text == COMMON:
			lb.text = GAME_COMMON
			_hints.append(lb)
		elif HINTS.values().has(lb.text):
			_hints.append(lb)
	for h in _hints:
		h.visible = false
	_short = Label.new()
	_short.text = "F1 — управление"
	_short.add_theme_font_size_override("font_size", 14)
	_short.add_theme_color_override("font_color", Color(1, 0.95, 0.85, 0.75))
	_outline(_short, 4)
	_short.anchor_top = 1.0
	_short.anchor_bottom = 1.0
	_short.offset_left = 24
	_short.offset_top = -58
	add_child(_short)


func _process(dt: float) -> void:
	super._process(dt)
	var f1 := Input.is_physical_key_pressed(KEY_F1)
	if f1 and not _f1_was:
		var show := not (_hints.size() > 0 and _hints[0].visible)
		for h in _hints:
			h.visible = show
		if _short != null:
			_short.visible = not show
	_f1_was = f1

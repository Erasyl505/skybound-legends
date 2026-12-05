extends CanvasLayer
## Интерфейс игрока: имя и класс, здоровье, выносливость, прицел лучника и сила натяжения,
## индикатор щита/защиты, сообщения и подсказка по управлению выбранного класса.

const HeroData := preload("res://Characters/Heroes/scripts/hero_data.gd")

const HINTS := {
	"swordsman": "ЛКМ — комбо из 4 ударов (держать — тяжёлый удар) · ПКМ — защитная стойка / парирование · Q — вращение · F — рывок с ударом",
	"paladin": "ПКМ (держать) — щит · ЛКМ — тяжёлые удары (держать — заряд) · ЛКМ со щитом — удар щитом и мечом / контратака · F — удар щитом · Q — удар о землю",
	"archer": "ПКМ (держать) — прицел · ЛКМ в прицеле: держать — натянуть, отпустить — выстрел · ЛКМ — быстрый выстрел · F — серия · Q — заряженный выстрел",
}
const COMMON := "WASD — движение · Shift — спринт · CapsLock — шаг · Пробел — прыжок · Ctrl — присесть · Alt/C — уклон · E — действие · X — сесть · Z — колено · G — осмотр оружия · H — убрать оружие · B — победа · Tab — выбор героя · Esc — мышь"

var player: Node
var bar: ProgressBar
var st_bar: ProgressBar
var hp_label: Label
var guard_label: Label
var notice_label: Label
var reticle: Control
var charge_bar: ProgressBar
var _notice_t := 0.0
var _spread := 0.6
## Лучник/лучница: прицел виден всегда (точка), при прицеливании (ПКМ) — сходящееся перекрестие.
var _aim_full := false


func _ready() -> void:
	player = get_parent()
	if not player.is_node_ready():
		await player.ready
	var box := VBoxContainer.new()
	box.position = Vector2(24, 20)
	add_child(box)
	var id: String = player.get("hero_id")
	var info: Dictionary = HeroData.HEROES[id]
	var title := Label.new()
	title.text = "%s — %s" % [info["name"], HeroData.class_of(id)["title"]]
	title.add_theme_font_size_override("font_size", 26)
	_outline(title, 6)
	box.add_child(title)
	bar = _bar(Color(0.78, 0.18, 0.16), Vector2(320, 20))
	box.add_child(bar)
	hp_label = Label.new()
	_outline(hp_label, 4)
	box.add_child(hp_label)
	st_bar = _bar(Color(0.25, 0.75, 0.35), Vector2(260, 12))
	box.add_child(st_bar)
	guard_label = Label.new()
	_outline(guard_label, 5)
	guard_label.add_theme_font_size_override("font_size", 20)
	box.add_child(guard_label)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var hints := VBoxContainer.new()
	root.add_child(hints)
	hints.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hints.offset_left = 24
	hints.offset_right = -24
	hints.offset_top = -104
	hints.offset_bottom = -12
	hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for t in [HINTS[String(player.get("cls"))], COMMON]:
		var h := Label.new()
		h.text = t
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.add_theme_font_size_override("font_size", 14 if t == COMMON else 16)
		_outline(h, 4)
		hints.add_child(h)

	notice_label = Label.new()
	notice_label.add_theme_font_size_override("font_size", 30)
	_outline(notice_label, 8)
	notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(notice_label)
	notice_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	notice_label.offset_top = 90
	notice_label.offset_left = -400
	notice_label.offset_right = 400

	# Прицел лучника: перекрестие в центре экрана, сходится при натяжении.
	reticle = Control.new()
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(reticle)
	reticle.set_anchors_preset(Control.PRESET_CENTER)
	reticle.draw.connect(_draw_reticle)
	reticle.visible = false
	charge_bar = _bar(Color(0.55, 1.0, 0.75), Vector2(120, 6))
	root.add_child(charge_bar)
	charge_bar.set_anchors_preset(Control.PRESET_CENTER)
	charge_bar.offset_left = -60
	charge_bar.offset_right = 60
	charge_bar.offset_top = 30
	charge_bar.offset_bottom = 36
	charge_bar.visible = false

	player.connect("health_changed", _on_hp)
	player.connect("notice", _on_notice)
	_on_hp(float(player.get("hp")), float(player.get("max_hp")))


func _outline(l: Label, s: int) -> void:
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", s)


func _bar(c: Color, sz: Vector2) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = sz
	b.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = c
	fill.set_corner_radius_all(4)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	bg.set_corner_radius_all(4)
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", bg)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _on_hp(hp: float, max_hp: float) -> void:
	bar.max_value = max_hp
	bar.value = hp
	hp_label.text = "Здоровье: %d / %d" % [int(ceil(hp)), int(max_hp)]


func _on_notice(t: String) -> void:
	notice_label.text = t
	_notice_t = 2.2


func _process(dt: float) -> void:
	if bar == null:
		return
	st_bar.max_value = float(player.get("max_stamina"))
	st_bar.value = float(player.get("stamina"))
	var info: Dictionary = player.get("combat").call("hud")
	var g := ""
	if info.get("broken", false):
		g = "ЩИТ ПРОБИТ"
		guard_label.add_theme_color_override("font_color", Color(1, 0.4, 0.3))
	elif info.get("guard", false):
		g = "ЩИТ ПОДНЯТ" if player.get("cls") == "paladin" else "ЗАЩИТНАЯ СТОЙКА"
		guard_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.6))
	elif float(info.get("charge", -1.0)) >= 0.0 and player.get("cls") == "paladin":
		g = "ЗАРЯД %d%%" % int(float(info["charge"]) * 100.0)
		guard_label.add_theme_color_override("font_color", Color(1, 0.8, 0.35))
	guard_label.text = g
	var rv: bool = info.get("reticle", false)
	var archer: bool = player.get("cls") == "archer" and String(player.get("state")) != "dead"
	if rv != _aim_full or reticle.visible != (rv or archer):
		reticle.queue_redraw()
	_aim_full = rv
	reticle.visible = rv or archer
	# центр экрана — туда же смотрит луч прицеливания камеры (корневой Control бывает нулевого размера)
	var vc := get_viewport().get_visible_rect().size * 0.5
	reticle.global_position = vc
	charge_bar.global_position = vc + Vector2(-60, 30)
	var ch := float(info.get("charge", -1.0))
	charge_bar.visible = rv and ch >= 0.0
	if charge_bar.visible:
		charge_bar.value = ch * 100.0
	if rv:
		_spread = lerpf(_spread, float(info.get("spread", 0.6)), minf(1.0, 12.0 * dt))
		reticle.queue_redraw()
	if _notice_t > 0.0:
		_notice_t -= dt
		notice_label.modulate.a = clampf(_notice_t * 2.0, 0.0, 1.0)


func _draw_reticle() -> void:
	if not _aim_full:
		# точка в центре экрана — туда летит стрела (луч из центра камеры)
		reticle.draw_circle(Vector2.ZERO, 3.5, Color(0, 0, 0, 0.55))
		reticle.draw_circle(Vector2.ZERO, 2.0, Color(1, 1, 1, 0.9))
		reticle.draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 32, Color(1, 1, 1, 0.35), 1.5)
		return
	var gap := 5.0 + _spread * 18.0
	var c := Color(1, 1, 1, 0.9)
	var sh := Color(0, 0, 0, 0.6)
	for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		reticle.draw_line(d * gap, d * (gap + 10.0), sh, 4.0)
		reticle.draw_line(d * gap, d * (gap + 10.0), c, 2.0)
	reticle.draw_circle(Vector2.ZERO, 2.0, c)

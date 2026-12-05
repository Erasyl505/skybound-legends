extends Node3D
## Предмет данжа, с которым игрок взаимодействует клавишей E:
## lever — рычаг (вкл/выкл), tablet — вращающаяся рунная колонна (4 знака), chest — сундук,
## stone — треснувший камень, открывающий потайную стену, mirror — поворотное зеркало (8 положений по 45°),
## plate — нажимная плита (срабатывает, когда на неё встают), core — древний источник энергии,
## fountain — целебный источник, lore — надпись/записка (текст на экране), boon — запас в комнате подготовки.

signal used(who: Node3D)


@export_enum("lever", "tablet", "chest", "stone", "mirror", "plate", "core", "fountain", "lore", "boon") var kind := "lever"
## Порядковый номер (для последовательностей) или текущий знак колонны (0..3) / положение зеркала (0..7).
@export var number := 0
@export var value := 0
@export var on := false
@export var reward := ""
## Усиление из сундука/запаса: "" — нет, "damage" — урон, "maxhp" — здоровье, "heal" — лечение.
@export var boon := ""
@export_multiline var text := ""
@export var reach := 3.2

var locked := false
var _label: Label3D
var _e_was := false
var _anim := 0.0
var _plate_in := false
var _cool := 0.0


func _ready() -> void:
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 40
	_label.pixel_size = 0.005
	_label.outline_size = 10
	_label.modulate = Color(1.0, 0.85, 0.55)
	_label.position = Vector3(0, 1.4 if kind == "chest" else (3.4 if kind == "tablet" else 2.3), 0)
	_label.visible = false
	_label.no_depth_test = true
	add_child(_label)
	_apply(true)


func _prompt() -> String:
	match kind:
		"lever":
			return "[E] Потянуть рычаг"
		"tablet":
			return "[E] Повернуть рунную колонну"
		"chest":
			return "[E] Открыть сундук"
		"mirror":
			return "[E] Повернуть зеркало"
		"core":
			return "[E] Пробудить источник энергии"
		"fountain":
			return "[E] Испить из источника"
		"lore":
			return "[E] Прочитать"
		"boon":
			return "[E] Взять"
	return "[E] Нажать на треснувший камень"


func _dg() -> Node:
	return get_tree().get_first_node_in_group("volcano_dungeon")


func _process(delta: float) -> void:
	_anim = move_toward(_anim, 1.0, delta * 3.0)
	_cool = maxf(0.0, _cool - delta)
	_apply(false)
	var dg := _dg()
	var pl: CharacterBody3D = dg.call("player") if dg != null else null
	if kind == "plate":
		_label.visible = false
		if pl == null or locked:
			return
		var d := pl.global_position - global_position
		var inside := Vector2(d.x, d.z).length() < 1.5 and absf(d.y) < 1.4
		if inside and not _plate_in and not on:
			use(pl)
		_plate_in = inside
		return
	var near := pl != null and not locked and pl.global_position.distance_to(global_position) < reach
	if (kind == "chest" or kind == "core" or kind == "boon") and on:
		near = false
	_label.visible = near
	if near:
		_label.text = _prompt()
	var e := Input.is_physical_key_pressed(KEY_E)
	var pressed := e and not _e_was
	_e_was = e
	if near and pressed and _cool <= 0.0:
		_cool = 0.25
		use(pl)


func use(who: Node3D) -> void:
	var dg := _dg()
	match kind:
		"lever":
			on = not on
		"stone", "core", "plate":
			on = true
		"tablet":
			value = (value + 1) % 4
		"mirror":
			value = (value + 1) % 8
		"chest", "boon":
			if on:
				return
			on = true
			if dg != null:
				dg.call("give_reward", reward, boon)
		"fountain":
			if dg != null:
				dg.call("heal_player", 9999.0)
				dg.call("toast", text if text != "" else "Прохладная вода источника лечит раны.", 3.0)
		"lore":
			if dg != null:
				dg.call("toast", text, 6.0)
	_anim = 0.0
	used.emit(who)


func set_on(v: bool) -> void:
	on = v
	_anim = 0.0


## Положение подвижных частей: Handle (рычаг), Face (колонна/зеркало), Closed/Open (сундук),
## Glow (камень — гаснет; плита/источник — загорается), Top (плита проседает).
func _apply(instant: bool) -> void:
	var k := 1.0 if instant else _anim
	var handle := get_node_or_null("Handle") as Node3D
	if handle != null:
		var target := 0.65 if on else -0.65
		handle.rotation.x = lerpf(handle.rotation.x, target, k)
	var face := get_node_or_null("Face") as Node3D
	if face != null:
		var ty := value * PI * (0.25 if kind == "mirror" else 0.5)
		var cur := face.rotation.y
		var diff := wrapf(ty - cur, -PI, PI)
		face.rotation.y = cur + diff * (1.0 if instant else minf(1.0, k * 1.4))
	var closed := get_node_or_null("Closed") as Node3D
	var opened := get_node_or_null("Open") as Node3D
	if closed != null and opened != null:
		closed.visible = not on
		opened.visible = on
	var glow := get_node_or_null("Glow") as Node3D
	if glow != null:
		glow.visible = on if kind in ["plate", "core", "boon"] else not on
		if kind == "boon":
			glow.visible = not on
	var top := get_node_or_null("Top") as Node3D
	if top != null:
		top.position.y = lerpf(top.position.y, -0.09 if on else 0.0, k)

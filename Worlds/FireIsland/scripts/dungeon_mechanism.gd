extends Node3D
## Древний механизм: ждёт энергию от нескольких источников (головоломок с feeds на этот узел).
## Каждый источник зажигает свой узел Slot_<имя>. Когда все запитаны: механизм Machine вращается,
## узел Runes становится видимым (руны загораются), пол дрожит, дочерние двери медленно открываются.

@export var required := 3
@export var done_text := "Механизм пробудился! Врата открываются."
@export var door_time := 6.0

var powered: Dictionary = {}
var active := false
var _spin := 0.0


func _ready() -> void:
	for c in get_children():
		if String(c.name).begins_with("Slot_") or c.name == "Runes":
			(c as Node3D).visible = false


func power(source: String) -> void:
	if powered.has(source):
		return
	powered[source] = true
	var slot := get_node_or_null("Slot_" + source) as Node3D
	if slot != null:
		slot.visible = true
	var d := get_tree().get_first_node_in_group("volcano_dungeon")
	if powered.size() >= required:
		_activate()
	elif d != null:
		d.call("toast", "Источник энергии пробуждён: %d из %d. Механизм в центре зала гудит." % [powered.size(), required], 4.0)
		d.call("shake", 0.25, 1.0)


func _activate() -> void:
	active = true
	var runes := get_node_or_null("Runes") as Node3D
	if runes != null:
		runes.visible = true
	for c in get_children():
		if c.has_method("open"):
			c.set("duration", door_time)
			c.call("open")
	var d := get_tree().get_first_node_in_group("volcano_dungeon")
	if d != null:
		d.call("toast", done_text, 5.0)
		d.call("shake", 0.6, 4.0)


func _process(delta: float) -> void:
	var machine := get_node_or_null("Machine") as Node3D
	if machine == null:
		return
	var target := 1.4 if active else 0.08 * powered.size()
	_spin = move_toward(_spin, target, delta * 0.5)
	var i := 0
	for ring in machine.get_children():
		if ring is Node3D:
			(ring as Node3D).rotate_y(_spin * delta * (1.0 if i % 2 == 0 else -1.3))
			i += 1

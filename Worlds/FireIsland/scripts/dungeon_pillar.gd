extends StaticBody3D
## Разрушаемая колонна арены. Ломается от тарана босса (break_pillar) или от ударов (take_damage).
## Дочерние узлы: Whole — целая колонна, Broken — обломки (скрыты), Shape — высокая коллизия, Stump — пенёк.

@export var max_hp := 260.0
@export var broken := false

var hp := 260.0
var _fall := -1.0


func _ready() -> void:
	add_to_group("dungeon_breakable")
	hp = max_hp
	_show(broken)


func take_damage(amount: float, _from: Node = null, _crit: bool = false) -> void:
	if broken:
		return
	hp -= amount
	if hp <= 0.0:
		break_pillar()


func break_pillar() -> void:
	if broken:
		return
	broken = true
	_fall = 0.0
	_show(true)
	var d := get_tree().get_first_node_in_group("volcano_dungeon")
	if d != null:
		d.call("shake", 0.8, 1.0)


func reset_pillar() -> void:
	broken = false
	hp = max_hp
	_fall = -1.0
	_show(false)


func _show(b: bool) -> void:
	var whole := get_node_or_null("Whole") as Node3D
	var bro := get_node_or_null("Broken") as Node3D
	if whole != null:
		whole.visible = not b
	if bro != null:
		bro.visible = b
		bro.position.y = 0.0 if not b else 3.0
	var sh := get_node_or_null("Shape") as CollisionShape3D
	if sh != null:
		sh.set_deferred("disabled", b)


func _process(delta: float) -> void:
	if _fall < 0.0:
		return
	_fall += delta
	var bro := get_node_or_null("Broken") as Node3D
	if bro != null:
		bro.position.y = maxf(0.0, 3.0 - _fall * _fall * 9.0)
	if _fall > 1.0:
		_fall = -1.0

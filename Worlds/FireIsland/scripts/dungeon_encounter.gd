extends Node3D
## Боевой зал: когда игрок входит в Trigger (Area3D), двери зала (дочерние dungeon_door) захлопываются,
## враги из узла Enemies пробуждаются. Все враги повержены — двери открываются.
## Если игрок пал — бой сбрасывается: враги на местах, двери открыты, ловушку можно запустить снова.

signal cleared

@export var start_text := "Стражи пробуждаются!"
@export var clear_text := "Стражи повержены. Двери открыты."
@export var done := false

var active := false


func _ready() -> void:
	var tr := get_node_or_null("Trigger") as Area3D
	if tr != null:
		tr.body_entered.connect(_on_enter)
	var d := get_tree().get_first_node_in_group("volcano_dungeon")
	if d != null and d.has_signal("player_died"):
		d.connect("player_died", _on_player_died)


func _enemies() -> Array:
	var e := get_node_or_null("Enemies")
	return e.get_children() if e != null else []


func _dg() -> Node:
	return get_tree().get_first_node_in_group("volcano_dungeon")


func _on_enter(body: Node3D) -> void:
	var d := _dg()
	if done or active or d == null or body != d.call("player"):
		return
	start()


func start() -> void:
	active = true
	for c in get_children():
		if c.has_method("close"):
			c.call("close", 0.8)
	for e in _enemies():
		e.call("activate")
	var d := _dg()
	if d != null:
		d.call("toast", start_text, 3.5)
		d.call("shake", 0.45, 1.5)


func _process(_delta: float) -> void:
	if not active:
		return
	for e in _enemies():
		if not e.call("is_dead"):
			return
	active = false
	done = true
	for c in get_children():
		if c.has_method("open"):
			c.call("open")
	var d := _dg()
	if d != null:
		d.call("toast", clear_text, 4.0)
	cleared.emit()


func _on_player_died() -> void:
	if not active:
		return
	active = false
	for e in _enemies():
		e.call("reset_enemy")
	for c in get_children():
		if c.has_method("open") and String(c.name).begins_with("Entry"):
			c.call("open")

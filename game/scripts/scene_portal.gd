extends Area3D
## Переход в другую сцену: игрок входит в зону — GameState переносит его в target_scene на точку target_spawn.

@export_file("*.tscn") var target_scene := ""
@export var target_spawn := ""
@export var enabled := true
@export var travel_text := ""

var _busy := false


func _ready() -> void:
	body_entered.connect(_on_body)


func _on_body(body: Node3D) -> void:
	if not enabled or _busy or not body.is_in_group("player") or target_scene == "":
		return
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	_busy = true
	if travel_text != "":
		gs.call("notify", travel_text, 3.0)
	gs.call("travel", target_scene, target_spawn)

extends Node3D
## Награда за босса. Слушает сигнал won арены (родитель). После победы отмечает босса в GameState
## и выкладывает артефакт (сцена drop_scene) на месте этого узла — только если артефакт ещё не собран.
## Если босс уже побеждён в этом сохранении, арена сразу «пустая»: босса нет, ворота открыты.

@export var boss_id := ""
@export var artifact_id := ""
@export var drop_scene: PackedScene
## Отметка в GameState.flags вместо артефакта (для боссов без артефакта, например Короля-Скелета).
@export var flag := ""


func _ready() -> void:
	var arena := get_parent()
	if arena != null and arena.has_signal("won"):
		arena.connect("won", _on_won)
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	if gs.call("boss_defeated", boss_id):
		if arena != null and arena.has_method("set_defeated"):
			arena.call_deferred("set_defeated")
		if artifact_id != "" and not gs.call("has_artifact", artifact_id):
			call_deferred("_drop")


func _on_won() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	var need: bool = gs.call("defeat_boss", boss_id)
	if flag != "":
		gs.call("set_flag", flag, true)
	if artifact_id != "" and need:
		_drop()


func _drop() -> void:
	if drop_scene == null or get_node_or_null("Drop") != null:
		return
	var d := drop_scene.instantiate() as Node3D
	d.name = "Drop"
	add_child(d)

extends Node3D
## Награда босса: парящий легендарный артефакт. Подойти и нажать E — артефакт уходит в книгу заданий навсегда.
## Если артефакт уже собран (в этом сохранении), узел сам исчезает.

@export var artifact_id := ""
@export var reach := 3.2

var _t := 0.0
var _taken := -1.0
var _e_was := false
var _model: Node3D


func _ready() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.call("has_artifact", artifact_id):
		queue_free()
		return
	_model = get_node_or_null("Model") as Node3D


func _rt() -> Node:
	return get_tree().get_first_node_in_group("volcano_dungeon")


func _pl() -> Node3D:
	var rt := _rt()
	if rt != null and rt.call("player") != null:
		return rt.call("player")
	return get_tree().get_first_node_in_group("player") as Node3D


func _process(delta: float) -> void:
	_t += delta
	if _model == null:
		return
	if _taken >= 0.0:
		# короткая анимация: артефакт взмывает к игроку, вспыхивает и исчезает
		_taken += delta
		var pl: Node3D = _pl()
		if pl != null:
			_model.global_position = _model.global_position.lerp(pl.global_position + Vector3(0, 1.5, 0), minf(1.0, delta * 4.0))
		_model.scale = Vector3.ONE * maxf(0.01, 1.0 - _taken * 0.9)
		if _taken > 1.1:
			queue_free()
		return
	_model.position.y = 1.4 + sin(_t * 2.0) * 0.18
	var pl: Node3D = _pl()
	var gs := get_node_or_null("/root/GameState")
	if pl == null or gs == null:
		return
	var near := pl.global_position.distance_to(global_position) < reach
	var e := Input.is_physical_key_pressed(KEY_E)
	if near:
		gs.call("prompt", "E — взять: %s" % gs.call("artifact_name", artifact_id))
		if e and not _e_was:
			take()
	_e_was = e


func take() -> bool:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or _taken >= 0.0:
		return false
	if not gs.call("collect_artifact", artifact_id):
		return false
	_taken = 0.0
	var a: Dictionary = gs.get("ARTIFACTS")[artifact_id]
	var msg := "Получен легендарный артефакт: %s! Медальон AURELION отзывается на его свет." % a["name"]
	var w := get_node_or_null("/root/World")
	if w != null:
		w.call("on_artifact", artifact_id)
	gs.call("notify", msg, 6.0)
	var rt := _rt()
	if rt != null:
		rt.call("toast", msg, 6.0)
		rt.call("shake", 0.3, 0.6)
	return true

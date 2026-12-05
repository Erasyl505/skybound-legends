extends "res://Characters/Heroes/scripts/hero_player.gd"
## Герой в игре (остров, гробница, последний зал).
## Отличия от HeroPlayer:
##  • при входе в сцену встаёт на точку GameState.spawn_point;
##  • Tab не уводит на экран выбора (Tab — книга артефактов);
##  • после гибели герой встаёт у последней контрольной точки, а не перезагружает уровень;
##  • в меню (frozen = true) герой не управляется.

var frozen := false
var _spawn := Vector3.ZERO


func _ready() -> void:
	# выбранный героем персонаж хранится в сохранении — подхватываем его, если выбора в этой сессии не было
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		if not Engine.has_meta("selected_hero") and String(gs.get("hero")) != "":
			Engine.set_meta("selected_hero", String(gs.get("hero")))
		var sp_name := String(gs.get("spawn_point"))
		if sp_name != "" and not sp_name.begins_with("@"):
			var sp := get_tree().current_scene.find_child(sp_name, true, false) as Node3D
			if sp != null:
				global_position = sp.global_position + Vector3(0, 0.1, 0)
				rotation.y = sp.global_rotation.y
			gs.set("spawn_point", "")
	super._ready()
	_spawn = global_position
	if DisplayServer.get_name() == "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(e: InputEvent) -> void:
	if frozen or get_tree().paused:
		return
	super._unhandled_input(e)


func _physics_process(dt: float) -> void:
	if frozen:
		return
	super._physics_process(dt)


## Поставить героя в точку и повернуть камеру (yaw — радианы, взгляд вдоль -Z при 0).
func place(p: Vector3, yaw: float, pitch: float = -0.25) -> void:
	global_position = p
	velocity = Vector3.ZERO
	_yaw = yaw
	_pitch = pitch
	if model != null:
		model.rotation.y = yaw + PI


func die() -> void:
	if state == "dead":
		return
	state = "dead"
	_act = {}
	combat.call("cancel")
	anim.set_upper(&"", &"", 0.0, 0.0)
	aim_pitch = 0.0
	anim.travel(&"death")
	died.emit()
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.call("notify", "Герой пал… Тьма отступает — вы встаёте у последнего огня.", 4.0)
	await get_tree().create_timer(2.6).timeout
	if not is_inside_tree():
		return
	var dg := get_tree().get_first_node_in_group("volcano_dungeon")
	var back := _spawn
	if dg != null and dg.get("respawn") is Vector3 and (dg.get("respawn") as Vector3) != Vector3.ZERO:
		back = dg.get("respawn")
	global_position = back + Vector3(0, 0.2, 0)
	velocity = Vector3.ZERO
	hp = max_hp
	stamina = max_stamina
	state = "free"
	_iframe = 2.0
	anim.travel(&"loco")
	health_changed.emit(hp, max_hp)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

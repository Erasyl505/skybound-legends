extends Node3D
## Арена босса. Игрок входит в Trigger → вход захлопывается → камера облетает зал и показывает босса →
## босс пробуждается → бой (полоса здоровья вверху экрана). Победа открывает вход и сокровищницу.
## Если игрок пал — бой сбрасывается (босс и колонны на местах), повторное вступление без облёта камеры.
## Узлы: Trigger (Area3D), Boss (dungeon_enemy.gd), EntryDoor/TreasuryDoor (dungeon_door.gd), Pillars, CamA, CamB.

signal won

@export var boss_title := "Страж Святилища"
@export var win_text := "Страж Святилища повержен! Сокровищница открыта."
@export var intro_text := "Двери захлопнулись за спиной…"
## Сколько длится облёт камеры (сек).
@export var intro_time := 4.4

var state := "wait"
var _t := 0.0
var _cam: Camera3D
var _prev_cam: Camera3D
var _seen_intro := false


func _ready() -> void:
	var tr := get_node_or_null("Trigger") as Area3D
	if tr != null:
		tr.body_entered.connect(_on_enter)
	var boss := get_node_or_null("Boss")
	if boss != null:
		boss.connect("died", _on_boss_died)
	var d := _dg()
	if d != null and d.has_signal("player_died"):
		d.connect("player_died", _on_player_died)


func _dg() -> Node:
	return get_tree().get_first_node_in_group("volcano_dungeon")


func _on_enter(body: Node3D) -> void:
	var d := _dg()
	if state != "wait" or d == null or body != d.call("player"):
		return
	for c in get_children():
		if c.has_method("close") and not String(c.name).begins_with("Treasury"):
			c.call("close", 1.2)
	d.call("shake", 0.4, 1.2)
	if _seen_intro:
		_begin_fight()
		return
	_seen_intro = true
	state = "intro"
	_t = 0.0
	_prev_cam = get_viewport().get_camera_3d()
	_cam = Camera3D.new()
	_cam.name = "IntroCamera"
	_cam.far = 800.0
	add_child(_cam)
	var a := get_node_or_null("CamA") as Node3D
	if a != null:
		_cam.global_transform = a.global_transform
	_cam.make_current()
	var pl: Node = d.call("player")
	if pl != null:
		pl.set_physics_process(false)
	d.call("toast", intro_text, 2.0)


func _process(delta: float) -> void:
	if state != "intro":
		return
	_t += delta
	var a := get_node_or_null("CamA") as Node3D
	var b := get_node_or_null("CamB") as Node3D
	var boss := get_node_or_null("Boss") as Node3D
	if a != null and b != null and boss != null:
		var k := clampf(_t / (intro_time - 0.4), 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		var p := a.global_position.lerp(b.global_position, k)
		_cam.global_position = p
		_cam.look_at(boss.global_position + Vector3(0, 4.0 - k * 1.0, 0), Vector3.UP)
	if _t > intro_time * 0.45 and _t - delta <= intro_time * 0.45:
		var d := _dg()
		if d != null:
			d.call("toast", boss_title + " пробуждается!", 3.0)
			d.call("shake", 0.6, 1.6)
		if boss != null:
			boss.call("activate")
	if _t > intro_time:
		_end_intro()


func _end_intro() -> void:
	if _prev_cam != null and is_instance_valid(_prev_cam):
		_prev_cam.make_current()
	if _cam != null:
		_cam.queue_free()
		_cam = null
	var d := _dg()
	if d != null:
		var pl: Node = d.call("player")
		if pl != null:
			pl.set_physics_process(true)
	_begin_fight()


func _begin_fight() -> void:
	state = "fight"
	var boss := get_node_or_null("Boss")
	if boss != null and String(boss.get("state")) == "sleep":
		boss.call("activate")
	var d := _dg()
	if d != null and boss != null:
		d.call("show_boss", boss_title)
		d.call("boss_hp", float(boss.get("hp")), float(boss.get("max_hp")))


func _on_boss_died(_e: Node) -> void:
	state = "won"
	for c in get_children():
		if c.has_method("open"):
			c.call("open")
	var d := _dg()
	if d != null:
		d.call("hide_boss")
		d.call("toast", win_text, 6.0)
		d.call("shake", 0.9, 2.0)
	won.emit()


func _on_player_died() -> void:
	if state != "fight" and state != "intro":
		return
	if state == "intro":
		_end_intro()
	state = "wait"
	var boss := get_node_or_null("Boss")
	if boss != null:
		boss.call("reset_enemy")
	var pillars := get_node_or_null("Pillars")
	if pillars != null:
		for p in pillars.get_children():
			if p.has_method("reset_pillar"):
				p.call("reset_pillar")
	for c in get_children():
		if c.has_method("open") and not String(c.name).begins_with("Treasury"):
			c.call("open")
	var d := _dg()
	if d != null:
		d.call("hide_boss")


## Босс уже побеждён в этом сохранении: арена пустая, все ворота открыты.
func set_defeated() -> void:
	state = "won"
	var boss := get_node_or_null("Boss")
	if boss != null:
		boss.set("state", "dead")
		boss.set("hp", 0.0)
		(boss as Node3D).visible = false
		boss.set_physics_process(false)
		for c in boss.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).disabled = true
	for c in get_children():
		if c.has_method("open"):
			c.call("open")

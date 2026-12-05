extends CharacterBody3D
## NPC из набора «NPC трёх островов»: модель GLB с клипами Idle_Breathing, Idle_LookAround, Idle_Work, Talk_Gesture,
## Greet_Wave, Walk_Loop, React_Surprised. Стоит на своём месте, занят делом, здоровается и поворачивается к герою.
## E — диалог (окно диалога в HUD). Над головой — имя и отметка задания (! или ?).

const Dialogue := preload("res://game/rpg/dialogue.gd")

var npc_id := ""
var display_name := ""
var reach := 3.4
var work := true
var _ap: AnimationPlayer
var _model: Node3D
var _cur := ""
var _t := 0.0
var _greeted := false
var _talking := 0.0
var _mark: Label3D
var _name: Label3D
var _bark_t := 0.0
var _home_yaw := 0.0
var _mark_t := 0.0


static func create(scene_path: String, id: String, pos: Vector3, yaw: float) -> CharacterBody3D:
	var ps := load(scene_path) as PackedScene
	var n := ps.instantiate() as CharacterBody3D
	n.set_script(load("res://game/rpg/npc.gd"))
	n.set("npc_id", id)
	n.position = pos
	n.rotation.y = yaw
	n.name = "NPC_" + id
	return n


func _ready() -> void:
	add_to_group("npcs")
	collision_layer = 1
	collision_mask = 1
	if display_name == "":
		display_name = String(Dialogue.NAMES.get(npc_id, npc_id))
	_home_yaw = rotation.y
	_model = get_node_or_null("Model") as Node3D
	if _model != null:
		var aps := _model.find_children("*", "AnimationPlayer", true, false)
		if aps.size() > 0:
			_ap = aps[0]
	_play("Idle_Work" if work else "Idle_Breathing")
	if _ap != null:
		_ap.seek(randf() * 3.0, true)
	_name = Label3D.new()
	_name.text = display_name
	_name.font_size = 34
	_name.outline_size = 8
	_name.pixel_size = 0.005
	_name.modulate = Color(1.0, 0.93, 0.75)
	_name.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name.position.y = 2.15
	_name.visible = false
	add_child(_name)
	_mark = Label3D.new()
	_mark.font_size = 120
	_mark.outline_size = 16
	_mark.pixel_size = 0.006
	_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mark.position.y = 2.6
	_mark.modulate = Color(1.0, 0.85, 0.2)
	_mark.no_depth_test = true
	add_child(_mark)
	_snap_to_ground()


func _snap_to_ground() -> void:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 3, 0), global_position + Vector3(0, -20, 0))
	q.collision_mask = 1
	q.exclude = [get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if not r.is_empty():
		global_position.y = float(r["position"].y) + 0.02


func _play(n: String, blend: float = 0.3) -> void:
	if _ap == null or _cur == n:
		return
	if not _ap.has_animation(n):
		if n == "Idle_Work" and _ap.has_animation("Idle_Breathing"):
			n = "Idle_Breathing"
		else:
			return
	var a := _ap.get_animation(n)
	a.loop_mode = Animation.LOOP_NONE if n in ["Greet_Wave", "React_Surprised"] else Animation.LOOP_LINEAR
	_ap.play(n, blend)
	_cur = n


func _process(dt: float) -> void:
	_t += dt
	_bark_t -= dt
	_mark_t -= dt
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl == null:
		return
	var to := pl.global_position - global_position
	to.y = 0
	var d := to.length()
	if d > 80.0:
		return
	if _mark_t <= 0.0:
		_mark_t = 0.5
		var rpg := get_node_or_null("/root/RPG")
		if rpg != null:
			var m := Dialogue.marker(npc_id, rpg)
			_mark.text = m
			_mark.modulate = Color(1.0, 0.85, 0.2) if m == "!" else Color(0.55, 0.85, 1.0)
	_mark.position.y = 2.6 + sin(_t * 3.0) * 0.08
	_name.visible = d < 14.0
	if _talking > 0.0:
		_talking -= dt
		_face(to, dt)
		_play("Talk_Gesture")
		return
	if d < 6.0:
		_face(to, dt)
		if not _greeted:
			_greeted = true
			_play("Greet_Wave")
			_bark()
		elif _cur == "Greet_Wave" and not _ap.is_playing():
			_play("Idle_Breathing")
		elif _cur != "Greet_Wave":
			_play("Idle_Breathing")
		if d < reach and _nearest(pl):
			var gs := get_node_or_null("/root/GameState")
			if gs != null and not bool(pl.get("frozen")):
				gs.call("prompt", "E — поговорить: %s" % display_name)
			if Input.is_action_just_pressed("interact") and not bool(pl.get("frozen")):
				talk()
	else:
		if d > 12.0:
			_greeted = false
		rotation.y = lerp_angle(rotation.y, _home_yaw, minf(1.0, dt * 2.0))
		if _cur == "Greet_Wave" and _ap != null and _ap.is_playing():
			return
		_play("Idle_Work" if work and fmod(_t, 20.0) < 14.0 else ("Idle_LookAround" if fmod(_t, 20.0) < 17.0 else "Idle_Breathing"))


func _nearest(pl: Node3D) -> bool:
	var me := global_position.distance_to(pl.global_position)
	for n in get_tree().get_nodes_in_group("npcs"):
		if n != self and (n as Node3D).global_position.distance_to(pl.global_position) < me:
			return false
	for v in get_tree().get_nodes_in_group("villagers"):
		if (v as Node3D).global_position.distance_to(pl.global_position) < me and v.has_meta("npc_id"):
			return false
	return true


func _face(to: Vector3, dt: float) -> void:
	if to.length() < 0.05:
		return
	# модель смотрит вдоль -Z узла (Model повернут на 180°)
	rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z) + PI, minf(1.0, dt * 5.0))


func _bark() -> void:
	if _bark_t > 0.0 or not Dialogue.BARKS.has(npc_id):
		return
	_bark_t = 25.0
	var lines: Array = Dialogue.BARKS[npc_id]
	var l := Label3D.new()
	l.text = String(lines[randi() % lines.size()])
	l.font_size = 30
	l.outline_size = 8
	l.pixel_size = 0.005
	l.modulate = Color(1, 1, 0.92)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 2.45
	add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(2.5)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)


func talk() -> void:
	_talking = 2.5
	var hud := get_tree().get_first_node_in_group("rpg_hud")
	if hud != null:
		hud.call("open_dialogue", npc_id, self)


func keep_talking(sec: float) -> void:
	_talking = maxf(_talking, sec)

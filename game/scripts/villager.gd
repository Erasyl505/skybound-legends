extends CharacterBody3D
## Житель деревни: гуляет возле своего места, отдыхает, оглядывается; когда герой рядом —
## поворачивается к нему. E — поговорить (реплика появляется свитком, реплики идут по кругу).

@export_file("*.scn") var model_path := ""
@export var display_name := "Житель"
@export var lines := PackedStringArray()
## Радиус прогулки вокруг дома (0 — стоит на месте).
@export var wander := 7.0
@export var walk_speed := 1.3
## Бегает (дети).
@export var runner := false
@export var talk_reach := 3.2

var model: Node3D
var home := Vector3.ZERO
var _target := Vector3.ZERO
var _wait := 0.0
var _line := 0
var _e_was := false
var _stuck := 0.0
var _last_pos := Vector3.ZERO
var _talk_t := 0.0
var _rng := RandomNumberGenerator.new()
var _gravity := 20.0


func _ready() -> void:
	add_to_group("villagers")
	home = global_position
	_target = home
	_rng.seed = hash(name)
	_wait = _rng.randf_range(0.5, 4.0)
	if model_path != "" and ResourceLoader.exists(model_path):
		model = (load(model_path) as PackedScene).instantiate() as Node3D
		model.set("start_animation", &"idle")
		add_child(model)
		var ap := model.get_node_or_null("AnimationPlayer") as AnimationPlayer
		if ap != null:
			ap.speed_scale = _rng.randf_range(0.9, 1.1)
			ap.seek(_rng.randf_range(0.0, 2.5), true)
	if not has_node("Capsule"):
		var cs := CollisionShape3D.new()
		cs.name = "Capsule"
		var cap := CapsuleShape3D.new()
		cap.radius = 0.32
		cap.height = 1.6
		cs.shape = cap
		cs.position.y = 0.8
		add_child(cs)
	floor_snap_length = 0.4


func _play(a: StringName, speed: float = 1.0) -> void:
	if model != null:
		model.call("play", a, false, speed)


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func _face(dir: Vector3, dt: float) -> void:
	if model == null or dir.length() < 0.05:
		return
	var want := atan2(dir.x, dir.z)
	model.rotation.y = lerp_angle(model.rotation.y, want, minf(1.0, 6.0 * dt))


func _physics_process(dt: float) -> void:
	var pl := _player()
	var far := pl == null or pl.global_position.distance_to(global_position) > 140.0
	if far:
		return
	var to_pl := Vector3.ZERO
	var near := false
	if pl != null and pl.is_visible_in_tree():
		to_pl = pl.global_position - global_position
		to_pl.y = 0
		near = to_pl.length() < talk_reach
	if not is_on_floor():
		velocity.y -= _gravity * dt
	else:
		velocity.y = -0.5
	var hv := Vector3.ZERO
	if near or _talk_t > 0.0:
		_talk_t = maxf(0.0, _talk_t - dt)
		_face(to_pl, dt)
		_play(&"idle")
		_prompt(near)
	elif wander > 0.0:
		var d := _target - global_position
		d.y = 0
		if _wait > 0.0:
			_wait -= dt
			_play(&"idle_look" if int(_wait * 10.0) % 37 == 0 and model != null and model.call("current") != &"idle_look" else &"idle")
			if _wait <= 0.0:
				var a := _rng.randf() * TAU
				var r := _rng.randf_range(wander * 0.3, wander)
				_target = home + Vector3(cos(a) * r, 0, sin(a) * r)
				_stuck = 0.0
		elif d.length() < 0.6:
			_wait = _rng.randf_range(2.5, 7.0) if not runner else _rng.randf_range(0.3, 1.5)
		else:
			var spd := walk_speed * (2.6 if runner else 1.0)
			hv = d.normalized() * spd
			_face(d, dt)
			_play(&"run" if runner else &"walk", 1.0)
			_stuck += dt
			if _stuck > 1.0:
				if global_position.distance_to(_last_pos) < 0.25:
					_wait = _rng.randf_range(1.0, 3.0)
				_stuck = 0.0
				_last_pos = global_position
	else:
		_play(&"idle")
	velocity.x = hv.x
	velocity.z = hv.z
	move_and_slide()
	if global_position.y < home.y - 30.0:
		global_position = home
		velocity = Vector3.ZERO


func keep_talking(sec: float) -> void:
	_talk_t = maxf(_talk_t, sec)


func _prompt(near: bool) -> void:
	if not near or lines.is_empty():
		return
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	var nearest := true
	var pl := _player()
	if "frozen" in pl and bool(pl.get("frozen")):
		return
	for v in get_tree().get_nodes_in_group("villagers") + get_tree().get_nodes_in_group("npcs"):
		if v != self and (v as Node3D).global_position.distance_to(pl.global_position) < global_position.distance_to(pl.global_position):
			nearest = false
			break
	if not nearest:
		return
	gs.call("prompt", "E — поговорить: %s" % display_name)
	var e := Input.is_physical_key_pressed(KEY_E)
	var hud := get_tree().get_first_node_in_group("rpg_hud")
	if e and not _e_was and has_meta("npc_id") and hud != null:
		hud.call("open_dialogue", String(get_meta("npc_id")), self)
		_talk_t = 4.0
	elif e and not _e_was:
		gs.call("notify", "%s: «%s»" % [display_name, lines[_line % lines.size()]], 6.0)
		_line += 1
		_talk_t = 4.0
	_e_was = e

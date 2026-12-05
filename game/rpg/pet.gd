extends CharacterBody3D
## Питомец Лучик — щенок, спасённый в задании «Потерявшийся щенок». Ходит за героем, атакует врагов,
## получает опыт за победы и растёт в уровне (урон и здоровье). Y — режим: «Следовать / Атаковать / Ждать».
## Если ранен до нуля — убегает к герою и отдыхает 20 секунд.

const Model := preload("res://game/rpg/mob_model.gd")
const FX := preload("res://game/rpg/fx.gd")
const StepUp := preload("res://game/rpg/step_up.gd")

const MODES := ["follow", "attack", "stay"]
const MODE_NAMES := {"follow": "рядом", "attack": "в бой", "stay": "ждёт"}

var mode := "attack"
var mode_name := "в бой"
var max_hp := 100.0
var hp := 100.0
var model: Node3D
var _target: Node3D
var _cd := 0.0
var _rest := 0.0
var _look := 0.0
var _stay_at := Vector3.ZERO
var _bark_t := 0.0
var puppy_mode := false  # щенок до возвращения хозяйке: просто бежит следом


func _ready() -> void:
	add_to_group("pet")
	collision_layer = 0
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	sh.radius = 0.3
	sh.height = 0.8
	cs.shape = sh
	cs.position.y = 0.4
	add_child(cs)
	model = Node3D.new()
	model.set_script(Model)
	add_child(model)
	model.call("setup", "wolf", Color(0.95, 0.78, 0.45), Color(0, 0, 0, 0), 0.5)
	_refresh_stats()
	hp = max_hp
	if puppy_mode:
		mode = "follow"
	mode_name = MODE_NAMES[mode]


func _refresh_stats() -> void:
	var rpg := get_node_or_null("/root/RPG")
	if rpg != null:
		var st: Dictionary = rpg.call("pet_stats")
		max_hp = float(st["max_hp"])
	var lvl := int(rpg.get("pet")["level"]) if rpg != null else 1
	if model != null:
		model.scale = Vector3.ONE * (0.85 + minf(lvl, 30) * 0.02)


func cycle_mode() -> void:
	if puppy_mode:
		return
	mode = MODES[(MODES.find(mode) + 1) % MODES.size()]
	mode_name = MODE_NAMES[mode]
	_stay_at = global_position
	_target = null
	var au := get_node_or_null("/root/Audio")
	if au != null:
		au.call("sfx", "bark", global_position, -2.0, 1.4)


func take_damage(amount: float, _from: Node = null, _crit: bool = false) -> void:
	if _rest > 0.0:
		return
	hp -= amount
	if hp <= 0.0:
		hp = 0.0
		_rest = 20.0
		_target = null


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func _physics_process(dt: float) -> void:
	var pl := _player()
	if pl == null:
		return
	_cd = maxf(0.0, _cd - dt)
	_look -= dt
	_bark_t -= dt
	if _rest > 0.0:
		_rest -= dt
		hp = minf(max_hp, hp + max_hp / 20.0 * dt)
	elif hp < max_hp:
		hp = minf(max_hp, hp + max_hp * 0.01 * dt)
	if not is_on_floor():
		velocity.y -= 22.0 * dt
	else:
		velocity.y = -0.3
	var goal := pl.global_position + pl.global_transform.basis.x * 1.4 + pl.global_transform.basis.z * 1.2
	var spd := 0.0
	# цель
	if mode == "attack" and _rest <= 0.0 and not puppy_mode:
		if _target != null and (not is_instance_valid(_target) or str(_target.get("state")) == "dead" or _target.global_position.distance_to(pl.global_position) > 22.0):
			_target = null
		if _target == null and _look <= 0.0:
			_look = 0.5
			var best := 14.0
			for e in get_tree().get_nodes_in_group("enemies"):
				var n := e as Node3D
				if n == null or str(n.get("state")) in ["dead", "sleep", "wake"]:
					continue
				var d := n.global_position.distance_to(pl.global_position)
				if d < best:
					best = d
					_target = n
	elif mode == "stay":
		goal = _stay_at
	if _target != null:
		goal = _target.global_position
	var to := goal - global_position
	to.y = 0
	var dist := to.length()
	var near := 1.6 if _target != null else 0.8
	if dist > near:
		spd = clampf(dist * 1.6, 2.0, 9.5)
		if dist > 40.0:
			global_position = pl.global_position + Vector3(1, 0.5, 1)
			spd = 0.0
		var dir := to.normalized()
		velocity.x = dir.x * spd
		velocity.z = dir.z * spd
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1.0, dt * 10.0))
	else:
		velocity.x = move_toward(velocity.x, 0, dt * 20)
		velocity.z = move_toward(velocity.z, 0, dt * 20)
		if _target != null and _cd <= 0.0:
			_bite()
	var pre_v := velocity
	var was_floor := is_on_floor()
	move_and_slide()
	if was_floor:
		StepUp.try(self, pre_v, dt, 0.4)
	if model != null:
		model.set("speed", Vector2(velocity.x, velocity.z).length())
		if spd < 0.3 and model.get("atk") as float < 0.0:
			model.call("play", "idle")
		elif spd >= 0.3:
			model.call("play", "run" if spd > 4.0 else "walk")


func _bite() -> void:
	_cd = 1.1
	var rpg := get_node_or_null("/root/RPG")
	var dmg := 8.0
	if rpg != null:
		dmg = float(rpg.call("pet_stats")["dmg"])
	if model != null:
		model.call("play", "attack", 0.45)
	if _target.has_method("take_damage"):
		_target.call("take_damage", dmg, self, false)
	if _bark_t <= 0.0:
		_bark_t = 6.0
		var au := get_node_or_null("/root/Audio")
		if au != null:
			au.call("sfx", "bark", global_position, -4.0, 1.3)

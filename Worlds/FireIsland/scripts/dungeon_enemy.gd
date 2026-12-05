extends CharacterBody3D
## Враг данжа: skeleton — скелет-воин, guardian — каменный страж (спит статуей, пока его не разбудят),
## boss — Страж Святилища (удар, сокрушающий удар по земле, таран, который рушит колонны арены).
## Ходит по NavigationRegion3D через NavigationAgent3D, бьёт игрока через dungeon.damage_player().
## Совместим с героями игры: группа "enemies" и take_damage(amount, from, crit).

signal died(enemy: Node)

@export_enum("skeleton", "guardian", "boss") var kind := "skeleton"
@export var title := "Скелет-воин"
@export var max_hp := 60.0
@export var damage := 10.0
@export var speed := 3.4
@export var attack_range := 2.0
@export var aggro_range := 14.0
@export var dormant := false
## Дальность удара мечом игрока по этому врагу (0 — как обычно).
@export var hit_reach := 0.0
## Сообщения босса (вторая фаза и оглушение о колонну).
@export var rage_text := "Страж Святилища в ярости! Его удары стали быстрее."
@export var stun_text := "Страж врезался в колонну и оглушён! Бей!"

var hp := 60.0
var state := "idle"
var _t := 0.0
var _cd := 0.0
var _special_cd := 4.0
var _home := Transform3D.IDENTITY
var _body: Node3D
var _arm: Node3D
var _agent: NavigationAgent3D
var _label: Label3D
var _tele: Node3D
var _repath := 0.0
var _charge_dir := Vector3.ZERO
var _hit_done := false
var _phase2 := false
var _flash := 0.0
var _sink := 0.0
const GRAV := 22.0


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("dungeon_enemy")
	_home = global_transform
	hp = max_hp
	_body = get_node_or_null("Body") as Node3D
	_arm = get_node_or_null("Body/Arm") as Node3D
	_tele = get_node_or_null("Telegraph") as Node3D
	if _tele != null:
		_tele.visible = false
	_agent = get_node_or_null("Agent") as NavigationAgent3D
	if kind != "boss":
		_label = Label3D.new()
		_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label.font_size = 36
		_label.pixel_size = 0.006
		_label.outline_size = 8
		_label.modulate = Color(1.0, 0.45, 0.35)
		_label.position = Vector3(0, 2.6 if kind == "skeleton" else 3.6, 0)
		_label.visible = false
		_label.no_depth_test = true
		add_child(_label)
	state = "sleep" if dormant else "idle"
	_apply_sleep_look()


func _dg() -> Node:
	return get_tree().get_first_node_in_group("volcano_dungeon")


func _player() -> CharacterBody3D:
	var d := _dg()
	return d.call("player") if d != null else null


func _apply_sleep_look() -> void:
	var core := get_node_or_null("Body/Core") as Node3D
	if core != null:
		core.visible = state != "sleep" and state != "dead"


## Пробудить (стражи и босс): статуя оживает.
func activate() -> void:
	if state == "dead":
		return
	state = "wake"
	_t = 0.0
	_apply_sleep_look()


func reset_enemy() -> void:
	global_transform = _home
	velocity = Vector3.ZERO
	hp = max_hp
	_phase2 = false
	visible = true
	_sink = 0.0
	if _body != null:
		_body.position = Vector3.ZERO
		_body.rotation = Vector3.ZERO
	for c in get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", false)
	state = "sleep" if dormant else "idle"
	if _tele != null:
		_tele.visible = false
	if _label != null:
		_label.visible = false
	_apply_sleep_look()


func is_dead() -> bool:
	return state == "dead"


func take_damage(amount: float, _from: Node = null, _crit: bool = false) -> void:
	if state == "dead" or state == "sleep" or state == "wake":
		return
	hp -= amount
	_flash = 0.18
	if state == "idle":
		state = "chase"
	if _label != null:
		_label.visible = true
		var n := int(ceil(clampf(hp / max_hp, 0.0, 1.0) * 8.0))
		_label.text = "■".repeat(n) + "□".repeat(8 - n)
	var d := _dg()
	if kind == "boss" and d != null:
		d.call("boss_hp", maxf(hp, 0.0), max_hp)
		if not _phase2 and hp < max_hp * 0.5 and hp > 0.0:
			_phase2 = true
			speed *= 1.3
			d.call("toast", rage_text, 3.5)
			d.call("shake", 0.5, 1.2)
	if hp <= 0.0:
		_die()


func _die() -> void:
	state = "dead"
	_t = 0.0
	velocity = Vector3.ZERO
	if _tele != null:
		_tele.visible = false
	if _label != null:
		_label.visible = false
	for c in get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", true)
	_apply_sleep_look()
	died.emit(self)


func _physics_process(delta: float) -> void:
	_t += delta
	_cd = maxf(0.0, _cd - delta)
	_special_cd = maxf(0.0, _special_cd - delta)
	_flash = maxf(0.0, _flash - delta)
	if _body != null:
		var s := 1.0 + _flash * 0.6
		_body.scale = Vector3(s, 1.0 / s, s)
	if state == "dead":
		_sink += delta
		if _body != null:
			_body.position.y = -minf(_sink * 1.2, 3.0) if kind != "skeleton" else 0.0
			if kind == "skeleton":
				_body.rotation.x = minf(_sink * 3.0, PI * 0.5)
		if _sink > 2.2:
			visible = false
		return
	if state == "sleep":
		return
	var pl := _player()
	if not is_on_floor():
		velocity.y -= GRAV * delta
	else:
		velocity.y = -0.5
	var to := Vector3.ZERO
	var dist := 1e9
	if pl != null:
		to = pl.global_position - global_position
		dist = Vector2(to.x, to.z).length()
	match state:
		"wake":
			velocity.x = 0.0
			velocity.z = 0.0
			if _body != null:
				_body.position.y = sin(minf(_t / 1.2, 1.0) * PI) * 0.35
			if _t > 1.2:
				state = "chase"
		"idle":
			velocity.x = 0.0
			velocity.z = 0.0
			if pl != null and dist < aggro_range and absf(to.y) < 4.0:
				state = "chase"
		"chase":
			if pl == null:
				state = "idle"
			elif kind != "boss" and (dist > aggro_range * 2.2 or absf(to.y) > 6.0):
				state = "idle"
				global_transform = _home
			elif kind == "boss" and _special_cd <= 0.0 and dist < 9.0 and dist > 2.5:
				_start("slam")
			elif kind == "boss" and _special_cd <= 0.0 and dist >= 9.0:
				_start("charge_wind")
			elif dist < attack_range and _cd <= 0.0:
				_start("windup")
			else:
				_move_to(pl.global_position, speed, delta)
		"windup":
			_stop_and_face(to)
			if _arm != null:
				_arm.rotation.x = lerpf(_arm.rotation.x, -1.9, delta * 8.0)
			if _t > (0.55 if kind == "skeleton" else 0.75):
				_start("strike")
				if pl != null and dist < attack_range + 1.0 and _facing(to) > 0.35:
					_hurt_player(damage)
		"strike":
			_stop_and_face(Vector3.ZERO)
			if _arm != null:
				_arm.rotation.x = lerpf(_arm.rotation.x, 0.9, delta * 18.0)
			if _t > 0.6:
				state = "chase"
				_cd = (1.1 if kind == "skeleton" else 1.4) * (0.75 if _phase2 else 1.0)
		"slam":
			_stop_and_face(to)
			if _tele != null:
				_tele.visible = true
				var k := clampf(_t / 1.1, 0.0, 1.0)
				_tele.scale = Vector3(k, 1.0, k) * 7.5
			if _arm != null:
				_arm.rotation.x = lerpf(_arm.rotation.x, -2.6, delta * 4.0)
			if _body != null:
				_body.position.y = minf(_t, 1.0) * 0.8
			if _t > 1.1:
				if _tele != null:
					_tele.visible = false
				if _body != null:
					_body.position.y = 0.0
				if _arm != null:
					_arm.rotation.x = 1.0
				var d := _dg()
				if d != null:
					d.call("shake", 0.7, 0.6)
				if pl != null and dist < 7.5 and pl.is_on_floor():
					_hurt_player(damage * 1.4)
				state = "recover"
				_t = 0.0
				_special_cd = 5.0 if not _phase2 else 3.5
		"charge_wind":
			_stop_and_face(to)
			if _body != null:
				_body.rotation.x = lerpf(_body.rotation.x, 0.35, delta * 6.0)
			if _t > 0.8:
				_charge_dir = Vector3(to.x, 0, to.z).normalized()
				_hit_done = false
				_start("charge")
		"charge":
			velocity.x = _charge_dir.x * speed * 3.6
			velocity.z = _charge_dir.z * speed * 3.6
			_face(_charge_dir, delta, 30.0)
			if pl != null and not _hit_done and dist < 2.6:
				_hit_done = true
				_hurt_player(damage * 1.2)
			move_and_slide()
			for i in get_slide_collision_count():
				var c := get_slide_collision(i).get_collider()
				var n := c as Node
				while n != null and not n.has_method("break_pillar"):
					n = n.get_parent()
				if n != null and not bool(n.get("broken")):
					n.call("break_pillar")
					state = "stun"
					_t = 0.0
					var d := _dg()
					if d != null:
						d.call("toast", stun_text, 2.5)
					return
			if _t > 1.5 or (is_on_wall() and _t > 0.2):
				state = "recover"
				_t = 0.0
				_special_cd = 4.5 if not _phase2 else 3.0
			return
		"stun":
			velocity.x = 0.0
			velocity.z = 0.0
			if _body != null:
				_body.rotation.z = sin(_t * 9.0) * 0.08
			if _t > 2.6:
				if _body != null:
					_body.rotation = Vector3.ZERO
				state = "chase"
				_special_cd = 3.0
		"recover":
			velocity.x = 0.0
			velocity.z = 0.0
			if _body != null:
				_body.rotation.x = lerpf(_body.rotation.x, 0.0, delta * 6.0)
			if _arm != null:
				_arm.rotation.x = lerpf(_arm.rotation.x, 0.0, delta * 5.0)
			if _t > 0.9:
				state = "chase"
	if state != "charge":
		move_and_slide()


func _start(s: String) -> void:
	state = s
	_t = 0.0


func _hurt_player(amount: float) -> void:
	var d := _dg()
	if d != null:
		d.call("damage_player", amount, self)


func _facing(to: Vector3) -> float:
	var f := global_transform.basis.z
	var t := Vector3(to.x, 0, to.z)
	if t.length() < 0.01:
		return 1.0
	return f.dot(t.normalized())


func _stop_and_face(to: Vector3) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 1.0)
	velocity.z = move_toward(velocity.z, 0.0, 1.0)
	if to != Vector3.ZERO:
		_face(Vector3(to.x, 0, to.z), get_physics_process_delta_time(), 6.0)


func _face(dir: Vector3, delta: float, rate: float) -> void:
	if dir.length() < 0.01:
		return
	var yaw := atan2(dir.x, dir.z)
	rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, delta * rate))


func _move_to(target: Vector3, spd: float, delta: float) -> void:
	var next := target
	if _agent != null and NavigationServer3D.map_get_iteration_id(_agent.get_navigation_map()) > 0:
		_repath -= delta
		if _repath <= 0.0:
			_repath = 0.3
			_agent.target_position = target
		if not _agent.is_navigation_finished():
			next = _agent.get_next_path_position()
	var dir := next - global_position
	dir.y = 0.0
	if dir.length() < 0.05:
		dir = target - global_position
		dir.y = 0.0
	dir = dir.normalized()
	velocity.x = dir.x * spd
	velocity.z = dir.z * spd
	_face(dir, delta, 8.0)
	if _arm != null:
		_arm.rotation.x = sin(_t * 7.0) * 0.35

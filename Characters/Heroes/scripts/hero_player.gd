extends CharacterBody3D
## Игрок-герой от третьего лица (общая часть для всех классов).
## Движение, камера, выносливость, прыжки и приземления, присед, сидение, уклоны, урон, смерть.
## Бой у каждого класса свой — компонент в scripts/combat/ (мечник, паладин, лучник).
##
## Управление (меняется в «Настройки проекта → Список действий», см. hero_input.gd):
##   WASD — движение, Shift — спринт, CapsLock — шаг/бег, Пробел — прыжок, Ctrl — присесть,
##   Alt или C — уклон, ЛКМ — атака/выстрел, ПКМ — щит/прицел/защита, Q — особый приём, F — умение класса,
##   E — взаимодействие (в приседе — подобрать), X — сесть, Z — на колено, G — осмотреть оружие,
##   H — убрать/достать оружие, B — победная поза, колесо — камера, Esc — мышь, Tab — выбор героя.
## Герой берётся из выбора на экране CharacterSelect (или из hero_id, если сцену запустили напрямую).

const StepUp := preload("res://game/rpg/step_up.gd")
const HeroData := preload("res://Characters/Heroes/scripts/hero_data.gd")
const HeroInput := preload("res://Characters/Heroes/scripts/hero_input.gd")
const HeroAnimator := preload("res://Characters/Heroes/scripts/hero_animator.gd")
const HeroFx := preload("res://Characters/Heroes/scripts/hero_fx.gd")
const COMBAT := {
	"swordsman": preload("res://Characters/Heroes/scripts/combat/swordsman_combat.gd"),
	"paladin": preload("res://Characters/Heroes/scripts/combat/paladin_combat.gd"),
	"archer": preload("res://Characters/Heroes/scripts/combat/archer_combat.gd"),
}
const SELECT_SCENE := "res://Characters/Heroes/CharacterSelect.tscn"

signal health_changed(hp: float, max_hp: float)
signal died
signal notice(text: String)

## Какого героя ставить, если выбор не делали: kai, mei, ryujin, hana, ren, yuna.
@export var hero_id := "kai"
## true — брать героя, выбранного на экране выбора.
@export var use_selection := true
@export var mouse_sensitivity := 0.0025
@export var gravity := 22.0
@export var jump_speed := 7.6

var model: Node3D
var anim: HeroAnimator
var combat: Node
var data: Dictionary
var cls := "swordsman"
var hero_height := 1.78
var max_hp := 100.0
var hp := 100.0
var defense := 0.0
var walk_speed := 3.0
var run_speed := 8.0
var jog_speed := 5.8
var damage := 20.0
var attack_range := 2.0
var max_stamina := 100.0
var stamina := 100.0
var turn_rate := 12.0

## free, action, sit, kneel, dead
var state := "free"
var crouching := false
var walking := false
var sheathed := false
var aim_pitch := 0.0

var _yaw := 0.0
var _pitch := -0.25
var _zoom := 4.2
var _act := {}
var _air_t := 0.0
var _min_vy := 0.0
var _jump_t := -1.0
var _iframe := 0.0
var _stam_delay := 0.0
var _shake := 0.0
var _hitstop := 0.0
var _sprinting := false
var _last_action_end := {}
var _move_dir := Vector3.ZERO
var _prev_vel := Vector3.ZERO
var _pt: Node3D
var _pt_off := Vector2.ZERO
var _pt_vel := Vector2.ZERO
var _spine: Node3D
var _hips: Node3D
var _capsule: CapsuleShape3D
var _cap_node: CollisionShape3D
var _stand_height := 1.75

@onready var pivot: Node3D = $CameraPivot
@onready var arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var cam: Camera3D = $CameraPivot/SpringArm3D/Camera3D


func _ready() -> void:
	HeroInput.ensure()
	var id := HeroData.selected() if (use_selection and Engine.has_meta("selected_hero")) else hero_id
	if not HeroData.HEROES.has(id):
		id = "kai"
	hero_id = id
	data = HeroData.class_of(id)
	cls = String(HeroData.HEROES[id]["cls"])
	max_hp = float(data["hp"])
	hp = max_hp
	defense = float(data["defense"])
	walk_speed = float(data["walk"])
	run_speed = float(data["run"])
	jog_speed = run_speed * 0.72
	damage = float(data["damage"])
	attack_range = float(data["attack_range"])
	match cls:
		"paladin":
			turn_rate = 7.0
			jump_speed = 6.9
			max_stamina = 120.0
		"swordsman":
			turn_rate = 15.0
		_:
			turn_rate = 12.0
	stamina = max_stamina
	var ps := load(HeroData.scene_path(id)) as PackedScene
	model = ps.instantiate()
	model.set("start_animation", &"")
	add_child(model)
	anim = HeroAnimator.new()
	model.add_child(anim)
	anim.setup(model)
	hero_height = float(HeroData.HEROES[id]["height"])
	pivot.position.y = hero_height * 0.9
	_yaw = rotation.y
	rotation.y = 0.0
	model.rotation.y = _yaw + PI
	_pt = model.call("bone", "Ponytail")
	_spine = model.call("bone", "Spine")
	_hips = model.call("bone", "Hips")
	_cap_node = $Capsule
	_capsule = (_cap_node.shape as CapsuleShape3D).duplicate()
	_cap_node.shape = _capsule
	_stand_height = _capsule.height
	add_to_group("player")
	arm.add_excluded_object(get_rid())
	cam.make_current()
	combat = COMBAT[cls].new()
	combat.name = "Combat"
	add_child(combat)
	combat.call("setup", self)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	health_changed.emit(hp, max_hp)


# ---------------------------------------------------------------- ввод

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k: float = 0.55 if combat.call("camera_mode") == "aim" else 1.0
		_yaw -= e.relative.x * mouse_sensitivity * k
		_pitch = clampf(_pitch - e.relative.y * mouse_sensitivity * k * (-1.0 if get_meta("invert_y", false) else 1.0), -1.25, 0.75)
		return
	if e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = maxf(1.6, _zoom - 0.35)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = minf(9.0, _zoom + 0.35)
	if e.is_action_pressed("free_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if e.is_action_pressed("hero_select"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().change_scene_to_file(SELECT_SCENE)
		return
	if state == "dead":
		return
	if e.is_action_pressed("attack"):
		if sheathed:
			_toggle_sheathe()
		else:
			combat.call("primary", true)
	elif e.is_action_released("attack"):
		combat.call("primary", false)
	elif e.is_action_pressed("aim_block"):
		if not sheathed:
			combat.call("secondary", true)
	elif e.is_action_released("aim_block"):
		combat.call("secondary", false)
	elif e.is_action_pressed("special") and not sheathed:
		combat.call("special")
	elif e.is_action_pressed("ability") and not sheathed:
		combat.call("ability")
	elif e.is_action_pressed("dodge"):
		dodge()
	elif e.is_action_pressed("jump"):
		_try_jump()
	elif e.is_action_pressed("crouch"):
		if state == "free" and is_on_floor():
			_set_crouch(not crouching)
	elif e.is_action_pressed("walk_toggle"):
		walking = not walking
	elif e.is_action_pressed("sit"):
		_toggle_rest("sit")
	elif e.is_action_pressed("kneel"):
		_toggle_rest("kneel")
	elif e.is_action_pressed("interact"):
		if state == "free" and is_on_floor():
			act(&"pickup" if crouching else &"interact", {"face": false})
	elif e.is_action_pressed("inspect"):
		if state == "free" and is_on_floor() and not sheathed:
			act(&"inspect", {"face": false, "move": 0.0})
	elif e.is_action_pressed("sheathe"):
		_toggle_sheathe()
	elif e.is_action_pressed("victory"):
		if state == "free" and is_on_floor():
			act(&"victory", {"face": false})


# ---------------------------------------------------------------- основной цикл

func _physics_process(dt: float) -> void:
	if state == "dead":
		velocity.x = move_toward(velocity.x, 0, 20 * dt)
		velocity.z = move_toward(velocity.z, 0, 20 * dt)
		velocity.y -= gravity * dt
		move_and_slide()
		return
	_iframe = maxf(0.0, _iframe - dt)
	var inp := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Basis(Vector3.UP, _yaw) * Vector3(inp.x, 0, inp.y)
	dir.y = 0
	if dir.length() > 1.0:
		dir = dir.normalized()
	_move_dir = dir
	var on_floor := is_on_floor()
	var strafing: bool = combat.call("strafing")

	# Сидя / на колене: любое движение — встать.
	if state == "sit" or state == "kneel":
		if dir.length() > 0.3:
			_toggle_rest(state)
		dir = Vector3.ZERO

	# Скорость.
	var spd := 0.0
	_sprinting = false
	if state == "free":
		if crouching:
			spd = walk_speed * 0.62
		elif strafing:
			spd = walk_speed * float(combat.call("move_factor"))
		elif Input.is_action_pressed("sprint") and dir.length() > 0.2 and stamina > 1.0 and on_floor:
			spd = run_speed
			_sprinting = true
			use_stamina(14.0 * dt, 0.6)
		elif walking:
			spd = walk_speed
		else:
			spd = jog_speed
	elif state == "action":
		spd = walk_speed * float(_act.get("move", 0.0))
	var target := dir * spd
	var acc := (16.0 if cls != "paladin" else 10.0) if on_floor else 3.0
	if state == "action" and _act.has("lunge"):
		var l: Array = _act["lunge"]
		var t: float = _act["t"]
		if t >= l[0] and t <= l[1]:
			var k: float = 1.0 - (t - l[0]) / maxf(0.01, l[1] - l[0])
			target = forward() * float(l[2]) * (0.35 + 0.65 * k)
			acc = 60.0
	if state == "action" and _act.get("dodge", false):
		var dv: Vector3 = _act["dvel"]
		var tt: float = _act["t"] / float(_act["len"])
		target = dv * pow(maxf(0.0, 1.0 - tt / 0.75), 2.0)
		acc = 80.0
	velocity.x = move_toward(velocity.x, target.x, acc * maxf(spd, 4.0) * dt)
	velocity.z = move_toward(velocity.z, target.z, acc * maxf(spd, 4.0) * dt)

	# Прыжок с подготовкой (тело сначала приседает).
	if _jump_t >= 0.0:
		_jump_t += dt
		if _jump_t >= 0.07:
			velocity.y = jump_speed
			_jump_t = -1.0
			_air_t = 0.01
			on_floor = false
	if not on_floor:
		_air_t += dt
		velocity.y -= gravity * dt
		_min_vy = minf(_min_vy, velocity.y)
	var pre_v := velocity
	move_and_slide()
	# невысокие уступы на тропах и стыки настила мостов — перешагиваем, а не упираемся
	if on_floor and pre_v.y <= 0.1:
		StepUp.try(self, pre_v, dt)
	var landed := is_on_floor() and _air_t > 0.0
	if landed:
		_on_land(-_min_vy)
		_air_t = 0.0
		_min_vy = 0.0

	# Поворот модели.
	var face_dir := dir
	var rate := turn_rate
	if strafing or (state == "action" and _act.get("face", false)):
		face_dir = Basis(Vector3.UP, _yaw + float(combat.call("yaw_offset"))) * Vector3(0, 0, -1)
		rate = 18.0
	elif state == "action" or state == "sit" or state == "kneel":
		face_dir = Vector3.ZERO
	if face_dir.length() > 0.1:
		var want := atan2(face_dir.x, face_dir.z)
		model.rotation.y = lerp_angle(model.rotation.y, want, minf(1.0, rate * dt))

	if state == "action":
		_update_action(dt)
	combat.call("update", dt)
	_update_stamina(dt)
	_update_anim_state(dt, strafing)
	if global_position.y < -200.0:
		hp = 0.0
		die()


func _process(dt: float) -> void:
	_update_camera(dt)
	if model == null:
		return
	var adt := dt
	if _hitstop > 0.0:
		_hitstop -= dt
		adt = dt * 0.08
	anim.step(adt)
	_post_pose(dt)


## После анимации: корпус следует за прицелом, волосы — вторичное движение по инерции.
func _post_pose(dt: float) -> void:
	if _spine and absf(aim_pitch) > 0.001:
		var axis: Vector3 = (_hips.global_basis.inverse() * model.global_basis.x).normalized()
		_spine.basis = Basis(axis, -aim_pitch) * _spine.basis
	if _pt:
		var v := velocity
		var a := (v - _prev_vel) / maxf(dt, 0.001)
		_prev_vel = v
		var la: Vector3 = model.global_basis.inverse() * a
		var target := Vector2(clampf(-la.z * 0.03 + v.y * 0.02, -0.7, 0.7), clampf(la.x * 0.03, -0.6, 0.6))
		_pt_vel += (target - _pt_off) * 60.0 * dt
		_pt_vel *= exp(-7.0 * dt)
		_pt_off += _pt_vel * dt
		_pt.rotation.x += _pt_off.x
		_pt.rotation.z += _pt_off.y


func _update_camera(dt: float) -> void:
	pivot.rotation = Vector3(_pitch, _yaw, 0)
	var mode: String = combat.call("camera_mode")
	var z := _zoom
	var hoff := 0.0
	var fov := float(get_meta("base_fov", 65.0))
	match mode:
		"aim":
			z = 1.7
			hoff = 0.62
			fov = 50.0
		"guard":
			z = minf(_zoom, 3.6)
			hoff = 0.25
	if crouching:
		pivot.position.y = lerpf(pivot.position.y, hero_height * 0.62, 8.0 * dt)
	else:
		pivot.position.y = lerpf(pivot.position.y, hero_height * 0.9, 8.0 * dt)
	arm.spring_length = lerpf(arm.spring_length, z, 10.0 * dt)
	cam.fov = lerpf(cam.fov, fov, 10.0 * dt)
	_shake = maxf(0.0, _shake - dt * 2.2)
	var sh := _shake * _shake
	cam.h_offset = lerpf(cam.h_offset, hoff, 10.0 * dt) + randf_range(-1, 1) * 0.12 * sh
	cam.v_offset = randf_range(-1, 1) * 0.1 * sh


## Точка, на которую смотрит центр экрана (для стрел и прицела).
func aim_point(max_dist: float = 300.0) -> Vector3:
	var from := cam.global_position
	var dir := -cam.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * max_dist)
	q.exclude = [get_rid()]
	q.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else from + dir * max_dist


# ---------------------------------------------------------------- анимационные состояния

func _update_anim_state(dt: float, strafing: bool) -> void:
	if state == "action" or state == "sit" or state == "kneel" or state == "dead":
		return
	if _jump_t >= 0.0:
		return
	if not is_on_floor():
		if _air_t > 0.12 and (anim.current() != &"jump" or velocity.y < -0.5):
			anim.travel(&"fall")
		return
	var hv := Vector3(velocity.x, 0, velocity.z)
	var v := hv.length()
	var cur := anim.current()
	if cur in [&"land_soft", &"stop"] and _state_time_left() > 0.05 and v < 0.5:
		return
	if crouching:
		anim.travel(&"crouch")
		anim.set_crouch(clampf(v / (walk_speed * 0.62), 0.0, 1.0), clampf(v / (walk_speed * 0.62), 0.8, 1.3) if v > 0.2 else 1.0)
		return
	# Резкая остановка после бега.
	if cur == &"loco" and v < 1.0 and _move_dir.length() < 0.1 and _last_speed > jog_speed * 0.85:
		_last_speed = 0.0
		anim.travel(&"stop")
		return
	_last_speed = lerpf(_last_speed, v, 10.0 * dt)
	var m := 0.0
	var nominal := walk_speed
	if v <= walk_speed:
		m = v / walk_speed
	elif v <= jog_speed:
		m = 1.0 + (v - walk_speed) / (jog_speed - walk_speed)
		nominal = lerpf(walk_speed, jog_speed, m - 1.0)
	else:
		m = 2.0 + (v - jog_speed) / maxf(0.1, run_speed - jog_speed)
		nominal = lerpf(jog_speed, run_speed, m - 2.0)
	var blend := Vector2(0, m)
	if v > 0.15:
		var local: Vector3 = model.global_basis.inverse() * hv
		var d := Vector2(-local.x, local.z).normalized()
		if not strafing:
			d = Vector2(0, 1)
		blend = d * minf(m, 2.0 if d.y < 0.9 else 3.0)
	var ts := clampf(v / nominal, 0.75, 1.3) if v > 0.2 else 1.0
	anim.travel(&"loco")
	anim.set_loco(blend, ts)


var _last_speed := 0.0


func _state_time_left() -> float:
	var pb := anim.playback
	return pb.get_current_length() - pb.get_current_play_position()


func _on_land(impact: float) -> void:
	if bool(combat.call("on_land", impact)):
		return
	if state == "action" and _act.get("air", false):
		end_action()
	if state != "free":
		return
	if impact > 16.0:
		act(&"land_high", {"face": false})
		shake(0.7)
		HeroFx.sound(self, global_position, "boom", -6.0)
	elif impact > 10.5:
		act(&"land_heavy", {"face": false, "len": 0.42})
		shake(0.35)
	elif impact > 3.0:
		anim.travel(&"land_soft", true)


func _try_jump() -> void:
	if state == "sit" or state == "kneel":
		_toggle_rest(state)
		return
	if state != "free" or not is_on_floor() or _jump_t >= 0.0:
		return
	if crouching:
		_set_crouch(false)
		return
	_jump_t = 0.0
	anim.travel(&"jump", true)


func _set_crouch(on: bool) -> void:
	if not on and crouching:
		# Можно ли встать (нет потолка)?
		var q := PhysicsShapeQueryParameters3D.new()
		var cs := CapsuleShape3D.new()
		cs.radius = _capsule.radius * 0.9
		cs.height = _stand_height
		q.shape = cs
		q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, _stand_height * 0.5 + 0.05, 0))
		q.exclude = [get_rid()]
		if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			return
	crouching = on
	_capsule.height = _stand_height * (0.62 if on else 1.0)
	_cap_node.position.y = _capsule.height * 0.5


func _toggle_rest(kind: String) -> void:
	if state == kind:
		state = "action"
		act(&"get_up" if kind == "sit" else &"kneel_up", {"face": false})
		return
	if state != "free" or not is_on_floor() or Vector3(velocity.x, 0, velocity.z).length() > 1.0:
		return
	if crouching:
		_set_crouch(false)
	var into := &"sit_down" if kind == "sit" else &"kneel_down"
	var hold := &"sit_idle" if kind == "sit" else &"kneel"
	act(into, {"face": false, "on_end": func() -> void:
		state = kind
		anim.travel(hold)})


func _toggle_sheathe() -> void:
	if state != "free" or not is_on_floor():
		return
	var a := &"draw" if sheathed else &"sheathe"
	var L := anim.length(a)
	act(a, {"face": false, "move": 0.4, "events": [[L * 0.45, func() -> void:
		sheathed = not sheathed
		_set_weapons_visible(not sheathed)]]})


func _set_weapons_visible(v: bool) -> void:
	for b in ["WeaponR", "WeaponL"]:
		var n: Node3D = model.call("bone", b)
		if n:
			n.visible = v


# ---------------------------------------------------------------- действия

## Запустить действие (атака, уклон, реакция…). o: events [[время, Callable]], lunge [t0, t1, скорость],
## move (доля скорости ходьбы), face (развернуться к камере), len, on_end, air, dodge, dvel, cancel_from.
func act(n: StringName, o: Dictionary = {}) -> float:
	if not anim.has(n):
		return 0.0
	var L := float(o.get("len", anim.length(n)))
	_act = o.duplicate()
	_act["name"] = n
	_act["t"] = 0.0
	_act["len"] = L
	_act["fired"] = 0
	if not _act.has("face"):
		_act["face"] = true
	var ev: Array = _act.get("events", [])
	ev.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	_act["events"] = ev
	state = "action"
	anim.travel(n, true)
	return L


func _update_action(dt: float) -> void:
	_act["t"] = float(_act["t"]) + dt
	var t: float = _act["t"]
	var ev: Array = _act["events"]
	while int(_act["fired"]) < ev.size() and t >= float(ev[int(_act["fired"])][0]):
		var c: Callable = ev[int(_act["fired"])][1]
		_act["fired"] = int(_act["fired"]) + 1
		c.call()
		if state != "action":
			return
	if t >= float(_act["len"]):
		end_action()


func end_action() -> void:
	var cb: Callable = _act.get("on_end", Callable())
	_last_action_end = {"name": _act.get("name", &""), "time": Time.get_ticks_msec() / 1000.0}
	_act = {}
	state = "free"
	if cb.is_valid():
		cb.call()
	if state == "free":
		anim.travel(&"crouch" if crouching else &"loco")


func action_name() -> StringName:
	return _act.get("name", &"") if state == "action" else &""


func action_time() -> float:
	return float(_act.get("t", 0.0))


func action_len() -> float:
	return float(_act.get("len", 0.0))


## Сколько секунд назад закончилось действие с этим именем (большое число — давно/никогда).
func since_action(n: StringName) -> float:
	if _last_action_end.get("name", &"") != n:
		return 999.0
	return Time.get_ticks_msec() / 1000.0 - float(_last_action_end["time"])


func can_act() -> bool:
	return state == "free" and _jump_t < 0.0


func forward() -> Vector3:
	return Basis(Vector3.UP, model.rotation.y) * Vector3(0, 0, 1)


## Направление камеры по горизонтали.
func cam_forward() -> Vector3:
	return Basis(Vector3.UP, _yaw) * Vector3(0, 0, -1)


func face_camera_now() -> void:
	var f := cam_forward()
	model.rotation.y = atan2(f.x, f.z)


func dodge() -> void:
	if state == "action" and not _act.get("cancel_dodge", false):
		return
	if state != "free" and state != "action":
		return
	if not is_on_floor() or not bool(combat.call("can_dodge")):
		return
	var cost := 22.0 if cls == "paladin" else 16.0
	if stamina < cost:
		notice.emit("Мало выносливости")
		return
	if crouching:
		_set_crouch(false)
	combat.call("cancel")
	use_stamina(cost)
	var dir := _move_dir
	var n := &"dodge_b"
	var dist := {"swordsman": 4.4, "archer": 3.8, "paladin": 2.6}[cls] as float
	if dir.length() < 0.2:
		dir = -forward()
	else:
		dir = dir.normalized()
		var local: Vector3 = model.global_basis.inverse() * dir
		if combat.call("strafing"):
			if absf(local.x) > absf(local.z):
				n = &"dodge_l" if local.x > 0 else &"dodge_r"
			else:
				n = &"dodge_f" if local.z > 0 else &"dodge_b"
		else:
			model.rotation.y = atan2(dir.x, dir.z)
			n = &"dodge_f"
	var L := anim.length(n)
	act(n, {"face": false, "dodge": true, "dvel": dir * dist * 3.0 / (L * 0.75), "len": L * 0.82})
	_iframe = L * (0.55 if cls != "paladin" else 0.35)
	HeroFx.sound(self, global_position + Vector3.UP, "whoosh", -8.0)


# ---------------------------------------------------------------- бой: общие помощники

## Удар ближнего боя: всё из группы "enemies" в радиусе range и секторе arc (градусы) перед героем.
## o: crit (шанс 0..1), stagger (bool), push (сила), heavy (bool), center_up.
func melee(rng: float, arc: float, dmg: float, o: Dictionary = {}) -> int:
	var fwd := forward()
	var q := PhysicsShapeQueryParameters3D.new()
	var sp := SphereShape3D.new()
	sp.radius = rng if arc >= 300.0 else rng * 0.62
	q.shape = sp
	var c := global_position + Vector3(0, hero_height * 0.55, 0) + (Vector3.ZERO if arc >= 300.0 else fwd * rng * 0.5)
	q.transform = Transform3D(Basis.IDENTITY, c)
	q.exclude = [get_rid()]
	q.collision_mask = 1
	var hits := get_world_3d().direct_space_state.intersect_shape(q, 32)
	var done := {}
	var count := 0
	for h in hits:
		var n: Node = h["collider"]
		while n != null and not n.is_in_group("enemies"):
			n = n.get_parent()
		if n == null or done.has(n) or not (n is Node3D):
			continue
		done[n] = true
		var d: Vector3 = (n as Node3D).global_position - global_position
		d.y = 0
		if arc < 300.0 and d.length() > 0.6 and fwd.dot(d.normalized()) < cos(deg_to_rad(arc * 0.5)):
			continue
		var crit := randf() < float(o.get("crit", 0.0))
		var amount := dmg * (1.8 if crit else 1.0)
		if n.has_method("take_damage"):
			n.call("take_damage", amount, self, crit)
		if o.get("stagger", false) and n.has_method("stagger"):
			n.call("stagger", d.normalized() * float(o.get("push", 3.0)))
		var hp_pos := (n as Node3D).global_position + Vector3(0, 1.2, 0)
		HeroFx.sparks(self, hp_pos.lerp(global_position + Vector3(0, 1.2, 0), 0.3), Color(1.0, 0.85, 0.55) if not crit else Color(1, 0.35, 0.2), 14 if not crit else 30, 4.0)
		HeroFx.sound(self, hp_pos, "thud", 0.0 if not crit else 3.0)
		count += 1
		if crit:
			o["was_crit"] = true
	if count > 0:
		_hitstop = 0.09 if o.get("was_crit", false) else (0.07 if o.get("heavy", false) else 0.045)
		shake(0.35 if o.get("heavy", false) else 0.18)
	return count


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func use_stamina(amount: float, delay: float = 0.9) -> void:
	stamina = maxf(0.0, stamina - amount)
	_stam_delay = delay


func _update_stamina(dt: float) -> void:
	if _stam_delay > 0.0:
		_stam_delay -= dt
		return
	var rate := 26.0 if not bool(combat.call("guarding")) else 8.0
	stamina = minf(max_stamina, stamina + rate * dt)


# ---------------------------------------------------------------- урон

## Получить урон. from — кто ударил (для проверки щита и направления), heavy — тяжёлая атака.
func take_damage(amount: float, from: Node = null, heavy: bool = false) -> void:
	if state == "dead":
		return
	if _iframe > 0.0:
		HeroFx.popup(self, global_position + Vector3(0, hero_height + 0.2, 0), "Уклон!", Color(0.6, 0.9, 1.0), 48)
		return
	var res: Dictionary = combat.call("guard", amount, from, heavy)
	var dmg := amount * float(res.get("factor", 1.0)) * (1.0 - defense)
	hp = maxf(0.0, hp - dmg)
	health_changed.emit(hp, max_hp)
	if hp <= 0.0:
		die()
		return
	if res.get("blocked", false) or res.get("broken", false):
		return
	shake(0.45 if heavy else 0.25)
	HeroFx.sound(self, global_position + Vector3.UP, "thud", 2.0)
	if state == "sit" or state == "kneel":
		state = "free"
	if heavy and dmg > max_hp * 0.12:
		combat.call("cancel")
		if crouching:
			_set_crouch(false)
		if cls == "paladin":
			act(&"stagger", {"face": false})
		else:
			var push := Vector3.ZERO
			if from is Node3D:
				push = (global_position - (from as Node3D).global_position)
				push.y = 0
				push = push.normalized() * 5.0
			velocity += push
			act(&"knockdown", {"face": false, "on_end": func() -> void: act(&"knock_up", {"face": false})})
	elif dmg > max_hp * 0.08 and state == "free":
		act(&"stagger", {"face": false, "len": 0.55})
	else:
		anim.upper_shot(&"hit")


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
	notice.emit("Герой пал… Перезапуск")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await get_tree().create_timer(3.0).timeout
	get_tree().reload_current_scene()

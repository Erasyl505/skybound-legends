extends StaticBody3D
## Боевое чучело — тренировочный противник, который сам атакует героя (для проверки щита, парирования и уклонов).
## Поворачивается к герою и бьёт дубиной по кругу. Перед ударом подсвечивается:
##   жёлтый — обычный удар, оранжевый — тяжёлый, фиолетовый — сокрушающий (пробивает щит).
## Удар щитом или тяжёлый удар оглушают чучело и прерывают его атаку.

const HeroFx := preload("res://Characters/Heroes/scripts/hero_fx.gd")
const PATTERN := ["light", "light", "heavy", "light", "crush"]
const DMG := {"light": 14.0, "heavy": 30.0, "crush": 50.0}
const GLOW := {"light": Color(1.0, 0.85, 0.2), "heavy": Color(1.0, 0.45, 0.1), "crush": Color(0.75, 0.3, 1.0)}

@export var max_hp := 400.0
@export var reach := 3.0
@export var cooldown := 1.5

var hp := 400.0
var _turret: Node3D
var _arm: Node3D
var _club_mat: StandardMaterial3D
var _body_mat: StandardMaterial3D
var _light: OmniLight3D
var _state := "idle"
var _t := 0.0
var _i := 0
var _kind := "light"
var _flash := 0.0
var _regen := 0.0
var _hp_label: Label3D


func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.9
	cs.shape = cap
	cs.position.y = 0.95
	add_child(cs)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.36, 0.25, 0.16)
	wood.roughness = 0.9
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.35
	bm.bottom_radius = 0.45
	bm.height = 0.25
	base.mesh = bm
	base.position.y = 0.12
	base.material_override = wood
	add_child(base)
	var post := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.07
	pm.bottom_radius = 0.09
	pm.height = 1.9
	post.mesh = pm
	post.position.y = 1.0
	post.material_override = wood
	add_child(post)
	_turret = Node3D.new()
	add_child(_turret)
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = Color(0.7, 0.58, 0.32)
	_body_mat.roughness = 1.0
	var body := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.33
	cm.height = 1.0
	body.mesh = cm
	body.position.y = 1.25
	body.material_override = _body_mat
	_turret.add_child(body)
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.4
	head.mesh = sm
	head.position.y = 1.95
	head.material_override = _body_mat
	_turret.add_child(head)
	# Нарисованные «глаза» спереди (+Z), чтобы было видно, куда смотрит чучело.
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(0.1, 0.08, 0.06)
	for s in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.03
		em.height = 0.06
		e.mesh = em
		e.position = Vector3(0.07 * s, 1.98, 0.18)
		e.material_override = eye_mat
		_turret.add_child(e)
	_arm = Node3D.new()
	_arm.position.y = 1.4
	_turret.add_child(_arm)
	var beam := MeshInstance3D.new()
	var beam_m := CylinderMesh.new()
	beam_m.top_radius = 0.05
	beam_m.bottom_radius = 0.05
	beam_m.height = 1.6
	beam.mesh = beam_m
	beam.rotation_degrees.z = 90
	beam.position.x = -0.8
	beam.material_override = wood
	_arm.add_child(beam)
	_club_mat = StandardMaterial3D.new()
	_club_mat.albedo_color = Color(0.3, 0.22, 0.15)
	_club_mat.emission_enabled = true
	_club_mat.emission = Color.BLACK
	var club := MeshInstance3D.new()
	var club_m := CylinderMesh.new()
	club_m.top_radius = 0.12
	club_m.bottom_radius = 0.07
	club_m.height = 0.7
	club.mesh = club_m
	club.position = Vector3(-1.55, -0.1, 0)
	club.material_override = _club_mat
	_arm.add_child(club)
	_light = OmniLight3D.new()
	_light.position = Vector3(-1.55, 0, 0)
	_light.light_energy = 0.0
	_light.omni_range = 3.0
	_arm.add_child(_light)
	_hp_label = Label3D.new()
	_hp_label.position.y = 2.45
	_hp_label.font_size = 40
	_hp_label.outline_size = 10
	_hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_label.pixel_size = 0.004
	add_child(_hp_label)
	_set_arm_angle(60.0)
	_update_label()
	_snap_to_ground.call_deferred()


func _snap_to_ground() -> void:
	await get_tree().physics_frame
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 6.0, global_position + Vector3.DOWN * 30.0)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		global_position = hit["position"]


## Угол руки: 0 — дубина прямо перед чучелом, + — отведена вправо (замах), − — ушла влево (после удара).
func _set_arm_angle(deg: float) -> void:
	_arm.rotation_degrees.y = 90.0 + deg


func _player() -> Node3D:
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] if ps.size() > 0 else null


func _physics_process(dt: float) -> void:
	_t += dt
	var pl := _player()
	var near := false
	if pl:
		var d := pl.global_position - global_position
		d.y = 0
		near = d.length() < reach + 1.5 and pl.get("state") != "dead"
		if _state in ["idle", "wind"] and d.length() > 0.1:
			var want := atan2(d.x, d.z)
			_turret.rotation.y = lerp_angle(_turret.rotation.y, want, minf(1.0, (5.0 if _state == "idle" else 2.5) * dt))
	match _state:
		"idle":
			_set_arm_angle(lerpf(_arm.rotation_degrees.y - 90.0, 60.0, minf(1.0, 4.0 * dt)))
			if near and _t > cooldown:
				_kind = PATTERN[_i % PATTERN.size()]
				_i += 1
				_state = "wind"
				_t = 0.0
		"wind":
			var wt := 0.75 if _kind == "light" else 1.05
			_set_arm_angle(lerpf(60.0, 140.0, minf(1.0, _t / wt)))
			var g: Color = GLOW[_kind]
			var pulse := 0.5 + 0.5 * sin(_t * 18.0)
			_club_mat.emission = g * (0.8 + pulse * 1.0)
			_light.light_color = g
			_light.light_energy = 0.4 + pulse * 0.6
			if _t >= wt:
				_state = "strike"
				_t = 0.0
				HeroFx.sound(self, global_position + Vector3.UP * 1.4, "whoosh", 2.0)
		"strike":
			var st := 0.22
			_set_arm_angle(lerpf(140.0, -80.0, minf(1.0, _t / st)))
			if _t >= st * 0.55 and _t - dt < st * 0.55:
				_do_hit(pl)
			if _t >= st:
				_state = "recover"
				_t = 0.0
				_club_mat.emission = Color.BLACK
				_light.light_energy = 0.0
		"recover":
			if _t > 0.6:
				_state = "idle"
				_t = 0.0
		"stun":
			_turret.rotation_degrees.z = sin(_t * 14.0) * 10.0 * maxf(0.0, 1.0 - _t / 1.8)
			if _t > 1.8:
				_turret.rotation_degrees.z = 0.0
				_state = "idle"
				_t = 0.0


func _do_hit(pl: Node3D) -> void:
	if pl == null:
		return
	var d := pl.global_position - global_position
	d.y = 0
	if d.length() > reach + 0.4:
		return
	var fwd := Basis(Vector3.UP, _turret.rotation.y) * Vector3(0, 0, 1)
	if d.length() > 0.5 and fwd.dot(d.normalized()) < cos(deg_to_rad(75.0)):
		return
	pl.call("take_damage", DMG[_kind], self, _kind != "light")


func take_damage(amount: float, _from: Node = null, crit: bool = false) -> void:
	hp = maxf(0.0, hp - amount)
	_flash = 0.15
	_regen = 3.0
	HeroFx.popup(self, global_position + Vector3(randf_range(-0.2, 0.2), 2.2, 0), str(int(round(amount))) + ("!" if crit else ""),
		Color(1, 0.3, 0.2) if crit else Color(1, 0.85, 0.3), 88 if crit else 64)
	if hp <= 0.0:
		HeroFx.popup(self, global_position + Vector3(0, 2.7, 0), "Повержен!", Color(1, 1, 1), 72)
		HeroFx.sparks(self, global_position + Vector3.UP * 1.2, Color(0.9, 0.75, 0.4), 40, 5.0)
		hp = max_hp
		stagger(Vector3.ZERO)
	_update_label()


## Оглушение: прерывает атаку.
func stagger(_push: Vector3 = Vector3.ZERO) -> void:
	if _state == "wind" or _state == "strike":
		HeroFx.popup(self, global_position + Vector3(0, 2.6, 0), "Оглушён", Color(0.7, 0.9, 1.0), 48)
	_state = "stun"
	_t = 0.0
	_club_mat.emission = Color.BLACK
	_light.light_energy = 0.0


func _process(dt: float) -> void:
	_flash = maxf(0.0, _flash - dt)
	_body_mat.albedo_color = Color(1, 0.4, 0.35) if _flash > 0.0 else Color(0.7, 0.58, 0.32)
	if _regen > 0.0:
		_regen -= dt
		if _regen <= 0.0:
			hp = max_hp
			_update_label()


func _update_label() -> void:
	_hp_label.text = "Боевое чучело  %d / %d" % [int(hp), int(max_hp)]

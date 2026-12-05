extends Node3D
## Стрела лучника — настоящий снаряд: летит по дуге (луч-проверка столкновений каждый кадр),
## наносит урон объектам из группы "enemies", втыкается в поверхности.
## launch(..., o): speed — скорость, target — точка прицела (добавляется поправка на падение),
## pierce — сколько врагов пробивает насквозь, glow — цвет свечения, crit — критический урон.

const GRAVITY := 9.0
const LIFE := 5.0
const HeroFx := preload("res://Characters/Heroes/scripts/hero_fx.gd")

var vel := Vector3.ZERO
var dmg := 20.0
var shooter: Node
var pierce := 0
var crit := false
var _t := 0.0
var _stuck := false
var _hit := {}


func launch(from: Vector3, dir: Vector3, damage: float, who: Node, o: Dictionary = {}) -> void:
	global_position = from
	var speed := float(o.get("speed", 42.0))
	vel = dir.normalized() * speed
	if o.has("target"):
		# Поправка на падение: стрела приходит в точку прицела.
		var dist := from.distance_to(o["target"])
		var t := dist / speed
		vel.y += 0.5 * GRAVITY * t
	dmg = damage
	shooter = who
	pierce = int(o.get("pierce", 0))
	crit = bool(o.get("crit", false))
	_build(o.get("glow", Color(0, 0, 0, 0)))
	_orient()


func _build(glow: Color) -> void:
	var shaft := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.006
	cm.bottom_radius = 0.006
	cm.height = 0.72
	shaft.mesh = cm
	shaft.rotation_degrees.x = 90
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.32, 0.2)
	shaft.material_override = wood
	add_child(shaft)
	var tip := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.03, 0.07, 0.006)
	tip.mesh = pm
	tip.position = Vector3(0, 0, -0.39)
	tip.rotation_degrees.x = -90
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.75, 0.78, 0.82)
	steel.metallic = 0.9
	steel.roughness = 0.3
	tip.material_override = steel
	add_child(tip)
	var fl := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.002, 0.03, 0.1)
	fl.mesh = bm
	fl.position = Vector3(0, 0, 0.3)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.85, 0.85, 0.8)
	fl.material_override = fm
	add_child(fl)
	var fl2 := fl.duplicate()
	fl2.rotation_degrees.z = 90
	add_child(fl2)
	if glow.a > 0.0:
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.albedo_color = glow
		gm.emission_enabled = true
		gm.emission = glow
		gm.emission_energy_multiplier = 4.0
		tip.material_override = gm
		var l := OmniLight3D.new()
		l.light_color = glow
		l.light_energy = 2.0
		l.omni_range = 2.0
		add_child(l)
		var tr := CPUParticles3D.new()
		tr.amount = 40
		tr.lifetime = 0.35
		tr.local_coords = false
		tr.gravity = Vector3.ZERO
		tr.initial_velocity_max = 0.3
		var sm := SphereMesh.new()
		sm.radius = 0.02
		sm.height = 0.04
		sm.material = gm
		tr.mesh = sm
		tr.scale_amount_curve = null
		add_child(tr)


func _orient() -> void:
	if vel.length() > 0.01:
		look_at(global_position + vel, Vector3.UP if absf(vel.normalized().y) < 0.99 else Vector3.FORWARD)


func _physics_process(dt: float) -> void:
	_t += dt
	if _t > LIFE:
		queue_free()
		return
	if _stuck:
		return
	vel.y -= GRAVITY * dt
	var from := global_position
	var to := from + vel * dt
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var ex: Array[RID] = []
	if shooter is CollisionObject3D:
		ex.append((shooter as CollisionObject3D).get_rid())
	for n in _hit:
		if n is CollisionObject3D and is_instance_valid(n):
			ex.append((n as CollisionObject3D).get_rid())
	q.exclude = ex
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		global_position = to
		_orient()
		return
	global_position = hit["position"]
	var c: Object = hit["collider"]
	var n: Node = c as Node
	while n != null and not n.is_in_group("enemies"):
		n = n.get_parent()
	if n != null and n.has_method("take_damage") and not _hit.has(n):
		_hit[n] = true
		n.call("take_damage", dmg * (1.6 if crit else 1.0), shooter, crit)
		HeroFx.sparks(self, global_position, Color(1, 0.85, 0.5), 10, 3.0)
		HeroFx.sound(self, global_position, "thud", -4.0)
		if c is CollisionObject3D:
			_hit[c] = true
		if pierce > 0:
			pierce -= 1
			dmg *= 0.8
			return
		queue_free()
		return
	HeroFx.sparks(self, global_position, Color(0.8, 0.7, 0.55), 6, 2.0)
	_stuck = true
	_t = LIFE - 2.5

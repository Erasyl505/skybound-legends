extends StaticBody3D
## Тренировочное чучело для проверки атак героев (группа "enemies").
## Показывает полученный урон и восстанавливается через пару секунд.

@export var max_hp := 300.0

var hp := 300.0
var _body: MeshInstance3D
var _mat: StandardMaterial3D
var _flash := 0.0
var _regen := 0.0


func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.42, 0.3, 0.2)
	wood.roughness = 0.9
	var post := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = 0.07
	cm.height = 1.9
	post.mesh = cm
	post.position.y = 0.95
	post.material_override = wood
	add_child(post)
	var arm := MeshInstance3D.new()
	var am := CylinderMesh.new()
	am.top_radius = 0.04
	am.bottom_radius = 0.04
	am.height = 1.1
	arm.mesh = am
	arm.position.y = 1.35
	arm.rotation_degrees.z = 90
	arm.material_override = wood
	add_child(arm)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.78, 0.66, 0.38)
	_mat.roughness = 1.0
	_body = MeshInstance3D.new()
	var cap_m := CapsuleMesh.new()
	cap_m.radius = 0.28
	cap_m.height = 0.95
	_body.mesh = cap_m
	_body.position.y = 1.2
	_body.material_override = _mat
	add_child(_body)
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.17
	sm.height = 0.34
	head.mesh = sm
	head.position.y = 1.82
	head.material_override = _mat
	add_child(head)
	_snap_to_ground.call_deferred()


## Ставит чучело на землю под ним.
func _snap_to_ground() -> void:
	await get_tree().physics_frame
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 6.0, global_position + Vector3.DOWN * 30.0)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		global_position = hit["position"]


func take_damage(amount: float, _from: Node = null, crit: bool = false) -> void:
	hp = maxf(0.0, hp - amount)
	_flash = 0.15
	_regen = 2.5
	var l := Label3D.new()
	l.text = str(int(round(amount))) + ("!" if crit else "")
	l.font_size = 64
	l.outline_size = 12
	l.modulate = Color(1, 0.3, 0.2) if crit else Color(1, 0.85, 0.3)
	if crit:
		l.font_size = 88
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = Vector3(randf_range(-0.2, 0.2), 2.1, 0)
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", 2.8, 0.8)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)
	var t2 := create_tween()
	t2.tween_property(_body, "rotation_degrees:x", -12.0, 0.06)
	t2.tween_property(_body, "rotation_degrees:x", 0.0, 0.3)
	if hp <= 0.0:
		hp = max_hp


func _process(dt: float) -> void:
	_flash = maxf(0.0, _flash - dt)
	_mat.albedo_color = Color(1, 0.4, 0.35) if _flash > 0.0 else Color(0.78, 0.66, 0.38)
	if _regen > 0.0:
		_regen -= dt
		if _regen <= 0.0:
			hp = max_hp


## Оглушение/толчок (удар щитом, тяжёлые удары): чучело качается от удара.
func stagger(push: Vector3 = Vector3.ZERO) -> void:
	var local := global_basis.inverse() * push
	var tw := create_tween()
	tw.tween_property(_body, "rotation_degrees", Vector3(clampf(local.z * 6.0, -35, 35), 0, clampf(-local.x * 6.0, -35, 35)), 0.08)
	tw.tween_property(_body, "rotation_degrees", Vector3.ZERO, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

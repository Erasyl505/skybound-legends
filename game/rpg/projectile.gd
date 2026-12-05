extends Node3D
## Снаряд: стрела скелета, плевок огня, ледяной осколок, святая стрела, волна стали.
## friendly — летит во врагов (группа "enemies"), иначе — в героя. Попадание проверяется по расстоянию
## (дёшево) и лучом по окружению (стены гасят снаряд).

const FX := preload("res://game/rpg/fx.gd")

var dir := Vector3.FORWARD
var speed := 20.0
var damage := 10.0
var color := Color(1, 0.8, 0.4)
var friendly := false
var pierce := false
var radius := 0.9
var life := 3.0
var slow := 0.0
var source: Node = null
var kind := "orb"
var _hit := {}
var _mesh: MeshInstance3D


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	match kind:
		"arrow":
			var c := CylinderMesh.new()
			c.top_radius = 0.02
			c.bottom_radius = 0.02
			c.height = 0.9
			_mesh.mesh = c
			_mesh.rotation.x = PI * 0.5
			_mesh.material_override = FX.mat(Color(0.85, 0.8, 0.7), false)
		"wave":
			var b := BoxMesh.new()
			b.size = Vector3(2.4, 0.5, 0.12)
			_mesh.mesh = b
			_mesh.material_override = FX.mat(color, true, 0.75)
		_:
			var s := SphereMesh.new()
			s.radius = 0.25
			s.height = 0.5
			_mesh.mesh = s
			_mesh.material_override = FX.mat(color)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	if kind != "arrow":
		FX.aura(self, color, 0.25, 16, 0.0, 0.07)
		var l := OmniLight3D.new()
		l.light_color = color
		l.light_energy = 1.5
		l.omni_range = 4.0
		add_child(l)
	if absf(dir.normalized().dot(Vector3.UP)) < 0.98:
		look_at(global_position + dir, Vector3.UP)


func _physics_process(dt: float) -> void:
	life -= dt
	if life <= 0.0:
		queue_free()
		return
	var step := dir * speed * dt
	var from := global_position
	var to := from + step
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 1
	if source is CollisionObject3D:
		q.exclude = [(source as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	global_position = to
	var targets: Array = get_tree().get_nodes_in_group("enemies") if friendly else get_tree().get_nodes_in_group("player")
	for t in targets:
		if _hit.has(t) or not (t is Node3D) or not (t as Node3D).is_visible_in_tree():
			continue
		var c := (t as Node3D).global_position + Vector3(0, 1.0, 0)
		var r := radius + (1.2 if t.get("is_boss") == true or str(t.get("kind")) == "boss" or t.is_in_group("bosses") else 0.0)
		if Geometry3D.get_closest_point_to_segment(c, from, to).distance_to(c) < r:
			_hit[t] = true
			_apply(t)
			if not pierce:
				_explode()
				return
	if not hit.is_empty():
		var col: Node = hit["collider"]
		var n := col
		while n != null and not n.is_in_group("enemies") and not n.is_in_group("player"):
			n = n.get_parent()
		if n == null:
			_explode()


func _apply(t: Node) -> void:
	if friendly:
		if t.has_method("take_damage"):
			var crit := randf() < float(source.get_meta("crit", 0.05)) if source != null else false
			t.call("take_damage", damage * (1.8 if crit else 1.0), source, crit)
		if slow > 0.0 and t.has_method("apply_slow"):
			t.call("apply_slow", slow, 3.0)
	else:
		var dg := get_tree().get_first_node_in_group("volcano_dungeon")
		if dg != null and dg.has_method("damage_player"):
			dg.call("damage_player", damage, source)
		elif t.has_method("take_damage"):
			t.call("take_damage", damage, source, false)


func _explode() -> void:
	FX.burst(self, global_position, color, 14, 4.0, 0.5)
	var au := get_node_or_null("/root/Audio")
	if au != null:
		au.call("sfx", "magic_hit" if kind != "arrow" else "hit_flesh", global_position, -6.0)
	queue_free()


static func spawn(at: Node, pos: Vector3, d: Vector3, o: Dictionary) -> Node3D:
	var p := Node3D.new()
	p.set_script(load("res://game/rpg/projectile.gd"))
	p.set("dir", d.normalized())
	for k: String in o:
		p.set(k, o[k])
	at.get_tree().current_scene.add_child(p)
	p.global_position = pos
	return p

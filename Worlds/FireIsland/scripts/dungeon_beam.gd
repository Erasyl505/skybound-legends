extends Node3D
## Луч света из древнего излучателя. Летит вперёд (−Z этого узла), RayCast3D находит препятствие:
## зеркало (тело с мета "mirror") отражает луч, приёмник (мета "receiver") решает головоломку-родителя,
## стена останавливает луч. Видимые отрезки луча — вытянутые светящиеся коробки.

@export var max_bounces := 6
@export var max_length := 80.0

var _ray: RayCast3D
var _segs: Array[MeshInstance3D] = []
var _mat: StandardMaterial3D
var _hit_fx: OmniLight3D
var _done := false


func _ready() -> void:
	_ray = RayCast3D.new()
	_ray.name = "Ray"
	_ray.enabled = false
	_ray.collide_with_areas = false
	_ray.collision_mask = 1 | 4
	add_child(_ray)
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.albedo_color = Color(0.75, 0.9, 1.0, 0.85)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.emission_enabled = true
	_mat.emission = Color(0.55, 0.8, 1.0)
	_mat.emission_energy_multiplier = 6.0
	_hit_fx = OmniLight3D.new()
	_hit_fx.light_color = Color(0.55, 0.8, 1.0)
	_hit_fx.light_energy = 2.5
	_hit_fx.omni_range = 5.0
	add_child(_hit_fx)


func _seg(i: int) -> MeshInstance3D:
	while _segs.size() <= i:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.12, 0.12, 1.0)
		bm.material = _mat
		mi.mesh = bm
		mi.top_level = true
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_segs.append(mi)
	return _segs[i]


func _physics_process(_delta: float) -> void:
	var origin := global_position
	var dir := -global_transform.basis.z.normalized()
	var used := 0
	var exclude: Array[RID] = []
	for b in max_bounces + 1:
		_ray.global_transform = Transform3D(Basis.IDENTITY, origin)
		_ray.target_position = dir * max_length
		_ray.clear_exceptions()
		for r in exclude:
			_ray.add_exception_rid(r)
		_ray.force_raycast_update()
		var end := origin + dir * max_length
		var col: Object = null
		var nrm := Vector3.ZERO
		if _ray.is_colliding():
			end = _ray.get_collision_point()
			col = _ray.get_collider()
			nrm = _ray.get_collision_normal()
		var s := _seg(used)
		used += 1
		var length := origin.distance_to(end)
		s.visible = length > 0.05
		if s.visible:
			var z := (end - origin) / length
			var x := z.cross(Vector3.UP)
			if x.length() < 0.01:
				x = Vector3.RIGHT
			x = x.normalized()
			var y := x.cross(z).normalized()
			s.global_transform = Transform3D(Basis(x, y, z).scaled(Vector3(1, 1, length)), (origin + end) * 0.5)
		_hit_fx.global_position = end - dir * 0.3
		if col == null:
			break
		var n := col as Node
		if n.has_meta("receiver"):
			if not _done:
				_done = true
				var pz := get_parent()
				if pz != null and pz.has_method("beam_hit"):
					pz.call("beam_hit")
			break
		if n.has_meta("mirror"):
			var mn := (n as Node3D).global_transform.basis.z.normalized()
			mn.y = 0.0
			mn = mn.normalized()
			if dir.dot(mn) > 0.0:
				mn = -mn
			dir = (dir - 2.0 * dir.dot(mn) * mn).normalized()
			dir.y = 0.0
			dir = dir.normalized()
			origin = end
			exclude = [(n as CollisionObject3D).get_rid()]
			continue
		break
	for i in range(used, _segs.size()):
		_segs[i].visible = false

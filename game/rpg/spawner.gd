extends Node3D
## Зона прокачки: держит заданное число мобов, возрождает погибших через 35–60 с.
## Оптимизация: мобы создаются, только когда герой ближе activate_dist, и удаляются, когда он дальше despawn_dist.
## Точки появления — случайные в радиусе, по лучу вниз на землю (не на крышах и не в обрывах).

const Mob := preload("res://game/rpg/mob.gd")
const DB := preload("res://game/rpg/rpg_db.gd")

## [[id, вес], ...]
var mobs: Array = []
var count := 6
var radius := 30.0
var zone_name := ""
var activate_dist := 160.0
var despawn_dist := 240.0
var points: Array = []  # необязательные точки появления (Vector3)

var _live: Array = []
var _timers: Array = []
var _active := false
var _check := 0.0
var _announced := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = hash(name)
	add_to_group("spawners")


func _process(dt: float) -> void:
	_check -= dt
	if _check > 0.0:
		return
	_check = 0.5
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl == null:
		return
	var d := Vector2(pl.global_position.x - global_position.x, pl.global_position.z - global_position.z).length()
	if not _active and d < activate_dist:
		_activate()
	elif _active and d > despawn_dist:
		_deactivate()
	if _active:
		var keep: Array = []
		var due := 0
		for tm in _timers:
			var v := float(tm) - 0.5
			if v <= 0.0 and d > 25.0:
				due += 1
			else:
				keep.append(v)
		_timers = keep
		for i in due:
			_spawn_one()
	if zone_name != "" and not _announced and d < radius + 8.0:
		_announced = true
		var hud := get_tree().get_first_node_in_group("rpg_hud")
		if hud != null:
			hud.call("zone_banner", zone_name, _level_text())
	elif d > radius + 60.0:
		_announced = false


func _level_text() -> String:
	var lo := 99
	var hi := 0
	for e: Array in mobs:
		var lv: Array = DB.MOBS[String(e[0])]["lv"]
		lo = mini(lo, int(lv[0]))
		hi = maxi(hi, int(lv[1]))
	return "Уровни %d–%d" % [lo, hi]


func _activate() -> void:
	_active = true
	_timers.clear()
	for i in count:
		_spawn_one()


func _deactivate() -> void:
	_active = false
	for m in _live:
		if is_instance_valid(m):
			(m as Node).queue_free()
	_live.clear()
	_timers.clear()


func _pick() -> String:
	var total := 0.0
	for e: Array in mobs:
		total += float(e[1])
	var r := _rng.randf() * total
	for e: Array in mobs:
		r -= float(e[1])
		if r <= 0.0:
			return String(e[0])
	return String(mobs[0][0])


func _spot() -> Variant:
	var space := get_world_3d().direct_space_state
	for k in 12:
		var p: Vector3
		if not points.is_empty() and k < 6:
			p = (points[_rng.randi() % points.size()] as Vector3) + Vector3(_rng.randf_range(-4, 4), 0, _rng.randf_range(-4, 4))
		else:
			var a := _rng.randf() * TAU
			var r := sqrt(_rng.randf()) * radius
			p = global_position + Vector3(cos(a) * r, 0, sin(a) * r)
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, global_position.y + 60.0, p.z), Vector3(p.x, global_position.y - 60.0, p.z))
		q.collision_mask = 1
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var n: Vector3 = hit["normal"]
		var y := float(hit["position"].y)
		if n.y < 0.75 or absf(y - global_position.y) > 22.0:
			continue
		var col: Object = hit["collider"]
		if col is CharacterBody3D:
			continue
		return Vector3(p.x, y + 0.2, p.z)
	return null


func _spawn_one() -> void:
	var at: Variant = _spot()
	if at == null:
		_timers.append(5.0)
		return
	var id := _pick()
	var lv: Array = DB.MOBS[id]["lv"]
	var m := CharacterBody3D.new()
	m.set_script(Mob)
	m.call("setup", id, _rng.randi_range(int(lv[0]), int(lv[1])), at as Vector3)
	m.set("wander_r", clampf(radius * 0.4, 6.0, 16.0))
	m.rotation.y = _rng.randf() * TAU
	get_parent().add_child(m)
	m.connect("died", _on_died)
	_live.append(m)


func _on_died(m: Node) -> void:
	_live.erase(m)
	_timers.append(_rng.randf_range(35.0, 60.0))


## Ближайшая точка зоны для подсказок на карте.
func info() -> Dictionary:
	return {"name": zone_name, "pos": global_position, "levels": _level_text(), "radius": radius}

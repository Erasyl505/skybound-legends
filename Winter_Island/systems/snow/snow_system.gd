extends Node3D
## Two-layer GPU snowfall that follows the active camera (or a target node, e.g. the player).
##  - Snow_Near: larger soft flakes in a ~52 x 52 m volume around the viewer
##  - Snow_Far : fine dust in a ~130 x 130 m volume (reads as distant haze of falling snow)
## Wind / density / turbulence blend between zones (snow_zones.json, written by the island builder):
##  mountain / pass / lake shore = strong slanted dense snow, forest & lowlands = calm near-vertical,
##  town = soft snow with gusts every 10-20 s that swirl the flakes (turbulence burst + sideways push).
## Indoors (shop / house volumes, dungeon rooms) emission fades to zero; a camera-following heightfield
## collision kills flakes on roofs, rock and canopies, so no snow falls inside buildings or the dungeon.

@export var zones_file := "res://Winter_Island/systems/snow/snow_zones.json"
@export var follow_target: NodePath          ## optional: follow this node instead of the active camera
@export var enabled := true
@export var debug_print := false

var near_p: GPUParticles3D
var far_p: GPUParticles3D
var near_m: ParticleProcessMaterial
var far_m: ParticleProcessMaterial
var data := {}
var zones: Array = []
var indoor: Array = []
var dungeon: Array = []
var defaults := {}

var wind := Vector3.ZERO
var density := 0.5
var turb := 0.1
var gust_weight := 0.0
var indoor_f := 0.0
var zone_name := "-"
var in_dungeon := false
var in_building := ""
var gust_left := 0.0
var gust_len := 3.0
var gust_timer := 12.0
var gust_dir := Vector3(0.62, 0, 0.78)
var gust_strength := 0.0
var gust_count := 0
var _last_pos := Vector3.INF
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 4242
	if FileAccess.file_exists(zones_file):
		data = JSON.parse_string(FileAccess.get_file_as_string(zones_file))
		zones = data.get("zones", []); indoor = data.get("indoor", []); dungeon = data.get("dungeon", []); defaults = data.get("default", {})
		zones.sort_custom(func(a, b): return float(a.radius) > float(b.radius))
	near_p = get_node_or_null("Snow_Near"); far_p = get_node_or_null("Snow_Far")
	if near_p: near_m = near_p.process_material as ParticleProcessMaterial
	if far_p: far_m = far_p.process_material as ParticleProcessMaterial
	gust_timer = _rng.randf_range(10.0, 20.0)

func viewer_position() -> Vector3:
	if follow_target != NodePath():
		var n := get_node_or_null(follow_target) as Node3D
		if n: return n.global_position
	var cam := get_viewport().get_camera_3d()
	return cam.global_position if cam else global_position

func _process(delta: float) -> void:
	if near_p == null or far_p == null: return
	var p := viewer_position()
	var jumped := _last_pos == Vector3.INF or p.distance_to(_last_pos) > 45.0
	_last_pos = p
	global_position = p
	_update_zone(p, delta)
	_update_indoor(p, delta, jumped)
	_update_gusts(delta)
	var eff_wind := wind + gust_dir * gust_strength
	var ratio := clampf(density * (1.0 - indoor_f), 0.0, 1.0) if enabled else 0.0
	# emitters sit above and upwind of the viewer so drifting flakes cross the view
	var fall_near := 1.3 + 0.08 * wind.length()
	var fall_far := 1.15 + 0.06 * wind.length()
	near_p.position = Vector3(0, 0, 0); far_p.position = Vector3(0, 0, 0)
	near_m.emission_shape_offset = Vector3(-wind.x * 4.0, 11.0, -wind.z * 4.0)
	far_m.emission_shape_offset = Vector3(-wind.x * 7.0, 18.0, -wind.z * 7.0)
	near_m.direction = (wind + Vector3(0, -fall_near, 0)).normalized()
	near_m.initial_velocity_min = (wind + Vector3(0, -fall_near, 0)).length() * 0.85
	near_m.initial_velocity_max = (wind + Vector3(0, -fall_near, 0)).length() * 1.15
	far_m.direction = (wind + Vector3(0, -fall_far, 0)).normalized()
	far_m.initial_velocity_min = (wind + Vector3(0, -fall_far, 0)).length() * 0.85
	far_m.initial_velocity_max = (wind + Vector3(0, -fall_far, 0)).length() * 1.15
	# gusts push the flakes that are already in the air and churn them
	var push := gust_dir * gust_strength * 1.6
	near_m.gravity = Vector3(push.x, -0.25, push.z)
	far_m.gravity = Vector3(push.x, -0.2, push.z)
	var t := turb + gust_weight * (gust_strength / 6.0) * 1.4
	near_m.turbulence_influence_min = 0.02 * t; near_m.turbulence_influence_max = 0.09 * t
	near_m.turbulence_noise_strength = 1.0 + 4.0 * t
	far_m.turbulence_influence_min = 0.01 * t; far_m.turbulence_influence_max = 0.05 * t
	near_p.amount_ratio = ratio
	far_p.amount_ratio = ratio
	if jumped and ratio > 0.01:
		near_p.restart(); far_p.restart()      # re-prefill around the new position (preprocess)
	if debug_print and Engine.get_process_frames() % 60 == 0:
		print(status_line())

func _update_zone(p: Vector3, delta: float) -> void:
	var w := Vector3(defaults.get("wind", [0.3, 0, 0.4])[0], 0.0, defaults.get("wind", [0.3, 0, 0.4])[2])
	var d := float(defaults.get("density", 0.5)); var tu := float(defaults.get("turbulence", 0.1))
	var gw := 0.0; var best := String(defaults.get("name", "default")); var best_w := 0.0
	for z in zones:
		var c := Vector2(z.center[0], z.center[1]); var r := float(z.radius)
		var dist := Vector2(p.x, p.z).distance_to(c)
		var k := 1.0 - smoothstep(r * 0.55, r, dist)
		if k <= 0.0: continue
		w = w.lerp(Vector3(z.wind[0], 0.0, z.wind[2]), k)
		d = lerpf(d, float(z.density), k); tu = lerpf(tu, float(z.turbulence), k)
		if bool(z.gusts): gw = maxf(gw, k)
		if k > best_w: best_w = k; best = String(z.name)
	# open rim and high altitude: wind picks up
	var rim: Dictionary = data.get("rim_wind", {})
	if not rim.is_empty():
		var a := atan2(p.z, p.x)
		var er := 1070.0 + 50.0 * sin(3.0 * a + 1.3) + 40.0 * sin(5.0 * a + 0.2) + 20.0 * sin(9.0 * a + 2.1)
		var kr := smoothstep(er + float(rim.start), er - 10.0, Vector2(p.x, p.z).length())
		if kr > 0.0:
			w = w.lerp(Vector3(0.62, 0, 0.78).normalized() * float(rim.speed), kr); d = lerpf(d, float(rim.density), kr)
			if kr > best_w: best = "Island_Rim"; best_w = kr
	var alt := smoothstep(200.0, 420.0, p.y)
	w *= 1.0 + 0.6 * alt
	var s := 1.0 - exp(-delta * 1.5)
	wind = wind.lerp(w, s); density = lerpf(density, d, s); turb = lerpf(turb, tu, s); gust_weight = lerpf(gust_weight, gw, s)
	zone_name = best

func _inside_obb(p: Vector3, v: Dictionary) -> bool:
	var c := Vector3(v.center[0], v.center[1], v.center[2]); var h := Vector3(v.half[0], v.half[1], v.half[2])
	var l := Basis(Vector3.UP, float(v.yaw)).inverse() * (p - c)
	return absf(l.x) <= h.x and absf(l.y) <= h.y and absf(l.z) <= h.z

func _update_indoor(p: Vector3, delta: float, jumped: bool) -> void:
	in_building = ""; in_dungeon = false
	for v in indoor:
		if _inside_obb(p, v): in_building = String(v.name); break
	for b in dungeon:
		if p.x >= b.min[0] and p.x <= b.max[0] and p.y >= b.min[1] and p.y <= b.max[1] and p.z >= b.min[2] and p.z <= b.max[2]:
			in_dungeon = true; break
	var target := 1.0 if (in_building != "" or in_dungeon) else 0.0
	indoor_f = target if jumped else move_toward(indoor_f, target, delta * 1.5)

func _update_gusts(delta: float) -> void:
	if gust_left > 0.0:
		gust_left -= delta
		var ph := 1.0 - gust_left / gust_len
		gust_strength = sin(ph * PI) * 6.0 * gust_weight
		if gust_left <= 0.0: gust_strength = 0.0
		return
	gust_strength = 0.0
	if gust_weight < 0.3: return
	gust_timer -= delta
	if gust_timer <= 0.0:
		gust_timer = _rng.randf_range(10.0, 20.0)
		gust_len = _rng.randf_range(2.2, 4.0); gust_left = gust_len; gust_count += 1
		var a := _rng.randf_range(-0.9, 0.9)
		gust_dir = (Basis(Vector3.UP, a) * Vector3(0.62, 0, 0.78)).normalized()

func status_line() -> String:
	return "snow zone=%s wind=(%.1f,%.1f) dens=%.2f turb=%.2f indoor=%.2f bld=%s dungeon=%s gust=%.1f gusts=%d fps=%d" % [
		zone_name, wind.x, wind.z, density, turb, indoor_f, in_building, str(in_dungeon), gust_strength, gust_count, Engine.get_frames_per_second()]

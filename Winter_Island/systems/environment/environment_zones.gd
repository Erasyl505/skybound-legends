extends Node
## Darkens the sky light when the viewer is inside the dungeon (cold blue ambience, no sun, denser blue fog)
## and dims it a little inside buildings so the warm interior lamps carry the scene.
## Volumes come from res://Winter_Island/systems/snow/snow_zones.json (same data the snow system uses).

@export var zones_file := "res://Winter_Island/systems/snow/snow_zones.json"
@export var world_environment: NodePath
@export var sun: NodePath
@export var fill: NodePath

var env: Environment
var sun_l: DirectionalLight3D
var fill_l: DirectionalLight3D
var base := {}
var indoor: Array = []
var dungeon: Array = []
var f_dungeon := 0.0
var f_indoor := 0.0
var _last := Vector3.INF

func _ready() -> void:
	var we := get_node_or_null(world_environment) as WorldEnvironment
	if we: env = we.environment
	sun_l = get_node_or_null(sun) as DirectionalLight3D
	fill_l = get_node_or_null(fill) as DirectionalLight3D
	if env:
		base = {"amb": env.ambient_light_energy, "sky": env.ambient_light_sky_contribution, "fog": env.fog_density,
			"fog_col": env.fog_light_color, "amb_col": env.ambient_light_color, "exp": env.tonemap_exposure}
	if sun_l: base["sun"] = sun_l.light_energy
	if fill_l: base["fill"] = fill_l.light_energy
	if FileAccess.file_exists(zones_file):
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(zones_file))
		indoor = d.get("indoor", []); dungeon = d.get("dungeon", [])

func _process(delta: float) -> void:
	if env == null: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var p := cam.global_position
	var jumped := _last == Vector3.INF or p.distance_to(_last) > 45.0
	_last = p
	var in_d := false
	for b in dungeon:
		if p.x >= b.min[0] and p.x <= b.max[0] and p.y >= b.min[1] and p.y <= b.max[1] and p.z >= b.min[2] and p.z <= b.max[2]:
			in_d = true; break
	var in_b := false
	if not in_d:
		for v in indoor:
			var c := Vector3(v.center[0], v.center[1], v.center[2]); var h := Vector3(v.half[0], v.half[1], v.half[2])
			var l := Basis(Vector3.UP, float(v.yaw)).inverse() * (p - c)
			if absf(l.x) <= h.x and absf(l.y) <= h.y and absf(l.z) <= h.z: in_b = true; break
	var k := 1.0 if jumped else clampf(delta * 1.2, 0.0, 1.0)
	f_dungeon = lerpf(f_dungeon, 1.0 if in_d else 0.0, k)
	f_indoor = lerpf(f_indoor, 1.0 if in_b else 0.0, k)
	env.ambient_light_sky_contribution = lerpf(base.sky, 0.0, f_dungeon)
	env.ambient_light_color = (base.amb_col as Color).lerp(Color(0.22, 0.3, 0.45), f_dungeon)
	env.ambient_light_energy = lerpf(lerpf(base.amb, 0.6, f_dungeon), base.amb * 0.45, f_indoor * (1.0 - f_dungeon))
	env.fog_density = lerpf(base.fog, 0.006, f_dungeon)
	env.fog_light_color = (base.fog_col as Color).lerp(Color(0.1, 0.15, 0.24), f_dungeon)
	env.tonemap_exposure = lerpf(base.exp, base.exp * 1.25, f_dungeon)
	if sun_l: sun_l.light_energy = lerpf(base.sun, 0.0, f_dungeon)
	if fill_l: fill_l.light_energy = lerpf(base.fill, 0.0, f_dungeon)

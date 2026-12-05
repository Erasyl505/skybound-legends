extends "res://Worlds/FireIsland/tools/fire_props.gd"
## Огненный остров — сборка всей сцены: рельеф, лава, мосты, деревня с порталом,
## врата подземелья в вулкане, зоны появления врагов (без самих врагов), лес, декор, эффекты, свет.

const SDIR := "res://Worlds/FireIsland/scripts/"
const LAVA_COL := Color(1.0, 0.4, 0.1)
const FIRE_COL := Color(1.0, 0.55, 0.22)
const GATE_HALF := 7.5
const DG := Vector3(0, COURT_H, GATE_Z)
## Зоны появления: ключ зоны, имя, тип врага (пусто — задаётся в игре), лимит врагов.
const SPAWN_ZONES := [
	["burning_forest", "Burning Forest", "", 10],
	["griffin_highlands", "Griffin Highlands", "griffin", 8],
	["lizard_territory", "Fire Lizard Territory", "fire_lizard", 10],
	["magma_fields", "Magma Beast Fields", "magma_beast", 6],
	["ashen_wasteland", "Ashen Wasteland", "", 8],
	["flame_caves", "Flame Caves", "", 8],
]

var world: Node3D
var clearings: Array = []
var caves: Array = []
var buckets: Dictionary = {}
var stats: Dictionary = {}
var _fx_cache: Dictionary = {}
var _n := 0
var _forest_trees: Array = []
var _faces := PackedVector3Array()
var spawn_pos := Vector3(0, VILLAGE_H + 0.3, 20)


func build_world() -> Node3D:
	setup_fire()
	mats["stone"] = Materials._m(Color(0.5, 0.47, 0.46), textures["stone"], textures["stone_n"], 0.95)
	mats["stone"].resource_name = "stone"
	(mats["lava"] as ShaderMaterial).set_shader_parameter("emission_strength", 2.6)
	(mats["lava_fall"] as ShaderMaterial).set_shader_parameter("emission_strength", 2.6)
	(mats["rune_glow"] as StandardMaterial3D).emission_energy_multiplier = 2.4
	(mats["ember"] as StandardMaterial3D).emission_energy_multiplier = 1.8
	(mats["crystal_glow"] as StandardMaterial3D).emission_energy_multiplier = 2.2
	(mats["portal"] as ShaderMaterial).set_shader_parameter("intensity", 1.5)
	(mats["beam"] as ShaderMaterial).set_shader_parameter("intensity", 0.55)
	build_heightfield()
	_plan_caves()
	world = Node3D.new()
	world.name = "FireIsland"
	world.set_script(load(SDIR + "fire_island.gd"))
	var steps := [w_environment, w_terrain, w_underside, w_lava, w_bridges, w_village, w_portal, w_dungeon,
		w_caves, w_zones, w_scatter, w_decor, w_sky, w_ambient_fx, w_markers, w_collision]
	for s: Callable in steps:
		var t0 := Time.get_ticks_msec()
		s.call()
		print("  ", s.get_method(), ": ", Time.get_ticks_msec() - t0, " ms")
	return world


# ---------------------------------------------------------------- помощники сцены

func _uid(base: String) -> String:
	_n += 1
	return "%s_%04d" % [base, _n]


func _wm(parent: Node3D, name: String, fn: Callable) -> MeshInstance3D:
	begin()
	fn.call()
	var mesh := finish(name)
	if mesh == null:
		return null
	return _inst(parent, name, mesh, Transform3D.IDENTITY)


func _light(parent: Node3D, pos: Vector3, col: Color, energy: float, range_m: float, flick: float = 0.15) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = _uid("Light")
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = range_m
	l.omni_attenuation = 1.3
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 240.0
	l.distance_fade_length = 60.0
	l.set_meta("flick", flick)
	l.add_to_group("fire_lights", true)
	parent.add_child(l)
	stats["lights"] = int(stats.get("lights", 0)) + 1
	return l


func _place(parent: Node3D, mesh: ArrayMesh, pos: Vector3, yaw: float, s: float = 1.0, col_size: Vector3 = Vector3.ZERO, col_cy: float = 0.0) -> MeshInstance3D:
	var mi := _inst(parent, _uid(mesh.resource_name), mesh, T(pos, yaw, s))
	if col_size != Vector3.ZERO:
		var shape := BoxShape3D.new()
		shape.size = col_size * s
		wshapes.append([Transform3D(Basis(Vector3.UP, yaw), pos + Vector3(0, col_cy * s, 0)), shape])
	return mi


func gp(x: float, z: float, dy: float = 0.0) -> Vector3:
	return Vector3(x, height_at(x, z) + dy, z)


func _gid(x: float, z: float) -> int:
	return vi(clampi(int(round((x + HALF) / CELL)), 0, NV - 1), clampi(int(round((z + HALF) / CELL)), 0, NV - 1))


## Можно ли ставить что-то в точку: на острове, не в лаве, не на дороге, не в деревне, не круто.
func ground_ok(p: Vector2, lava_m: float = 5.0, path_m: float = 0.02, slope: float = 0.8, use_clear: bool = true) -> bool:
	if not is_inside(p.x, p.y):
		return false
	var id := _gid(p.x, p.y)
	if lava_dist[id] < lava_m or path_f[id] > path_m:
		return false
	if p.length() < 98.0 or p.distance_to(Vector2(0, -212)) < 46.0:
		return false
	if normal_at(p.x, p.y).y < slope:
		return false
	if use_clear:
		for c in clearings:
			if p.distance_to(c[0]) < float(c[1]):
				return false
	return true


func _find_spot(c: Vector2, r0: float, r1: float, seed_value: int, lava_m: float = 8.0, slope: float = 0.85) -> Vector3:
	rng.seed = seed_value
	for i in 400:
		var a := rng.randf() * TAU
		var d := rng.randf_range(r0, r1)
		var p := c + Vector2(cos(a), sin(a)) * d
		if ground_ok(p, lava_m, 0.02, slope):
			return gp(p.x, p.y)
	return Vector3.INF


# ---------------------------------------------------------------- эффекты (частицы)

func _radial_tex() -> GradientTexture2D:
	if _fx_cache.has("radial"):
		return _fx_cache["radial"]
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.3, Color(1, 1, 1, 0.8))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	_fx_cache["radial"] = t
	return t


func _fx_quad(kind: String) -> QuadMesh:
	var key := "quad_" + kind
	if _fx_cache.has(key):
		return _fx_cache[key]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _radial_tex()
	mat.disable_receive_shadows = true
	if kind == "add":
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_color = Color(1.0, 0.8, 0.65, 0.75)
	elif kind == "smoke":
		mat.albedo_color = Color(0.2, 0.17, 0.16, 1.0)
	else:
		mat.albedo_color = Color(0.55, 0.52, 0.5, 1.0)
	mat.resource_name = "fx_" + kind
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.material = mat
	_fx_cache[key] = q
	return q


func _curve_tex(pts: Array) -> CurveTexture:
	var c := Curve.new()
	for p: Vector2 in pts:
		c.add_point(p)
	var t := CurveTexture.new()
	t.curve = c
	return t


func _grad_tex(stops: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array()
	g.colors = PackedColorArray()
	for s: Array in stops:
		g.add_point(float(s[0]), s[1])
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


func _pm(kind: String, s: float) -> ParticleProcessMaterial:
	var key := "%s_%.1f" % [kind, s]
	if _fx_cache.has(key):
		return _fx_cache[key]
	var p := ParticleProcessMaterial.new()
	p.angle_min = -180.0
	p.angle_max = 180.0
	match kind:
		"fire":
			p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			p.emission_sphere_radius = 0.3 * s
			p.direction = Vector3.UP
			p.spread = 14.0
			p.initial_velocity_min = 0.6 * s
			p.initial_velocity_max = 1.4 * s
			p.gravity = Vector3(0, 2.2 * s, 0)
			p.scale_min = 0.6 * s
			p.scale_max = 1.1 * s
			p.scale_curve = _curve_tex([Vector2(0, 0.55), Vector2(0.25, 1.0), Vector2(1, 0.1)])
			p.color_ramp = _grad_tex([[0.0, Color(1, 0.85, 0.45, 0)], [0.08, Color(1, 0.8, 0.4, 1)], [0.45, Color(1, 0.36, 0.07, 0.85)],
				[0.8, Color(0.6, 0.12, 0.03, 0.4)], [1.0, Color(0.2, 0.05, 0.02, 0)]])
		"smoke":
			p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			p.emission_sphere_radius = 0.5 * s
			p.direction = Vector3.UP
			p.spread = 16.0
			p.initial_velocity_min = 1.0 * s
			p.initial_velocity_max = 2.0 * s
			p.gravity = Vector3(0.25 * s, 0.25 * s, 0.1 * s)
			p.damping_min = 0.1 * s
			p.damping_max = 0.2 * s
			p.scale_min = 1.4 * s
			p.scale_max = 2.4 * s
			p.scale_curve = _curve_tex([Vector2(0, 0.35), Vector2(1, 1.0)])
			p.color_ramp = _grad_tex([[0.0, Color(1, 1, 1, 0)], [0.15, Color(1, 1, 1, 0.55)], [0.6, Color(1.2, 1.15, 1.1, 0.35)], [1.0, Color(1.4, 1.35, 1.3, 0)]])
		"sparks":
			p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			p.emission_sphere_radius = 0.4 * s
			p.direction = Vector3.UP
			p.spread = 30.0
			p.initial_velocity_min = 2.0 * s
			p.initial_velocity_max = 4.5 * s
			p.gravity = Vector3(0, -1.2, 0)
			p.scale_min = 0.05 * s
			p.scale_max = 0.12 * s
			p.turbulence_enabled = true
			p.turbulence_noise_strength = 1.2
			p.turbulence_noise_scale = 3.0
			p.color_ramp = _grad_tex([[0.0, Color(1, 0.9, 0.5, 1)], [0.5, Color(1, 0.5, 0.1, 1)], [1.0, Color(0.8, 0.2, 0.02, 0)]])
		"embers":
			p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			p.emission_box_extents = Vector3(45, 18, 45)
			p.direction = Vector3.UP
			p.spread = 50.0
			p.initial_velocity_min = 0.4
			p.initial_velocity_max = 1.4
			p.gravity = Vector3(0.3, 0.25, 0.1)
			p.scale_min = 0.06
			p.scale_max = 0.15
			p.turbulence_enabled = true
			p.turbulence_noise_strength = 0.8
			p.turbulence_noise_scale = 6.0
			p.color_ramp = _grad_tex([[0.0, Color(1, 0.7, 0.3, 0)], [0.15, Color(1, 0.6, 0.2, 1)], [0.8, Color(1, 0.3, 0.05, 0.8)], [1.0, Color(0.6, 0.1, 0.0, 0)]])
		"ash":
			p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			p.emission_box_extents = Vector3(40, 20, 40)
			p.direction = Vector3.DOWN
			p.spread = 60.0
			p.initial_velocity_min = 0.1
			p.initial_velocity_max = 0.5
			p.gravity = Vector3(0.35, -0.35, 0.15)
			p.scale_min = 0.05
			p.scale_max = 0.13
			p.turbulence_enabled = true
			p.turbulence_noise_strength = 0.6
			p.color_ramp = _grad_tex([[0.0, Color(1, 1, 1, 0)], [0.2, Color(1, 1, 1, 0.8)], [0.85, Color(1, 1, 1, 0.6)], [1.0, Color(1, 1, 1, 0)]])
	_fx_cache[key] = p
	return p


func _fx(parent: Node3D, kind: String, pos: Vector3, s: float, amount: int, lifetime: float, vis_end: float = 280.0) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = _uid(kind.capitalize())
	p.position = pos
	p.amount = maxi(1, amount)
	p.lifetime = lifetime
	p.preprocess = lifetime
	p.randomness = 0.3
	p.process_material = _pm(kind, snappedf(s, 0.1))
	var quad := "add"
	if kind == "smoke":
		quad = "smoke"
	elif kind == "ash":
		quad = "ash"
	p.draw_pass_1 = _fx_quad(quad)
	var e := Vector3(3, 2, 3) * maxf(s, 1.0)
	p.visibility_aabb = AABB(-e, e * 2.0 + Vector3(0, lifetime * 3.0 * maxf(s, 1.0), 0))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_end = vis_end
	parent.add_child(p)
	stats["particles"] = int(stats.get("particles", 0)) + 1
	return p


## Огонь: пламя, дым и свет.
func _fire(parent: Node3D, pos: Vector3, s: float, smoke: bool = true, energy: float = 1.8, light_range: float = 10.0) -> void:
	_fx(parent, "fire", pos, s, int(clampf(14.0 * s, 10.0, 48.0)), 0.9)
	if smoke:
		_fx(parent, "smoke", pos + Vector3(0, 1.4 * s, 0), s * 0.6, 8, 5.0, 220.0)
	if energy > 0.0:
		_light(parent, pos + Vector3(0, 0.9 * s, 0), FIRE_COL, energy, light_range, 0.22)


# ---------------------------------------------------------------- окружение

func w_environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.07, 0.035, 0.04)
	sm.sky_horizon_color = Color(0.5, 0.2, 0.09)
	sm.sky_curve = 0.1
	sm.ground_bottom_color = Color(0.04, 0.02, 0.02)
	sm.ground_horizon_color = Color(0.42, 0.16, 0.07)
	sm.ground_curve = 0.08
	sm.sun_angle_max = 18.0
	sm.sun_curve = 0.08
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.1
	env.tonemap_white = 8.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 0.9
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.25
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	for i in 7:
		env.set_glow_level(i, 1.0 if i in [1, 2, 3, 4] else 0.0)
	env.fog_enabled = true
	env.fog_light_color = Color(0.3, 0.14, 0.08)
	env.fog_light_energy = 1.0
	env.fog_density = 0.0007
	env.fog_sky_affect = 0.25
	env.fog_aerial_perspective = 0.5
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0016
	env.volumetric_fog_albedo = Color(0.55, 0.45, 0.42)
	env.volumetric_fog_emission = Color(0.03, 0.008, 0.0)
	env.volumetric_fog_emission_energy = 1.0
	env.volumetric_fog_length = 220.0
	env.volumetric_fog_anisotropy = 0.35
	env.volumetric_fog_ambient_inject = 0.25
	env.volumetric_fog_sky_affect = 0.15
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.6
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.08
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(1.0, 0.64, 0.45)
	sun.light_energy = 1.7
	sun.rotation_degrees = Vector3(-24, 120, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 350.0
	sun.light_angular_distance = 1.2
	world.add_child(sun)


# ---------------------------------------------------------------- рельеф

func _plan_caves() -> void:
	var c: Vector2 = ZONES["flame_caves"][0]
	var along := Vector2(0.85, -0.53)
	var n := Vector2(0.53, 0.85)
	var defs := [[c + n * 28.0, n], [c - n * 26.0, -n], [c + along * 30.0 + n * 22.0, (n + along * 0.6).normalized()]]
	caves = []
	for d: Array in defs:
		var e: Vector2 = d[0]
		var dir: Vector2 = d[1]
		var length := 34.0
		var y0 := height_at(e.x, e.y)
		var b := e + dir * length
		caves.append([e, dir, length, y0])
		_raster(e - dir * 8.0, b + dir * 6.0, 26.0, func(id: int, dd: float, t: float) -> void:
			var along_m := t * (length + 14.0) - 8.0
			var floor_y := y0 + clampf(along_m / length, 0.0, 1.0) * 1.2
			var mound := floor_y + 10.0 * smoothstep(-4.0, 8.0, along_m) * smoothstep(26.0, 9.5, dd)
			if dd < 6.5:
				hgt[id] = floor_y
			elif dd < 9.5:
				hgt[id] = lerpf(floor_y, maxf(hgt[id], mound), smoothstep(6.5, 9.5, dd))
			else:
				hgt[id] = maxf(hgt[id], mound)
			path_f[id] = 0.0)
	# небольшая площадка у входа: без лавы и деревьев
	for cv: Array in caves:
		clearings.append([cv[0], 12.0])
		clearings.append([(cv[0] as Vector2) + (cv[1] as Vector2) * 17.0, 12.0])


func cave_floor(cv: Array, t: float) -> float:
	return float(cv[3]) + clampf(t, 0.0, 1.0) * 1.2


func w_terrain() -> void:
	var g := _group(world, "Terrain")
	var tris := 0
	for c in build_terrain_chunks():
		var mesh: ArrayMesh = c[0]
		var mi := _inst(g, c[1], mesh, Transform3D.IDENTITY)
		var body := StaticBody3D.new()
		body.name = "Body"
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		cs.shape = mesh.create_trimesh_shape()
		body.add_child(cs)
		mi.add_child(body)
		tris += mesh.surface_get_array_index_len(0) / 3
	stats["terrain_tris"] = tris


func w_underside() -> void:
	var mi := _wm(world, "IslandUnderside", draw_underside)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------------------------------------------------------------- лава

func w_lava() -> void:
	var g := _group(world, "Lava")
	var lights := _group(g, "LavaLights")
	var fx := _group(g, "LavaFX")
	for ri in river_pts.size():
		var r: Array = river_pts[ri]
		var line: PackedVector2Array = r[0]
		var ys: PackedFloat32Array = r[1]
		var ws: PackedFloat32Array = r[2]
		var cut := line.size()
		for k in line.size():
			var p := line[k]
			if p.length() > island_r(atan2(p.y, p.x)) - 3.0:
				cut = k
				break
		var l2 := line.slice(0, cut)
		var y2 := ys.slice(0, cut)
		var w2 := ws.slice(0, cut)
		var mesh := lava_ribbon(l2, y2, w2, 2.5)
		mesh.resource_name = "lava_river_%d" % ri
		var mi := _inst(g, "LavaRiver_%d" % ri, mesh, Transform3D.IDENTITY)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if cut < line.size() and cut > 1:
			var p := l2[cut - 1]
			var dir := (l2[cut - 1] - l2[cut - 2]).normalized()
			var top := Vector3(p.x, y2[cut - 1], p.y)
			var fm := lava_fall(top - Vector3(dir.x, 0, dir.y) * 6.0, dir, w2[cut - 1])
			fm.resource_name = "lava_fall_%d" % ri
			var fi := _inst(g, "LavaFall_%d" % ri, fm, Transform3D.IDENTITY)
			fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_light(lights, top + Vector3(dir.x, 0, dir.y) * 8.0 + Vector3(0, -6, 0), LAVA_COL, 4.0, 40.0, 0.08)
			_light(lights, top + Vector3(dir.x, 0, dir.y) * 26.0 + Vector3(0, -70, 0), LAVA_COL, 6.0, 70.0, 0.05)
			_fx(fx, "sparks", top + Vector3(dir.x, 0, dir.y) * 6.0, 2.0, 40, 2.0)
			_fx(fx, "smoke", top + Vector3(dir.x, 0, dir.y) * 10.0 + Vector3(0, -20, 0), 6.0, 10, 8.0, 900.0)
		var acc := 30.0
		for k in range(1, l2.size()):
			acc += l2[k].distance_to(l2[k - 1])
			if acc > 45.0:
				acc = 0.0
				_light(lights, Vector3(l2[k].x, y2[k] + 3.5, l2[k].y), LAVA_COL, 2.4, 32.0, 0.08)
				if rng.randf() < 0.35:
					_fx(fx, "sparks", Vector3(l2[k].x, y2[k] + 0.3, l2[k].y), 1.0, 14, 1.6, 200.0)
	# лавовые озёра
	for i in POOLS.size():
		var c: Vector2 = POOLS[i][0]
		var r: float = POOLS[i][1]
		var lvl: float = pool_lvls[i]
		var pm := lava_disc(Vector3(c.x, lvl, c.y), r + 2.5, 0.0, 36)
		pm.resource_name = "lava_pool_%d" % i
		var pmi := _inst(g, "LavaPool_%02d" % i, pm, Transform3D.IDENTITY)
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_light(lights, Vector3(c.x, lvl + 3.0, c.y), LAVA_COL, 2.6, r * 2.2 + 14.0, 0.08)
		_fx(fx, "sparks", Vector3(c.x, lvl + 0.3, c.y), 1.0, 16, 1.6, 200.0)
		if i % 3 == 0:
			_fx(fx, "smoke", Vector3(c.x, lvl + 2.0, c.y), 2.5, 8, 7.0, 500.0)
	# ров вокруг площади
	var moat := lava_disc(Vector3(0, VILLAGE_H - 1.8, 0), MOAT_R + 3.0, MOAT_R - 3.0, 96)
	moat.resource_name = "lava_moat"
	var mmi := _inst(g, "LavaMoat", moat, Transform3D.IDENTITY)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0
		_light(lights, Vector3(cos(a) * MOAT_R, VILLAGE_H + 0.8, sin(a) * MOAT_R), LAVA_COL, 1.6, 15.0, 0.08)
	# озеро лавы в кратере
	var crater := lava_disc(Vector3(VOLCANO.x, CRATER_FLOOR + 0.6, VOLCANO.y), 31.0, 0.0, 48)
	crater.resource_name = "lava_crater"
	var cmi := _inst(g, "CraterLava", crater, Transform3D.IDENTITY)
	cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cc := Vector3(VOLCANO.x, CRATER_FLOOR, VOLCANO.y)
	_light(lights, cc + Vector3(0, 14, 0), LAVA_COL, 10.0, 110.0, 0.06)
	_light(lights, cc + Vector3(0, 60, 0), Color(1.0, 0.35, 0.1), 6.0, 160.0, 0.05)
	_fx(fx, "smoke", cc + Vector3(0, 8, 0), 14.0, 40, 12.0, 2500.0)
	_fx(fx, "smoke", cc + Vector3(12, 4, -6), 9.0, 24, 10.0, 2500.0)
	_fx(fx, "sparks", cc + Vector3(0, 2, 0), 6.0, 160, 3.0, 1500.0)
	_fx(fx, "fire", cc + Vector3(-8, 1, 5), 4.0, 30, 1.2, 1200.0)
	_fx(fx, "fire", cc + Vector3(9, 1, -4), 3.5, 30, 1.2, 1200.0)
	# светящиеся трещины в земле
	var cracks := func() -> void:
		_draw_cracks(ZONES["magma_fields"][0], 80.0, 34, 51)
		_draw_cracks(ZONES["lizard_territory"][0], 70.0, 24, 52)
		_draw_cracks(VOLCANO + Vector2(0, 140), 70.0, 18, 53)
		_draw_cracks(ZONES["ashen_wasteland"][0], 70.0, 12, 54)
		_draw_cracks(ZONES["flame_caves"][0], 55.0, 12, 55)
		_draw_cracks(Vector2(-60, -120), 60.0, 10, 56)
		_draw_cracks(Vector2(60, -130), 60.0, 10, 57)
	var kmi := _wm(g, "GlowingCracks", cracks)
	kmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _draw_cracks(c: Vector2, radius: float, count: int, seed_value: int) -> void:
	rng.seed = seed_value
	for n in count:
		var a := rng.randf() * TAU
		var p := c + Vector2(cos(a), sin(a)) * sqrt(rng.randf()) * radius
		var heading := rng.randf() * TAU
		var w := rng.randf_range(0.35, 0.8)
		var steps := rng.randi_range(6, 13)
		var prev := p
		for s in steps:
			heading += rng.randf_range(-0.6, 0.6)
			var q := prev + Vector2(cos(heading), sin(heading)) * rng.randf_range(1.8, 3.2)
			if not is_inside(q.x, q.y) or path_f[_gid(q.x, q.y)] > 0.1 or lava_dist[_gid(q.x, q.y)] < 1.0 or q.length() < 80.0:
				break
			var d := (q - prev).normalized()
			var side := Vector2(-d.y, d.x)
			var w0 := w * (1.0 - float(s) / steps)
			var w1 := w * (1.0 - float(s + 1) / steps)
			var p0 := gp(prev.x - side.x * w0, prev.y - side.y * w0, 0.09)
			var p1 := gp(prev.x + side.x * w0, prev.y + side.y * w0, 0.09)
			var p2 := gp(q.x + side.x * w1, q.y + side.y * w1, 0.09)
			var p3 := gp(q.x - side.x * w1, q.y - side.y * w1, 0.09)
			up_quad("ember", p0, p1, p2, p3)
			if rng.randf() < 0.15 and s > 1:
				# ответвление
				var b := Vector2(cos(heading + 1.2), sin(heading + 1.2))
				var e := q + b * 3.0
				var bs := Vector2(-b.y, b.x) * w0 * 0.5
				up_quad("ember", gp(q.x - bs.x, q.y - bs.y, 0.09), gp(q.x + bs.x, q.y + bs.y, 0.09), gp(e.x, e.y, 0.09), gp(e.x, e.y, 0.09))
			prev = q


# ---------------------------------------------------------------- мосты

func w_bridges() -> void:
	var g := _group(world, "Bridges")
	var fn := func() -> void:
		var placed: Array[Vector2] = []
		for br: Array in bridges:
			var a: Vector2 = br[0]
			var b: Vector2 = br[1]
			var dir := (b - a).normalized()
			a -= dir * 2.0
			b += dir * 2.0
			var rl := _river_level_near((a + b) * 0.5)
			var ya := height_at(a.x, a.y)
			var yb := height_at(b.x, b.y)
			var rise := maxf(0.8, float(rl[1]) + 3.4 - (ya + yb) * 0.5)
			_draw_bridge(Vector3(a.x, ya, a.y), Vector3(b.x, yb, b.y), 7.0, rise, true)
			placed.append((a + b) * 0.5)
		# мостики через ров у площади
		for q in 4:
			var ang := q * PI * 0.5
			var d := Vector2(cos(ang), sin(ang))
			var a := d * (MOAT_R - 6.0)
			var b := d * (MOAT_R + 6.0)
			_draw_bridge(Vector3(a.x, VILLAGE_H, a.y), Vector3(b.x, VILLAGE_H, b.y), 6.0, 0.9, false)
		# природные каменные арки над реками (не на дорогах)
		for spot: Array in [[0, 0.42], [1, 0.58], [4, 0.5], [0, 0.72], [2, 0.5]]:
			var r: Array = river_pts[int(spot[0])]
			var line: PackedVector2Array = r[0]
			var ws: PackedFloat32Array = r[2]
			var k := int(float(spot[1]) * (line.size() - 1))
			var p := line[k]
			var far := true
			for q: Vector2 in placed:
				if q.distance_to(p) < 45.0:
					far = false
			if not far or p.length() > island_r(atan2(p.y, p.x)) - 25.0:
				continue
			var flow := (line[mini(k + 1, line.size() - 1)] - line[maxi(k - 1, 0)]).normalized()
			var nrm := Vector2(-flow.y, flow.x)
			var hl := ws[k] * 0.5 + 8.0
			var a := p - nrm * hl
			var b := p + nrm * hl
			var rl := _river_level_near(p)
			var ya := height_at(a.x, a.y)
			var yb := height_at(b.x, b.y)
			_draw_bridge(Vector3(a.x, ya, a.y), Vector3(b.x, yb, b.y), 5.5, maxf(1.0, float(rl[1]) + 4.0 - (ya + yb) * 0.5), true)
			placed.append(p)
			clearings.append([a, 6.0])
			clearings.append([b, 6.0])
		stats["bridges"] = placed.size() + 4
	_wm(g, "Bridges", fn)


## Мост от a до b (точки — верх настила у концов). natural — дикая каменная арка, иначе — кладка с перилами.
func _draw_bridge(a: Vector3, b: Vector3, width: float, rise: float, natural: bool) -> void:
	var n := 12
	var flat := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var side := Vector3(-flat.z, 0, flat.x)
	var pts: Array[Vector3] = []
	for k in n + 1:
		var t := float(k) / n
		pts.append(a.lerp(b, t) + Vector3(0, rise * sin(PI * t), 0))
	var mat := "rock_world" if natural else "stone"
	for k in n:
		var p0: Vector3 = pts[k]
		var p1: Vector3 = pts[k + 1]
		var d := (p1 - p0).normalized() * 0.12
		var t := (k + 0.5) / n
		wstrut(mat, p0 - d - Vector3(0, 0.45, 0), p1 + d - Vector3(0, 0.45, 0), width, 0.9)
		var depth := lerpf(5.0, 1.0, sin(PI * t)) if natural else lerpf(3.0, 0.6, sin(PI * t))
		m(mat).strut(p0 - d - Vector3(0, 0.9 + depth * 0.5, 0), p1 + d - Vector3(0, 0.9 + depth * 0.5, 0), width * (0.86 if natural else 0.92), depth)
		if natural:
			if rng.randf() < 0.6:
				for s: float in [-1.0, 1.0]:
					draw_rock("rock_world", p0 + side * s * width * 0.46 - Vector3(0, 0.6, 0), rng.randf_range(0.6, 1.3), 0.6, rng.randi(), 7, 4)
		else:
			for s: float in [-1.0, 1.0]:
				wstrut("stone", p0 - d + side * s * (width * 0.5 - 0.25) + Vector3(0, 0.35, 0), p1 + d + side * s * (width * 0.5 - 0.25) + Vector3(0, 0.35, 0), 0.5, 0.7)
	if not natural:
		for s: float in [-1.0, 1.0]:
			for e: Vector3 in [a, b]:
				m("stone").box(e + side * s * (width * 0.5 - 0.25) + Vector3(0, 0.6, 0), Vector3(0.7, 1.2, 0.7))


# ---------------------------------------------------------------- деревня

func _frame_at(ang_deg: float, r: float) -> Transform3D:
	var a := deg_to_rad(ang_deg)
	var p := Vector3(cos(a) * r, VILLAGE_H, sin(a) * r)
	return Transform3D(Basis(Vector3.UP, atan2(-p.x, -p.z)), p)


func w_village() -> void:
	var g := _group(world, "Village")
	var smi := _wm(g, "Streets", _draw_streets)
	smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wm(g, "Walls", _draw_walls)
	var fires := _group(g, "Fires")
	var brazier := _shared("brazier", mesh_brazier)
	var post := _shared("torch_post", mesh_torch_post)
	var bowl := _shared("fire_bowl", mesh_fire_bowl)
	# жаровни вокруг площади
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0
		var p := Vector3(cos(a) * 22.5, VILLAGE_H, sin(a) * 22.5)
		_place(fires, brazier, p, a, 1.0, Vector3(1.2, 1.4, 1.2), 0.7)
		_fire(fires, p + Vector3(0, 1.35, 0), 1.0, true, 2.0, 11.0)
	# столбы с огнём вдоль улиц
	for q in 4:
		var a := q * PI * 0.5
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x)
		for k in 3:
			var p := d * (40.0 + k * 10.0) + s * (4.3 if k % 2 == 0 else -4.3) + Vector3(0, VILLAGE_H, 0)
			_place(fires, post, p, a, 1.0, Vector3(0.5, 3.0, 0.5), 1.5)
			_fire(fires, p + Vector3(0, 3.12, 0), 0.6, false, 1.6, 11.0)
		# чаши огня у ворот снаружи
		for sg: float in [-1.0, 1.0]:
			var p := d * (WALL_R + 6.0) + s * sg * 6.5
			p.y = height_at(p.x, p.z)
			_place(fires, bowl, p, a, 1.1, Vector3(2.4, 1.5, 2.4), 0.75)
			_fire(fires, p + Vector3(0, 1.62, 0), 1.5, true, 2.6, 16.0)
	# огни на угловых башнях
	for q in 4:
		var a := deg_to_rad(45.0 + q * 90.0)
		var p := Vector3(cos(a) * WALL_R, VILLAGE_H + 14.1, sin(a) * WALL_R)
		_place(fires, bowl, p, a, 1.2)
		_fire(fires, p + Vector3(0, 1.75, 0), 1.8, true, 3.5, 24.0)
	_build_houses(_group(g, "Houses"))
	_build_workshops(g)


func _draw_streets() -> void:
	rng.seed = 2001
	var y := VILLAGE_H
	var r := 2.4
	m("stone").cyl(Vector3(0, y - 0.1, 0), Vector3(0, y + 0.1, 0), 2.5, 2.5, 8)
	while r < 26.5:
		var n := maxi(6, int(TAU * r / 1.7))
		var ph := rng.randf() * TAU
		for k in n:
			var a := ph + TAU * (k + 0.5) / n
			var arc := TAU * r / n
			mw("stone").box(Vector3(cos(a) * r, y + 0.03, sin(a) * r), Vector3(arc - 0.08, 0.16 + rng.randf_range(0.0, 0.04), 1.52),
				Vector3(0, -a - PI * 0.5, 0), rng.randf_range(0.8, 1.0), 0)
		r += 1.6
	for q in 4:
		var a := q * PI * 0.5
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x)
		var t := 35.6
		while t < 74.0:
			var lx := -3.2
			while lx < 3.15:
				var w := minf(rng.randf_range(0.8, 1.3), 3.2 - lx)
				var c := d * (t + 0.45) + s * (lx + w * 0.5) + Vector3(0, y + 0.04, 0)
				mw("stone").box(c, Vector3(0.86, 0.16 + rng.randf_range(0.0, 0.03), w - 0.07), Vector3(0, -a, 0), rng.randf_range(0.78, 1.0))
				lx += w
			for sg: float in [-1.0, 1.0]:
				m("stone_dark").box(d * (t + 0.45) + s * sg * 3.45 + Vector3(0, y + 0.08, 0), Vector3(0.9, 0.24, 0.3), Vector3(0, -a, 0))
			t += 0.92


func _draw_walls() -> void:
	var y0 := VILLAGE_H - 1.0
	var top := VILLAGE_H + 8.0
	var R := WALL_R
	var towers: Array[float] = []
	for gq in 4:
		towers.append(fposmod(gq * 90.0 - GATE_HALF, 360.0))
		towers.append(gq * 90.0 + GATE_HALF)
		towers.append(gq * 90.0 + 45.0)
	towers.sort()
	for i in towers.size():
		var a0 := towers[i]
		var a1 := towers[(i + 1) % towers.size()]
		if a1 < a0:
			a1 += 360.0
		if a1 - a0 < 20.0:
			continue
		var steps := int(ceil((a1 - a0) / 3.0))
		for k in steps:
			var aa := deg_to_rad(lerpf(a0, a1, (k + 0.5) / steps))
			var arc := deg_to_rad((a1 - a0) / steps) * R
			var rot := Vector3(0, -aa - PI * 0.5, 0)
			var c := Vector3(cos(aa) * R, (y0 + top) * 0.5, sin(aa) * R)
			mw("stone").box(c, Vector3(arc + 0.25, top - y0, 3.0), rot, rng.randf_range(0.85, 1.0), 0)
			_wc(c, Vector3(arc + 0.25, top - y0, 3.0), Basis.from_euler(rot))
			mw("stone").box(Vector3(cos(aa) * (R + 1.15), top + 0.65, sin(aa) * (R + 1.15)), Vector3(1.5, 1.3, 0.7), rot)
			mw("stone").box(Vector3(cos(aa) * (R - 1.3), top + 0.3, sin(aa) * (R - 1.3)), Vector3(arc + 0.25, 0.6, 0.4), rot)
			mw("stone_dark").box(Vector3(cos(aa) * (R + 1.55), y0 + 1.4, sin(aa) * (R + 1.55)), Vector3(arc + 0.3, 2.8, 0.5), rot)
	for a in towers:
		_draw_tower(deg_to_rad(a), int(round(a)) % 90 == 45)
	for gq in 4:
		_draw_gatehouse(gq * PI * 0.5)


func _draw_tower(a: float, open_top: bool) -> void:
	var c := Vector3(cos(a) * WALL_R, 0, sin(a) * WALL_R)
	var y0 := VILLAGE_H - 1.0
	var r := 4.6
	var top := VILLAGE_H + 13.0
	mw("stone").loft([rg(y0, r + 0.7, -1, c.x, c.z), rg(y0 + 2.2, r, -1, c.x, c.z), rg(top, r, -1, c.x, c.z)], 14)
	mw("stone").loft([rg(top, r, -1, c.x, c.z), rg(top + 0.8, r + 0.6, -1, c.x, c.z), rg(top + 1.1, r + 0.6, -1, c.x, c.z)], 14, {"cap_top": true})
	_wcyl(Vector3(c.x, y0, c.z), top + 1.1 - y0, r)
	for k in 10:
		var b := TAU * k / 10.0
		mw("stone").box(c + Vector3(cos(b) * (r + 0.3), top + 1.75, sin(b) * (r + 0.3)), Vector3(1.2, 1.3, 0.6), Vector3(0, -b - PI * 0.5, 0))
	# узкие светящиеся окна-бойницы
	for k in 3:
		var b := a + (k - 1) * 0.55
		for yy: float in [VILLAGE_H + 4.5, VILLAGE_H + 9.0]:
			m("glass_dark").box(c + Vector3(cos(b) * (r - 0.05), yy, sin(b) * (r - 0.05)), Vector3(0.32, 1.3, 0.3), Vector3(0, -b - PI * 0.5, 0))
	if not open_top:
		for k in 4:
			var b := TAU * (k + 0.5) / 4.0
			m("stone").box(c + Vector3(cos(b) * (r - 0.7), top + 1.9, sin(b) * (r - 0.7)), Vector3(0.6, 1.6, 0.6))
		m("slate").loft([rg(top + 2.6, r + 1.0, -1, c.x, c.z), rg(top + 2.95, r + 0.85, -1, c.x, c.z), rg(top + 10.0, 0.0, -1, c.x, c.z)], 14, {"cap_bottom": true})
		m("iron").cyl(c + Vector3(0, top + 9.8, 0), c + Vector3(0, top + 11.6, 0), 0.08, 0.02, 5)


func _draw_gatehouse(a: float) -> void:
	var d := Vector3(cos(a), 0, sin(a))
	var s := Vector3(-d.z, 0, d.x)
	var rot := Vector3(0, -a - PI * 0.5, 0)
	var c := d * WALL_R + Vector3(0, VILLAGE_H, 0)
	var half := WALL_R * sin(deg_to_rad(GATE_HALF))
	var open_h := 6.6
	mw("stone").box(c + Vector3(0, open_h + 2.4, 0), Vector3(half * 2.0, 4.8, 4.0), rot)
	_wc(c + Vector3(0, open_h + 2.4, 0), Vector3(half * 2.0, 4.8, 4.0), Basis.from_euler(rot))
	for k in 5:
		mw("stone").box(c + s * (-6.0 + k * 3.0) + d * 1.6 + Vector3(0, open_h + 5.45, 0), Vector3(1.5, 1.3, 0.7), rot)
	# арка над проёмом: клинья и заполнение углов
	var ac := c + Vector3(0, 2.6, 0)
	for side: float in [-1.0, 1.0]:
		var face := d * side * 2.05
		for k in 9:
			var phi := PI * (k + 0.5) / 9.0
			var p := ac + face + s * cos(phi) * 4.6 + Vector3(0, sin(phi) * 4.6, 0)
			var tg := -s * sin(phi) + Vector3.UP * cos(phi)
			_draw_arch_wedge(p, tg, d * side, Vector3(1.65, 1.2, 0.35), "stone_dark")
		var yy := 2.6
		while yy < open_h:
			var xin := sqrt(maxf(0.0, 16.0 - pow(yy + 0.25 - 2.6, 2.0)))
			var wd := 4.0 - xin
			if wd > 0.05:
				for sg: float in [-1.0, 1.0]:
					mw("stone").box(c + s * sg * (xin + wd * 0.5) + Vector3(0, yy + 0.25, 0) + d * side * 1.0, Vector3(wd, 0.5, 2.0), rot)
			yy += 0.5
	# открытые створки ворот (внутрь)
	for sg: float in [-1.0, 1.0]:
		var hinge := c - d * 1.6 + s * sg * 4.0
		var dir := (-d * cos(0.17) - s * sg * sin(0.17)).normalized()
		big_door(hinge, atan2(-dir.z, dir.x), 3.9, 6.3, "beam", "iron", 0.3)


func _draw_arch_wedge(p: Vector3, tangent: Vector3, normal: Vector3, size: Vector3, mat: String) -> void:
	var up := normal.cross(tangent).normalized()
	push(Transform3D(Basis(tangent, up, normal), p))
	m(mat).box(Vector3.ZERO, size)
	pop()


# ---------------------------------------------------------------- дома

func _fire_house_cfg(kind: int) -> Dictionary:
	var roof := {"ridge": "x", "tan": 0.8, "ov": 0.5, "gov": 0.35, "mat": "slate", "style": "shingle", "gable": "stone"}
	match kind:
		0:
			return {"name": "FireHouse_Cottage", "w": 6.4, "d": 5.0, "base": 0.4, "base_mat": "stone",
				"floors": [{"h": 3.0, "mat": "stone", "frame": false, "jetty": 0.0}], "roof": roof,
				"openings": [
					{"floor": 0, "wall": "front", "c": 0.0, "y": 0.0, "w": 1.1, "h": 2.2, "kind": "door"},
					{"floor": 0, "wall": "front", "c": -1.9, "y": 1.0, "w": 0.9, "h": 1.0, "kind": "window"},
					{"floor": 0, "wall": "front", "c": 1.9, "y": 1.0, "w": 0.9, "h": 1.0, "kind": "window"},
					{"floor": 0, "wall": "back", "c": 0.0, "y": 1.0, "w": 0.9, "h": 1.0, "kind": "window"},
					{"floor": 0, "wall": "right", "c": 0.0, "y": 1.0, "w": 0.8, "h": 0.9, "kind": "window"}],
				"chimney": {"pos": Vector3(-3.55, 0.0, -0.6), "size": Vector3(0.8, 0, 1.0), "top": 6.4},
				"lamps": [["front", -1.0, 2.65]], "decor": _decor_fire_house}
		1:
			var r1 := roof.duplicate()
			r1["ridge"] = "z"
			r1["tan"] = 0.85
			return {"name": "FireHouse_TwoStory", "w": 5.6, "d": 5.2, "base": 0.35, "base_mat": "stone",
				"floors": [{"h": 2.9, "mat": "stone", "frame": false, "jetty": 0.0}, {"h": 2.6, "mat": "stone", "frame": false, "jetty": 0.0}], "roof": r1,
				"openings": [
					{"floor": 0, "wall": "front", "c": -1.2, "y": 0.0, "w": 1.1, "h": 2.2, "kind": "door"},
					{"floor": 0, "wall": "front", "c": 1.3, "y": 1.0, "w": 1.0, "h": 1.0, "kind": "window"},
					{"floor": 0, "wall": "left", "c": 0.0, "y": 1.1, "w": 0.8, "h": 0.9, "kind": "window"},
					{"floor": 0, "wall": "right", "c": 0.0, "y": 1.1, "w": 0.8, "h": 0.9, "kind": "window"},
					{"floor": 1, "wall": "front", "c": -1.3, "y": 0.7, "w": 0.9, "h": 1.0, "kind": "window"},
					{"floor": 1, "wall": "front", "c": 1.3, "y": 0.7, "w": 0.9, "h": 1.0, "kind": "window"},
					{"floor": 1, "wall": "back", "c": 0.0, "y": 0.7, "w": 0.9, "h": 1.0, "kind": "window"},
					{"floor": 1, "wall": "left", "c": 0.0, "y": 0.7, "w": 0.8, "h": 0.9, "kind": "window"}],
				"chimney": {"pos": Vector3(1.4, 5.85, -1.5), "size": Vector3(0.6, 0, 0.6), "top": 9.0},
				"lamps": [["front", -0.05, 2.6]], "decor": _decor_fire_house}
		2:
			var r2 := roof.duplicate()
			r2["tan"] = 0.7
			return {"name": "FireHouse_Long", "w": 8.6, "d": 5.0, "base": 0.4, "base_mat": "stone",
				"floors": [{"h": 3.1, "mat": "stone", "frame": false, "jetty": 0.0}], "roof": r2,
				"openings": [
					{"floor": 0, "wall": "front", "c": -2.0, "y": 0.0, "w": 1.1, "h": 2.3, "kind": "door"},
					{"floor": 0, "wall": "front", "c": 0.6, "y": 1.0, "w": 1.0, "h": 1.0, "kind": "window"},
					{"floor": 0, "wall": "front", "c": 2.8, "y": 1.0, "w": 1.0, "h": 1.0, "kind": "window"},
					{"floor": 0, "wall": "back", "c": -2.0, "y": 1.0, "w": 0.9, "h": 1.0, "kind": "window"},
					{"floor": 0, "wall": "back", "c": 2.0, "y": 1.0, "w": 0.9, "h": 1.0, "kind": "window"},
					{"floor": 0, "wall": "left", "c": 0.0, "y": 1.0, "w": 0.8, "h": 0.9, "kind": "window"}],
				"chimney": {"pos": Vector3(2.4, 3.5, -0.9), "size": Vector3(0.7, 0, 0.7), "top": 6.6},
				"lamps": [["front", -3.1, 2.75]], "decor": _decor_fire_house}
	var r3 := roof.duplicate()
	r3["tan"] = 1.1
	return {"name": "FireHouse_Tower", "w": 5.0, "d": 5.0, "base": 0.4, "base_mat": "stone",
			"floors": [{"h": 2.8, "mat": "stone", "frame": false, "jetty": 0.0}, {"h": 2.6, "mat": "stone", "frame": false, "jetty": 0.0},
				{"h": 2.6, "mat": "stone", "frame": false, "jetty": 0.0}], "roof": r3,
			"openings": [
				{"floor": 0, "wall": "front", "c": 0.0, "y": 0.0, "w": 1.1, "h": 2.2, "kind": "door"},
				{"floor": 0, "wall": "right", "c": 0.0, "y": 1.0, "w": 0.8, "h": 0.9, "kind": "window"},
				{"floor": 1, "wall": "front", "c": 0.0, "y": 0.7, "w": 0.9, "h": 1.0, "kind": "window"},
				{"floor": 1, "wall": "left", "c": 0.0, "y": 0.7, "w": 0.8, "h": 0.9, "kind": "window"},
				{"floor": 2, "wall": "front", "c": -1.0, "y": 0.7, "w": 0.8, "h": 0.9, "kind": "window"},
				{"floor": 2, "wall": "front", "c": 1.0, "y": 0.7, "w": 0.8, "h": 0.9, "kind": "window"},
				{"floor": 2, "wall": "back", "c": 0.0, "y": 0.7, "w": 0.8, "h": 0.9, "kind": "window"},
				{"floor": 2, "wall": "right", "c": 0.0, "y": 0.7, "w": 0.8, "h": 0.9, "kind": "window"}],
			"lamps": [["front", -1.1, 2.6]], "decor": _decor_fire_house}


func _decor_fire_house() -> void:
	_set_floor(0)
	_log_pile(Vector3(_hx + 0.55, 0.0, -0.6), 3, 0.6)
	_col(Vector3(_hx + 0.55, 0.3, -0.6), Vector3(0.9, 0.6, 0.7))
	_inst(_decor_parent, "Barrel", _shared("barrel", mesh_barrel), T(Vector3(-_hx + 0.5, 0.0, _hz + 0.55), 0.5))
	_col(Vector3(-_hx + 0.5, 0.5, _hz + 0.55), Vector3(0.7, 1.0, 0.7))


func _build_houses(parent: Node3D) -> void:
	var variants: Array[Node3D] = []
	for k in 4:
		variants.append(build_house(_fire_house_cfg(k)))
	var spots: Array = []
	for q: float in [45.0, 135.0, 225.0, 315.0]:
		spots.append([q - 28.0, 46.0])
		spots.append([q + 28.0, 46.0])
		spots.append([q - 16.0, 59.0])
		spots.append([q + 16.0, 59.0])
		if q != 225.0:
			spots.append([q, 59.0])
		if q == 315.0:
			spots.append([q, 46.0])
	rng.seed = 4040
	var used := [false, false, false, false]
	for i in spots.size():
		var k := (i * 3 + rng.randi_range(0, 1)) % 4
		var node: Node3D
		if not used[k]:
			node = variants[k]
			used[k] = true
		else:
			node = variants[k].duplicate() as Node3D
		node.name = "House_%02d" % (i + 1)
		var f := _frame_at(float(spots[i][0]) + rng.randf_range(-2.0, 2.0), float(spots[i][1]))
		node.transform = f
		parent.add_child(node)
		clearings.append([Vector2(f.origin.x, f.origin.z), 6.0])
	for k in 4:
		if not used[k]:
			variants[k].free()
	stats["houses"] = spots.size()


# ---------------------------------------------------------------- кузница, рынок, склад, мастерская

func _build_workshops(g: Node3D) -> void:
	var smith := _frame_at(45.0, 47.0)
	_wm(g, "Blacksmith", func() -> void:
		push(smith)
		_draw_smithy()
		pop())
	var fx := _group(g, "WorkshopFX")
	var forge := smith * Vector3(-2.6, 1.25, -2.2)
	_fire(fx, forge, 0.8, false, 3.0, 12.0)
	_fx(fx, "sparks", forge + Vector3(0, 0.3, 0), 0.8, 30, 1.5, 200.0)
	_fx(fx, "smoke", smith * Vector3(-2.6, 6.8, -2.2), 1.2, 10, 6.0, 300.0)
	_light(fx, smith * Vector3(1.0, 2.5, 1.0), FIRE_COL, 1.2, 9.0, 0.1)
	var market := _frame_at(135.0, 46.0)
	_wm(g, "Market", func() -> void:
		push(market)
		_draw_market()
		pop())
	_light(fx, market * Vector3(0, 3.2, 0.5), FIRE_COL, 1.6, 14.0, 0.1)
	var brazier := _shared("brazier", mesh_brazier)
	for sx: float in [-4.0, 4.0]:
		var p := market * Vector3(sx, 0, 3.0)
		_place(fx, brazier, p, 0.0, 0.9, Vector3(1.2, 1.4, 1.2), 0.7)
		_fire(fx, p + Vector3(0, 1.22, 0), 0.9, false, 1.6, 10.0)
	var store := _frame_at(225.0, 47.0)
	_wm(g, "Storage", func() -> void:
		push(store)
		_draw_storage()
		pop())
	_light(fx, store * Vector3(0, 3.0, 0), FIRE_COL, 1.2, 10.0, 0.1)
	var craft := _frame_at(225.0, 59.0)
	_wm(g, "CraftingArea", func() -> void:
		push(craft)
		_draw_crafting()
		pop())
	_light(fx, craft * Vector3(0, 2.8, 0), FIRE_COL, 1.2, 10.0, 0.1)
	var pit := _shared("fire_pit", mesh_fire_pit)
	var pp := craft * Vector3(3.5, 0, 3.0)
	_place(fx, pit, pp, 0.0, 1.0)
	_fire(fx, pp + Vector3(0, 0.3, 0), 0.8, true, 1.6, 9.0)
	for f: Transform3D in [smith, market, store, craft]:
		clearings.append([Vector2(f.origin.x, f.origin.z), 8.0])


## Кузница: навес, горн с колпаком и трубой, меха, наковальня, стойка с оружием, точило, бочка, уголь.
func _draw_smithy() -> void:
	rng.seed = 5151
	mw("stone").box(Vector3(0, 0.1, 0), Vector3(9.4, 0.2, 7.4))
	mw("stone").box(Vector3(0, 1.9, -3.5), Vector3(9.4, 3.8, 0.5))
	_wc(Vector3(0, 1.9, -3.5), Vector3(9.4, 3.8, 0.5))
	mw("stone").box(Vector3(-4.5, 1.2, -1.0), Vector3(0.5, 2.4, 5.0))
	_wc(Vector3(-4.5, 1.2, -1.0), Vector3(0.5, 2.4, 5.0))
	for x: float in [-4.4, 0.0, 4.4]:
		m("beam").box(Vector3(x, 1.95, 3.4), Vector3(0.35, 3.9, 0.35))
		_wc(Vector3(x, 1.95, 3.4), Vector3(0.35, 3.9, 0.35))
	m("beam").box(Vector3(4.4, 2.2, -1.0), Vector3(0.35, 4.4, 0.35))
	m("beam").box(Vector3(0, 3.95, 3.4), Vector3(9.6, 0.3, 0.3))
	var ang := atan2(1.0, 7.8)
	m("slate").box(Vector3(0, 4.5, 0), Vector3(10.2, 0.18, 8.4), Vector3(ang, 0, 0))
	for k in 8:
		var z := -3.6 + k * 1.05
		m("slate").box(Vector3(0, 4.62 - z * tan(ang), z), Vector3(10.3, 0.07, 0.5), Vector3(ang + 0.06, 0, 0), rng.randf_range(0.75, 0.95))
	for x: float in [-4.4, -1.5, 1.5, 4.4]:
		m("beam").box(Vector3(x, 4.3, 0), Vector3(0.22, 0.25, 8.0), Vector3(ang, 0, 0))
	# горн
	var f := Vector3(-2.6, 0, -2.2)
	mw("stone").box(f + Vector3(0, 0.55, 0), Vector3(2.8, 1.1, 2.0))
	_wc(f + Vector3(0, 0.55, 0), Vector3(2.8, 1.1, 2.0))
	for sx: float in [-1.0, 1.0]:
		m("stone").box(f + Vector3(sx * 1.35, 1.2, 0), Vector3(0.15, 0.25, 2.0))
	for k in 14:
		sphere("ember", f + Vector3(rng.randf_range(-1.0, 1.0), 1.15, rng.randf_range(-0.7, 0.7)), rng.randf_range(0.12, 0.2), 5, 3, 0.6)
	for sx: float in [-1.0, 1.0]:
		m("stone").box(f + Vector3(sx * 1.25, 1.85, -0.85), Vector3(0.25, 1.5, 0.25))
	mw("stone").loft([rg(2.6, 1.7, 1.25, f.x, f.z), rg(3.7, 0.65, 0.55, f.x, f.z)], 4, {"phase": PI * 0.25, "cap_bottom": true})
	mw("stone").box(f + Vector3(0, 5.2, 0), Vector3(0.95, 3.2, 0.95))
	m("stone").box(f + Vector3(0, 6.85, 0), Vector3(1.15, 0.2, 1.15))
	# меха
	m("leather").box(f + Vector3(1.95, 0.95, 0.3), Vector3(0.9, 0.3, 1.2), Vector3(0, 0, 0.25))
	m("wood").box(f + Vector3(1.95, 1.12, 0.3), Vector3(0.95, 0.06, 1.25), Vector3(0, 0, 0.25))
	m("wood").strut(f + Vector3(2.3, 1.2, 0.3), f + Vector3(2.9, 1.45, 0.3), 0.06)
	# наковальня и молот
	var an := Vector3(0.8, 0, 0.4)
	m("wood").cyl(an + Vector3(0, 0.2, 0), an + Vector3(0, 0.6, 0), 0.38, 0.34, 9)
	m("iron").box(an + Vector3(0, 0.67, 0), Vector3(0.36, 0.14, 0.5))
	m("iron").box(an + Vector3(0, 0.78, 0), Vector3(0.22, 0.12, 0.34))
	m("iron").box(an + Vector3(0, 0.9, 0), Vector3(0.32, 0.14, 0.76))
	m("iron").cyl(an + Vector3(0, 0.92, 0.37), an + Vector3(0, 0.94, 0.78), 0.11, 0.01, 6)
	_wcyl(an, 1.0, 0.42)
	m("wood").cyl(an + Vector3(0.05, 0.98, -0.1), an + Vector3(0.5, 1.0, -0.3), 0.025, 0.025, 5)
	m("iron").box(an + Vector3(0.05, 1.02, -0.1), Vector3(0.1, 0.1, 0.22), Vector3(0, 0.4, 0))
	# стойка с оружием у задней стены
	var wr := Vector3(2.2, 0.2, -3.0)
	m("beam").box(wr + Vector3(0, 0.1, 0.15), Vector3(2.5, 0.12, 0.35))
	m("beam").box(wr + Vector3(0, 1.55, 0), Vector3(2.5, 0.1, 0.2))
	for sx: float in [-1.2, 1.2]:
		m("beam").box(wr + Vector3(sx, 0.85, 0.05), Vector3(0.12, 1.7, 0.12))
	for k in 4:
		push(Transform3D(Basis(Vector3.RIGHT, -0.14) * Basis(Vector3(0, 0, 1), PI * 0.5), wr + Vector3(-0.9 + k * 0.6, 0.38, 0.18)))
		sword("steel", "iron" if k % 2 == 0 else "brass", "leather", 1.15 + k * 0.08, 0.0 if k % 2 == 0 else 0.1)
		pop()
	# точильный камень
	var gs := Vector3(3.2, 0.2, 1.4)
	for sx: float in [-0.3, 0.3]:
		m("beam").strut(gs + Vector3(sx, 0, -0.35), gs + Vector3(sx, 0.85, 0), 0.08)
		m("beam").strut(gs + Vector3(sx, 0, 0.35), gs + Vector3(sx, 0.85, 0), 0.08)
	m("stone").cyl(gs + Vector3(-0.1, 0.85, 0), gs + Vector3(0.1, 0.85, 0), 0.45, 0.45, 12)
	m("iron").cyl(gs + Vector3(-0.38, 0.85, 0), gs + Vector3(0.38, 0.85, 0), 0.04, 0.04, 6)
	_wc(gs + Vector3(0, 0.6, 0), Vector3(0.8, 1.3, 1.0))
	# бочка для закалки
	var qb := Vector3(-0.4, 0.2, 2.2)
	m("wood").loft([rg(0, 0.42, -1, qb.x, qb.z), rg(0.4, 0.48, -1, qb.x, qb.z), rg(0.8, 0.43, -1, qb.x, qb.z)], 12, {"cap_bottom": true})
	m("dark").cyl(Vector3(qb.x, 0.92, qb.z), Vector3(qb.x, 0.95, qb.z), 0.41, 0.41, 12)
	for y: float in [0.15, 0.65]:
		ring_tube("iron", Vector3(qb.x, 0.2 + y, qb.z), Vector3.RIGHT, Vector3.BACK, 0.47, 0.02, 14, 4)
	_wcyl(Vector3(qb.x, 0.2, qb.z), 0.8, 0.48)
	# куча угля
	for k in 14:
		sphere("charcoal", Vector3(-3.6 + rng.randf_range(-0.6, 0.6), 0.25, 1.6 + rng.randf_range(-0.6, 0.6)), rng.randf_range(0.18, 0.3), 5, 3, 0.6)
	# инструменты на стене
	for k in 4:
		var x := -0.8 + k * 0.45
		m("iron").strut(Vector3(x, 2.7, -3.2), Vector3(x + 0.05, 1.9, -3.2), 0.04)
		m("iron").box(Vector3(x + 0.05, 1.85, -3.2), Vector3(0.14, 0.1, 0.06))


func _crate(c: Vector3, s: float, yaw: float) -> void:
	m("planks").box(c, Vector3(s, s, s), Vector3(0, yaw, 0), rng.randf_range(0.8, 1.0), 0)
	for y: float in [-0.38, 0.38]:
		m("beam").box(c + Vector3(0, y * s, 0), Vector3(s + 0.03, 0.08, s + 0.03), Vector3(0, yaw, 0))


func _barrel(c: Vector3) -> void:
	m("wood").loft([rg(c.y, 0.36, -1, c.x, c.z), rg(c.y + 0.45, 0.42, -1, c.x, c.z), rg(c.y + 0.9, 0.36, -1, c.x, c.z)], 12, {"cap_bottom": true, "cap_top": true})
	for y: float in [0.12, 0.78]:
		ring_tube("iron", c + Vector3(0, y, 0), Vector3.RIGHT, Vector3.BACK, 0.4, 0.02, 14, 4)


func _sack(c: Vector3) -> void:
	sphere("canvas", c + Vector3(0, 0.3, 0), 0.35, 8, 4, 0.9)
	m("rope").cyl(c + Vector3(0, 0.58, 0), c + Vector3(0, 0.7, 0), 0.08, 0.06, 6)


func _stall(p: Vector3, yaw: float, cloth: String, goods: int) -> void:
	push(T(p, yaw))
	for sx: float in [-1.35, 1.35]:
		m("beam").box(Vector3(sx, 1.15, 1.0), Vector3(0.14, 2.3, 0.14))
		m("beam").box(Vector3(sx, 1.35, -1.0), Vector3(0.14, 2.7, 0.14))
	m("wood").box(Vector3(0, 0.5, 0.75), Vector3(2.8, 1.0, 0.6), Vector3.ZERO, 0.9, 0)
	m("planks").box(Vector3(0, 1.03, 0.75), Vector3(2.95, 0.06, 0.7), Vector3.ZERO, 1.0, 0)
	_wc(Vector3(0, 0.55, 0.75), Vector3(2.95, 1.1, 0.7))
	# полосатый навес с фестонами
	for col in 6:
		var x0 := -1.6 + col * 0.533
		var x1 := x0 + 0.533
		var rows: Array = []
		for i in 5:
			var t := i / 4.0
			var z := lerpf(-1.15, 1.6, t)
			var y := lerpf(2.78, 2.2, t) - 0.08 * sin(t * PI)
			rows.append(PackedVector3Array([Vector3(x0, y, z), Vector3(x1, y, z)]))
		var tip := 2.2 - 0.18
		rows.append(PackedVector3Array([Vector3(x0, 2.2, 1.6), Vector3(x1, 2.2, 1.6)]))
		rows.append(PackedVector3Array([Vector3(x0 + 0.06, tip, 1.62), Vector3(x1 - 0.06, tip, 1.62)]))
		m(cloth if col % 2 == 0 else "canvas").sheet(rows)
	match goods:
		0:
			for k in 5:
				var x := -1.1 + k * 0.55
				m("clay").loft([rg(1.06, 0.1, -1, x, 0.75), rg(1.25, 0.16, -1, x, 0.75), rg(1.42, 0.08, -1, x, 0.75), rg(1.48, 0.1, -1, x, 0.75)], 8, {"cap_bottom": true})
			_sack(Vector3(-1.0, 0, -0.4))
			_sack(Vector3(-0.3, 0, -0.6))
		1:
			for k in 3:
				push(Transform3D(Basis(Vector3.UP, 0.1 * k) * Basis(Vector3.RIGHT, -PI * 0.5), Vector3(-0.9 + k * 0.1, 1.08, 0.55 + k * 0.12)))
				sword("steel", "brass", "leather", 1.0, 0.08)
				pop()
			_shield(Vector3(1.0, 1.45, 0.9), Vector3(0.0, 0.3, 1.0).normalized())
			_helmet(Vector3(0.9, 1.06, 0.6), Vector3(0, 0.4, 0))
		2:
			for k in 6:
				gem("crystal_glow" if k % 2 == 0 else "gem_red", Vector3(-1.1 + k * 0.42, 1.06, 0.7 + (k % 2) * 0.15), 0.09)
			coin_pile(Vector3(0.6, 1.06, 0.6), 0.18, 0.1)
			_crate(Vector3(-0.9, 0.35, -0.5), 0.7, 0.2)
		_:
			_barrel(Vector3(-0.8, 0, -0.5))
			_barrel(Vector3(0.1, 0, -0.6))
			for k in 4:
				var o := Vector3(0, 1.17 + (k / 2) * 0.2, 0.55 + (k % 2) * 0.22)
				m("cloth_red" if k % 2 == 0 else "cloth_blue").cyl(o + Vector3(-1.2, 0, 0), o + Vector3(-0.2, 0, 0), 0.1, 0.1, 8)
	pop()


func _draw_market() -> void:
	rng.seed = 5252
	mw("stone").box(Vector3(0, 0.05, 0), Vector3(16.0, 0.12, 9.0))
	_stall(Vector3(-5.8, 0, 0.6), 0.35, "cloth_red", 0)
	_stall(Vector3(-2.0, 0, -1.4), 0.1, "cloth_blue", 1)
	_stall(Vector3(2.0, 0, -1.4), -0.1, "cloth_red", 2)
	_stall(Vector3(5.8, 0, 0.6), -0.35, "cloth_blue", 3)
	for k in 5:
		_crate(Vector3(rng.randf_range(-7.0, 7.0), 0.35, rng.randf_range(2.6, 3.4)), 0.65, rng.randf() * 0.6)
	_barrel(Vector3(-7.4, 0, -2.0))
	_barrel(Vector3(7.4, 0, -2.2))
	_sack(Vector3(-7.0, 0, -1.2))
	_wcyl(Vector3(-7.4, 0, -2.0), 0.9, 0.42)
	_wcyl(Vector3(7.4, 0, -2.2), 0.9, 0.42)


func _draw_storage() -> void:
	rng.seed = 5353
	mw("stone").box(Vector3(0, 0.1, 0), Vector3(10.4, 0.2, 7.4))
	mw("stone").box(Vector3(0, 2.0, -3.5), Vector3(10.4, 4.0, 0.5))
	_wc(Vector3(0, 2.0, -3.5), Vector3(10.4, 4.0, 0.5))
	for sx: float in [-1.0, 1.0]:
		mw("stone").box(Vector3(sx * 5.0, 2.0, -0.6), Vector3(0.5, 4.0, 6.0))
		_wc(Vector3(sx * 5.0, 2.0, -0.6), Vector3(0.5, 4.0, 6.0))
		m("beam").box(Vector3(sx * 4.9, 2.1, 3.3), Vector3(0.35, 4.2, 0.35))
	var ang := atan2(1.0, 7.8)
	m("slate").box(Vector3(0, 4.6, 0), Vector3(11.2, 0.2, 8.4), Vector3(ang, 0, 0))
	m("beam").box(Vector3(0, 4.15, 3.3), Vector3(10.4, 0.3, 0.3))
	# штабеля ящиков, бочки, мешки
	for k in 7:
		var x := -4.0 + k * 1.05
		var h := rng.randi_range(1, 3)
		for j in h:
			_crate(Vector3(x, 0.6 + j * 0.85, -2.6 + rng.randf_range(-0.05, 0.05)), 0.82, rng.randf_range(-0.08, 0.08))
	_wc(Vector3(-0.85, 1.5, -2.6), Vector3(7.8, 2.8, 0.9))
	for k in 5:
		_barrel(Vector3(-4.0 + k * 0.9, 0.2, -0.8))
	_wc(Vector3(-2.2, 0.65, -0.8), Vector3(4.6, 0.9, 0.9))
	for k in 6:
		_sack(Vector3(1.6 + (k % 3) * 0.75, 0.2 + (k / 3) * 0.45, -0.6 + (k % 2) * 0.3))
	# изгородь двора
	for k in 9:
		var x := -5.0 + k * 1.25
		m("beam").box(Vector3(x, 0.6, 4.6), Vector3(0.12, 1.2, 0.12))
	for y: float in [0.45, 0.95]:
		m("beam").box(Vector3(-2.5, y, 4.6), Vector3(5.2, 0.1, 0.08))
		m("beam").box(Vector3(3.6, y, 4.6), Vector3(2.8, 0.1, 0.08))


func _draw_crafting() -> void:
	rng.seed = 5454
	# навес из парусины
	for sx: float in [-3.0, 3.0]:
		for sz: float in [-2.0, 2.0]:
			m("beam").box(Vector3(sx, 1.4, sz), Vector3(0.16, 2.8, 0.16))
	var rows: Array = []
	for i in 6:
		var z := lerpf(-2.3, 2.3, i / 5.0)
		var row := PackedVector3Array()
		for k in 7:
			var x := lerpf(-3.3, 3.3, k / 6.0)
			row.append(Vector3(x, 2.85 - 0.25 * sin(PI * i / 5.0) * sin(PI * k / 6.0) * -1.0, z))
		rows.append(row)
	m("canvas").sheet(rows)
	# верстаки с инструментами
	for bx: float in [-1.6, 1.6]:
		m("planks").box(Vector3(bx, 0.9, -0.4), Vector3(2.2, 0.1, 0.9), Vector3.ZERO, 1.0, 0)
		for lx: float in [-0.95, 0.95]:
			for lz: float in [-0.35, 0.35]:
				m("beam").box(Vector3(bx + lx, 0.43, -0.4 + lz), Vector3(0.1, 0.86, 0.1))
		_wc(Vector3(bx, 0.48, -0.4), Vector3(2.2, 0.96, 0.9))
		m("steel").box(Vector3(bx - 0.4, 0.97, -0.5), Vector3(0.6, 0.01, 0.14), Vector3(0, 0.3, 0))
		m("wood").box(Vector3(bx - 0.12, 0.99, -0.42), Vector3(0.14, 0.05, 0.08), Vector3(0, 0.3, 0))
		m("wood").cyl(Vector3(bx + 0.4, 0.97, -0.2), Vector3(bx + 0.75, 0.97, -0.3), 0.02, 0.02, 5)
		m("iron").box(Vector3(bx + 0.4, 0.99, -0.2), Vector3(0.08, 0.08, 0.16), Vector3(0, 0.3, 0))
		for k in 3:
			m("planks").box(Vector3(bx + rng.randf_range(-0.5, 0.5), 0.98 + k * 0.03, -0.75), Vector3(1.0, 0.03, 0.2), Vector3(0, rng.randf_range(-0.1, 0.1), 0), 0.9, 0)
	# козлы с доской
	var sh := Vector3(-2.0, 0, 1.4)
	for sx: float in [-0.6, 0.6]:
		m("beam").strut(sh + Vector3(sx, 0, -0.3), sh + Vector3(sx, 0.7, 0), 0.07)
		m("beam").strut(sh + Vector3(sx, 0, 0.3), sh + Vector3(sx, 0.7, 0), 0.07)
	m("beam").box(sh + Vector3(0, 0.72, 0), Vector3(1.5, 0.1, 0.1))
	m("planks").box(sh + Vector3(0.2, 0.8, 0), Vector3(2.6, 0.06, 0.3), Vector3(0, 0.1, 0), 1.0, 0)
	# брёвна и рама для сушки кожи
	_log_pile(Vector3(1.8, 0.0, 1.6), 3, 1.4)
	_wc(Vector3(1.8, 0.35, 1.6), Vector3(1.0, 0.7, 1.4))
	var lr := Vector3(4.2, 0, -1.0)
	for sz: float in [-0.7, 0.7]:
		m("beam").box(lr + Vector3(0, 1.0, sz), Vector3(0.1, 2.0, 0.1))
	m("beam").box(lr + Vector3(0, 1.95, 0), Vector3(0.1, 0.1, 1.6))
	m("beam").box(lr + Vector3(0, 0.25, 0), Vector3(0.1, 0.1, 1.6))
	var hide: Array = []
	for i in 4:
		var y := lerpf(1.85, 0.35, i / 3.0)
		hide.append(PackedVector3Array([lr + Vector3(0.02, y, -0.6), lr + Vector3(0.05, y, 0.0), lr + Vector3(0.02, y, 0.6)]))
	m("leather").sheet(hide)


# ---------------------------------------------------------------- портал в центре

func w_portal() -> void:
	var g := _group(world, "Portal")
	g.set_script(load(SDIR + "portal_fx.gd"))
	var cy := VILLAGE_H + 1.35 + 7.3
	_wm(g, "PortalStructure", _draw_portal)
	# поверхность портала
	var disc := MeshInstance3D.new()
	disc.name = "PortalSurface"
	var q := QuadMesh.new()
	q.size = Vector2(12.4, 12.4)
	q.material = mats["portal"]
	disc.mesh = q
	disc.position = Vector3(0, cy, 0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(disc)
	# столб света — ориентир с любой точки острова
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var a := PI * k / 3.0
		var sd := Vector3(cos(a), 0, sin(a)) * 3.5
		var y0 := cy + 7.5
		var y1 := y0 + 170.0
		var v := [[-sd + Vector3(0, y0, 0), Vector2(0, 0)], [sd + Vector3(0, y0, 0), Vector2(1, 0)], [sd + Vector3(0, y1, 0), Vector2(1, 1)], [-sd + Vector3(0, y1, 0), Vector2(0, 1)]]
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.set_uv(v[i][1])
			st.set_normal(Vector3(-sd.z, 0, sd.x).normalized())
			st.add_vertex(v[i][0])
	st.set_material(mats["beam"])
	var beam := MeshInstance3D.new()
	beam.name = "LightBeam"
	beam.mesh = st.commit()
	beam.mesh.resource_name = "portal_beam"
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(beam)
	# свет портала
	var pl := _light(g, Vector3(0, cy, 0), Color(1.0, 0.62, 0.22), 8.0, 55.0, 0.0)
	pl.name = "PortalLight"
	pl.remove_from_group("fire_lights")
	_light(g, Vector3(0, VILLAGE_H + 2.5, 0), Color(1.0, 0.5, 0.18), 3.0, 22.0, 0.05)
	_fx(g, "sparks", Vector3(0, cy - 3.0, 0), 2.0, 70, 2.2, 400.0)
	_fx(g, "fire", Vector3(0, cy - 6.4, 0), 1.4, 20, 1.0, 300.0)
	# парящие рунные камни
	var orbit := Node3D.new()
	orbit.name = "Orbit"
	orbit.position = Vector3(0, cy, 0)
	g.add_child(orbit)
	var rs := _shared("rune_stone", func() -> ArrayMesh:
		m("obsidian").loft([rg(-0.9, 0.0), rg(-0.2, 0.5, 0.4), rg(0.3, 0.45, 0.35), rg(1.0, 0.0)], 6)
		for k in 6:
			var a := TAU * k / 6.0
			m("rune_glow").box(Vector3(sin(a) * 0.43, 0.05, cos(a) * 0.36), Vector3(0.08, 0.35, 0.08), Vector3(0, a, 0))
		return finish("rune_stone"))
	for k in 6:
		var a := TAU * k / 6.0
		_inst(orbit, "RuneStone_%d" % k, rs, T(Vector3(cos(a) * 10.5, 1.5 * sin(a * 2.0), sin(a) * 10.5), a, 1.2))
	# зона входа в портал
	var area := Area3D.new()
	area.name = "PortalTrigger"
	area.position = Vector3(0, cy, 0)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = Vector3(10.0, 11.0, 3.0)
	cs.shape = bs
	area.add_child(cs)
	g.add_child(area)
	clearings.append([Vector2.ZERO, 30.0])


func _draw_portal() -> void:
	rng.seed = 3100
	var y := VILLAGE_H
	var tiers := [[12.5, 0.45, "stone_dark"], [10.6, 0.9, "stone"], [8.7, 1.35, "obsidian"]]
	for t: Array in tiers:
		mw(String(t[2])).loft([rg(y - 0.3, float(t[0])), rg(y + float(t[1]), float(t[0]))], 32, {"cap_top": true})
	# пологая коллизия платформы, чтобы на неё можно было зайти
	var pts := PackedVector3Array()
	for k in 24:
		var a := TAU * k / 24.0
		pts.append(Vector3(cos(a) * 12.6, y - 0.3, sin(a) * 12.6))
		pts.append(Vector3(cos(a) * 8.6, y + 1.35, sin(a) * 8.6))
	var cvx := ConvexPolygonShape3D.new()
	cvx.points = pts
	wshapes.append([Transform3D.IDENTITY, cvx])
	# кольца и руны на ярусах
	ring_tube("rune_glow", Vector3(0, y + 0.92, 0), Vector3.RIGHT, Vector3.BACK, 10.15, 0.05, 72, 4)
	ring_tube("rune_glow", Vector3(0, y + 1.37, 0), Vector3.RIGHT, Vector3.BACK, 8.0, 0.05, 64, 4)
	ring_tube("gold", Vector3(0, y + 0.47, 0), Vector3.RIGHT, Vector3.BACK, 12.5, 0.06, 72, 4)
	for k in 24:
		var a := TAU * (k + 0.5) / 24.0
		var r := Vector3(cos(a), 0, sin(a))
		var t := Vector3(-sin(a), 0, cos(a))
		glyph("rune_glow", r * 9.65 + Vector3(0, y + 0.91, 0), t, r, 0.55)
	for k in 12:
		var a := TAU * (k + 0.5) / 12.0
		var r := Vector3(cos(a), 0, sin(a))
		var t := Vector3(-sin(a), 0, cos(a))
		glyph("rune_glow", r * 7.0 + Vector3(0, y + 1.36, 0), t, r, 0.7)
	# чёрные стоячие камни с рунами
	for k in 12:
		var a := TAU * (k + 0.5) / 12.0
		var p := Vector3(cos(a) * 15.0, y, sin(a) * 15.0)
		push(Transform3D(Basis(Vector3.UP, atan2(-p.x, -p.z)) * Basis(Vector3.RIGHT, rng.randf_range(-0.05, 0.05)), p))
		m("obsidian").loft([rg(-0.4, 0.8, 0.55), rg(3.2, 0.65, 0.45), rg(4.0 + rng.randf_range(0.0, 0.8), 0.22, 0.18)], 4, {"phase": PI * 0.25, "cap_top": true})
		glyph("rune_glow", Vector3(0, 2.4, 0.5), Vector3.RIGHT, Vector3.UP, 0.6)
		glyph("rune_glow", Vector3(0, 1.4, 0.56), Vector3.RIGHT, Vector3.UP, 0.5)
		_wc(Vector3(0, 2.0, 0), Vector3(1.4, 4.6, 1.0))
		pop()
	# вертикальное кольцо из 16 камней
	var cy := y + 1.35 + 7.3
	var R := 6.6
	for k in 16:
		var phi := TAU * (k + 0.5) / 16.0
		var c := Vector3(cos(phi) * R, cy + sin(phi) * R, 0)
		var rot := Vector3(0, 0, phi + PI * 0.5)
		m("stone_dark").box(c, Vector3(2.75, 1.7, 1.9), rot, rng.randf_range(0.85, 1.0))
		_wc(c, Vector3(2.75, 1.7, 1.9), Basis.from_euler(rot))
		var rd := Vector3(cos(phi), sin(phi), 0)
		var tg := Vector3(-sin(phi), cos(phi), 0)
		glyph("rune_glow", c + Vector3(0, 0, 0.96), rd, tg, 0.85)
		glyph("rune_glow", c - Vector3(0, 0, 0.96), tg, rd, 0.85)
	for z: float in [0.97, -0.97]:
		ring_tube("gold", Vector3(0, cy, z), Vector3.RIGHT, Vector3.UP, R - 0.85, 0.09, 48, 4)
		ring_tube("gold", Vector3(0, cy, z), Vector3.RIGHT, Vector3.UP, R + 0.85, 0.09, 56, 4)
	# замковый камень с огненным знаком
	m("obsidian").box(Vector3(0, cy + R + 1.25, 0), Vector3(1.8, 1.6, 2.2))
	m("obsidian").loft([rg(cy + R + 2.0, 0.6, 0.8), rg(cy + R + 3.6, 0.0)], 4, {"phase": PI * 0.25})
	for z: float in [1.12, -1.12]:
		var s := 1.0 if z > 0 else -1.0
		var b := m("rune_glow")
		var o := Vector3(0, cy + R + 1.2, z)
		b.tri(o + Vector3(-0.45 * s, -0.55, 0), o + Vector3(0.45 * s, -0.55, 0), o + Vector3(0, 0.6, 0))
	# опоры
	for sx: float in [-1.0, 1.0]:
		mw("stone_dark").box(Vector3(sx * 5.4, y + 2.0, 0), Vector3(1.8, 2.0, 2.6), Vector3(0, 0, -sx * 0.3))
		_wc(Vector3(sx * 5.4, y + 2.0, 0), Vector3(1.8, 2.0, 2.6), Basis.from_euler(Vector3(0, 0, -sx * 0.3)))


# ---------------------------------------------------------------- врата подземелья

func w_dungeon() -> void:
	var g := _group(world, "DungeonGate")
	_wm(g, "GateStructure", func() -> void:
		push(Transform3D(Basis.IDENTITY, DG))
		_draw_dungeon()
		pop())
	var guard := _shared("guardian_statue", mesh_guardian)
	for sx: float in [-1.0, 1.0]:
		var p := DG + Vector3(sx * 21.0, -0.8, 7.0)
		_place(g, guard, p, 0.0, 1.6)
		var s1 := BoxShape3D.new()
		s1.size = Vector3(9.6, 3.6, 9.6)
		wshapes.append([Transform3D(Basis.IDENTITY, p + Vector3(0, 1.4, 0.5)), s1])
		var s2 := BoxShape3D.new()
		s2.size = Vector3(6.5, 15.0, 5.0)
		wshapes.append([Transform3D(Basis.IDENTITY, p + Vector3(0, 11.0, 0.5)), s2])
	var bowl := _shared("fire_bowl", mesh_fire_bowl)
	for sx: float in [-1.0, 1.0]:
		for z: float in [17.0, 31.0]:
			var p := DG + Vector3(sx * 9.0, 5.2, z)
			_place(g, bowl, p, 0.0, 1.4)
			_fire(g, p + Vector3(0, 2.05, 0), 2.6, true, 4.0, 30.0)
	# огни на колоннах у входа и в глубине
	for sx: float in [-1.0, 1.0]:
		var p := DG + Vector3(sx * 12.5, 31.6, 1.5)
		_place(g, bowl, p, 0.0, 1.5)
		_fire(g, p + Vector3(0, 2.2, 0), 3.2, true, 5.0, 40.0)
	_light(g, DG + Vector3(0, 7.0, -12.0), Color(1.0, 0.32, 0.08), 6.0, 26.0, 0.12)
	_light(g, DG + Vector3(0, 12.0, 2.0), Color(1.0, 0.45, 0.15), 3.0, 30.0, 0.1)
	_fx(g, "smoke", DG + Vector3(0, 18.0, -10.0), 3.0, 12, 8.0, 900.0)
	_fx(g, "sparks", DG + Vector3(0, 2.0, -14.0), 1.5, 30, 2.0, 300.0)
	var area := Area3D.new()
	area.name = "DungeonEntrance"
	area.set_script(load(SDIR + "trigger_area.gd"))
	area.set("target", "volcano_dungeon")
	area.position = DG + Vector3(0, 9.0, -9.0)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = Vector3(16.0, 16.0, 8.0)
	cs.shape = bs
	area.add_child(cs)
	g.add_child(area)


func _draw_dungeon() -> void:
	rng.seed = 6161
	var FL := 1.5
	# каменная скала, в которой вырублены врата
	for b: Array in [[-30.0, -9.0, -3.0, 54.0], [9.0, 30.0, -3.0, 54.0], [-9.0, 9.0, 21.0 + FL, 54.0]]:
		var x0: float = b[0]
		var x1: float = b[1]
		var y0: float = b[2]
		var y1: float = b[3]
		mw("rock_world").box(Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, -14.5), Vector3(x1 - x0, y1 - y0, 23.0))
		_wc(Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, -14.5), Vector3(x1 - x0, y1 - y0, 23.0))
	mw("rock_world").box(Vector3(0, 10.0, -22.5), Vector3(18.0, 26.0, 7.0))
	# резной фасад из тёмного камня
	for b: Array in [[-23.0, -9.0, 0.0, 44.0], [9.0, 23.0, 0.0, 44.0], [-9.0, 9.0, 21.0 + FL, 44.0]]:
		var x0: float = b[0]
		var x1: float = b[1]
		var y0: float = b[2]
		var y1: float = b[3]
		mw("stone_dark").box(Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, -2.0), Vector3(x1 - x0, y1 - y0, 2.0), Vector3.ZERO, 0.9)
	mw("stone_dark").box(Vector3(0, 44.8, -1.6), Vector3(48.0, 1.6, 3.0))
	mw("stone_dark").box(Vector3(0, 46.2, -2.0), Vector3(40.0, 1.2, 2.4))
	# дикие скалы вокруг, чтобы фасад врастал в гору
	for k in 16:
		var side := -1.0 if k % 2 == 0 else 1.0
		var p: Vector3
		if k < 8:
			p = Vector3(side * rng.randf_range(26.0, 36.0), rng.randf_range(0.0, 40.0), rng.randf_range(-20.0, -4.0))
		else:
			p = Vector3(rng.randf_range(-30.0, 30.0), rng.randf_range(48.0, 56.0), rng.randf_range(-22.0, -6.0))
		draw_rock("rock_world", p, rng.randf_range(7.0, 13.0), 0.8, 7000 + k, 8, 5)
	# тоннель: пол, тёмная глубина и багровое свечение
	mw("stone_dark").box(Vector3(0, FL - 0.5, -8.0), Vector3(18.0, 1.0, 22.0))
	_wc(Vector3(0, FL - 0.5, -8.0), Vector3(18.0, 1.0, 22.0))
	m("dark").box(Vector3(0, FL + 10.0, -18.6), Vector3(18.0, 21.0, 0.4))
	m("crystal_glow").box(Vector3(0, FL + 5.5, -18.3), Vector3(7.0, 11.0, 0.1))
	m("dark").box(Vector3(0, FL + 6.0, -18.2), Vector3(5.2, 12.0, 0.1))
	for k in 10:
		var x := rng.randf_range(-8.0, 8.0)
		m("ember").box(Vector3(x, FL + 0.02, rng.randf_range(-17.0, -4.0)), Vector3(rng.randf_range(0.15, 0.35), 0.04, rng.randf_range(1.0, 3.0)), Vector3(0, rng.randf_range(-0.6, 0.6), 0))
	# платформа и ступени (с пологой коллизией)
	mw("stone_dark").box(Vector3(0, (FL - 2.0) * 0.5, 1.5), Vector3(30.0, FL + 2.0, 7.0))
	_wc(Vector3(0, (FL - 2.0) * 0.5, 1.5), Vector3(30.0, FL + 2.0, 7.0))
	for k in range(1, 6):
		var top := FL - 0.3 * k
		mw("stone_dark").box(Vector3(0, (top - 2.0) * 0.5, 5.0 + 0.9 * (k - 0.5)), Vector3(26.0, top + 2.0, 0.9))
	var ramp_a := Vector3(0, FL - 0.4, 5.0)
	var ramp_b := Vector3(0, -0.4, 9.5)
	var x := (ramp_b - ramp_a).normalized()
	var yv := x.cross(Vector3.RIGHT).normalized()
	_wc((ramp_a + ramp_b) * 0.5, Vector3(26.0, 0.8, ramp_a.distance_to(ramp_b)), Basis(Vector3.RIGHT, yv, Vector3.RIGHT.cross(yv)))
	# косяки и арка из клиньев обсидиана
	for sx: float in [-1.0, 1.0]:
		m("obsidian").box(Vector3(sx * 10.3, FL + 10.5, -0.2), Vector3(2.6, 21.0, 2.6))
		_wc(Vector3(sx * 10.3, FL + 10.5, -0.2), Vector3(2.6, 21.0, 2.6))
		for k in 5:
			glyph("rune_glow", Vector3(sx * 10.3, FL + 3.0 + k * 3.8, 1.12), Vector3.RIGHT, Vector3.UP, 1.3)
	var ac := Vector3(0, FL + 21.0, -0.2)
	for k in 13:
		var phi := PI * (k + 0.5) / 13.0
		var c := ac + Vector3(cos(phi) * 10.3, sin(phi) * 10.3, 0)
		var big := k == 6
		m("obsidian").box(c, Vector3(2.7, 3.2 if big else 2.6, 3.2 if big else 2.6), Vector3(0, 0, phi - PI * 0.5))
	# огненный знак в тимпане
	var sc := Vector3(0, FL + 25.0, -0.95)
	ring_tube("rune_glow", sc, Vector3.RIGHT, Vector3.UP, 3.6, 0.16, 40, 4)
	ring_tube("rune_glow", sc, Vector3.RIGHT, Vector3.UP, 4.3, 0.08, 44, 4)
	var fb := m("rune_glow")
	fb.tri(sc + Vector3(-1.6, -2.2, 0.02), sc + Vector3(1.6, -2.2, 0.02), sc + Vector3(0, 2.6, 0.02))
	fb.tri(sc + Vector3(-1.9, -1.6, 0.02), sc + Vector3(-0.6, -1.0, 0.02), sc + Vector3(-1.5, 1.2, 0.02))
	fb.tri(sc + Vector3(0.6, -1.0, 0.02), sc + Vector3(1.9, -1.6, 0.02), sc + Vector3(1.5, 1.2, 0.02))
	m("dark").tri(sc + Vector3(-0.6, -2.0, 0.04), sc + Vector3(0.6, -2.0, 0.04), sc + Vector3(0, 0.4, 0.04))
	for k in 14:
		glyph("rune_glow", Vector3(-19.5 + k * 3.0, 38.5, -0.95), Vector3.RIGHT, Vector3.UP, 1.4)
	# колонны перед вратами
	for sx: float in [-1.0, 1.0]:
		var px := sx * 13.5
		mw("stone_dark").box(Vector3(px, FL + 1.0, 3.0), Vector3(6.0, 2.0, 6.0))
		mw("stone_dark").box(Vector3(px, FL + 15.0, 3.0), Vector3(4.0, 26.0, 4.0))
		mw("stone_dark").box(Vector3(px, FL + 28.8, 3.0), Vector3(6.0, 1.6, 6.0))
		_wc(Vector3(px, FL + 15.0, 3.0), Vector3(6.0, 31.0, 6.0))
		for k in 6:
			glyph("rune_glow", Vector3(px, FL + 5.0 + k * 3.6, 5.03), Vector3.RIGHT, Vector3.UP, 1.4)
		# огненная эмблема на капители
		var e := Vector3(px, FL + 28.8, 6.03)
		m("rune_glow").tri(e + Vector3(-0.7, -0.6, 0), e + Vector3(0.7, -0.6, 0), e + Vector3(0, 0.75, 0))
	# полуоткрытые огромные створки
	big_door(Vector3(-9.0, FL, -2.5), deg_to_rad(40.0), 8.7, 20.5, "obsidian", "iron", 0.9)
	big_door(Vector3(9.0, FL, -2.5), deg_to_rad(140.0), 8.7, 20.5, "obsidian", "iron", 0.9)
	for sx: float in [-1.0, 1.0]:
		var hinge := Vector3(sx * 9.0, FL, -2.5)
		var yaw := deg_to_rad(40.0 if sx < 0 else 140.0)
		var along_door := Vector3(cos(yaw), 0, -sin(yaw))
		var nrm := Vector3(sin(yaw), 0, cos(yaw))
		var bx := along_door
		if nrm.z < 0.0:
			nrm = -nrm
			bx = -along_door
		for k in 3:
			glyph("rune_glow", hinge + along_door * 4.3 + Vector3(0, 5.0 + k * 5.0, 0) + nrm * 0.52, bx, Vector3.UP, 1.6)
	# цепи
	for sx: float in [-1.0, 1.0]:
		big_chain(Vector3(sx * 13.5, FL + 29.0, 5.2), Vector3(sx * 19.0, 0.6, 14.0), 1.1, 0.14, 1.2)
		m("stone_dark").box(Vector3(sx * 19.0, 0.4, 14.0), Vector3(1.6, 1.0, 1.6))
		ring_tube("iron", Vector3(sx * 19.0, 1.05, 14.0), Vector3.RIGHT, Vector3.UP, 0.5, 0.1, 10, 4)
		big_chain(Vector3(sx * 10.3, FL + 20.0, 1.3), Vector3(sx * 23.0, FL + 36.0, -0.5), 0.9, 0.12, 2.5)
	big_chain(Vector3(-10.3, FL + 18.5, 1.4), Vector3(10.3, FL + 18.5, 1.4), 1.0, 0.13, 3.6)
	# колонны под чаши огня вдоль подхода
	for sx: float in [-1.0, 1.0]:
		for zz: float in [17.0, 31.0]:
			mw("stone_dark").box(Vector3(sx * 9.0, 2.0, zz), Vector3(1.6, 6.4, 1.6))
			mw("stone_dark").box(Vector3(sx * 9.0, -0.2, zz), Vector3(2.4, 1.2, 2.4))
			_wc(Vector3(sx * 9.0, 2.0, zz), Vector3(1.8, 6.4, 1.8))
			glyph("rune_glow", Vector3(sx * 9.0, 3.0, zz + 0.82), Vector3.RIGHT, Vector3.UP, 0.8)


# ---------------------------------------------------------------- пещеры

func w_caves() -> void:
	var g := _group(world, "FlameCaves")
	var crystal := _shared("crystals_glow", func() -> ArrayMesh: return mesh_crystals(1, "crystal_glow"))
	var crystal2 := _shared("crystals_glow_b", func() -> ArrayMesh: return mesh_crystals(4, "crystal_glow"))
	for i in caves.size():
		var cv: Array = caves[i]
		_faces = PackedVector3Array()
		_wm(g, "Cave_%d" % (i + 1), func() -> void: _draw_cave(cv))
		var cs := ConcavePolygonShape3D.new()
		cs.set_faces(_faces)
		cs.backface_collision = true
		wshapes.append([Transform3D.IDENTITY, cs])
		var e: Vector2 = cv[0]
		var dir: Vector2 = cv[1]
		var length: float = cv[2]
		var side := Vector2(-dir.y, dir.x)
		rng.seed = 7700 + i
		for k in 7:
			var t := rng.randf_range(0.15, 0.95)
			var sg := -1.0 if k % 2 == 0 else 1.0
			var p := e + dir * length * t + side * sg * rng.randf_range(4.0, 5.3)
			_place(g, crystal if k % 3 != 0 else crystal2, Vector3(p.x, cave_floor(cv, t) - 0.1, p.y), rng.randf() * TAU, rng.randf_range(1.0, 1.8))
		for t: float in [0.35, 0.8]:
			var p := e + dir * length * t
			_light(g, Vector3(p.x, cave_floor(cv, t) + 3.5, p.y), Color(1.0, 0.45, 0.15), 2.8, 15.0, 0.12)
		var endp := e + dir * (length - 3.0)
		var lp := lava_disc(Vector3(endp.x, cave_floor(cv, 1.0) + 0.06, endp.y), 2.6, 0.0, 16)
		lp.resource_name = "cave_lava_%d" % i
		_inst(g, "CaveLava_%d" % (i + 1), lp, Transform3D.IDENTITY)
		_fx(g, "sparks", Vector3(endp.x, cave_floor(cv, 1.0) + 0.3, endp.y), 0.8, 12, 1.5, 150.0)
		_light(g, Vector3(e.x, cave_floor(cv, 0.0) + 2.0, e.y) - Vector3(dir.x, 0, dir.y) * 2.0, FIRE_COL, 1.5, 10.0, 0.2)


func _draw_cave(cv: Array) -> void:
	var e: Vector2 = cv[0]
	var dir: Vector2 = cv[1]
	var length: float = cv[2]
	var nz := FastNoiseLite.new()
	nz.seed = int(e.x * 7.0 + e.y)
	nz.frequency = 0.15
	var steps := int(length / 3.0)
	var arc := 14
	var side := Vector3(-dir.y, 0, dir.x)
	var inner: Array = []
	var outer: Array = []
	var centers: Array[Vector3] = []
	for i in steps + 1:
		var t := float(i) / steps
		var p2 := e + dir * length * t
		var ctr := Vector3(p2.x, cave_floor(cv, t) + 1.2, p2.y)
		centers.append(ctr)
		var mouth := 1.0 + 0.25 * (1.0 - smoothstep(0.0, 0.25, t))
		var ri := PackedVector3Array()
		var ro := PackedVector3Array()
		for k in arc + 1:
			var a := lerpf(-0.3, PI + 0.3, float(k) / arc)
			var r := 7.0 * mouth * (1.0 + 0.16 * nz.get_noise_2d(i * 10.0, k * 10.0))
			var off := side * cos(a) + Vector3.UP * sin(a)
			ri.append(ctr + off * r)
			ro.append(ctr + off * (r + 3.5 + 1.5 * nz.get_noise_2d(i * 10.0 + 500.0, k * 10.0)))
		inner.append(ri)
		outer.append(ro)
	for i in steps:
		for k in arc:
			var ri0: PackedVector3Array = inner[i]
			var ri1: PackedVector3Array = inner[i + 1]
			var ro0: PackedVector3Array = outer[i]
			var ro1: PackedVector3Array = outer[i + 1]
			var c := (centers[i] + centers[i + 1]) * 0.5
			_oquad("rock_world", ri0[k], ri0[k + 1], ri1[k + 1], ri1[k], c, true)
			_oquad("rock_world", ro0[k], ro0[k + 1], ro1[k + 1], ro1[k], c, false)
	# край входа и задняя стена
	var r0: PackedVector3Array = inner[0]
	var o0: PackedVector3Array = outer[0]
	var rl: PackedVector3Array = inner[steps]
	var ol: PackedVector3Array = outer[steps]
	var d3 := Vector3(dir.x, 0, dir.y)
	for k in arc:
		_oquad("rock_world", r0[k], r0[k + 1], o0[k + 1], o0[k], centers[0] + d3 * 5.0, true)
		_oquad("rock_world", rl[k], rl[k + 1], ol[k + 1], ol[k], centers[steps] - d3 * 5.0, true)
		var cb := centers[steps] + Vector3(0, 1.0, 0)
		var n := -d3
		var b := m("rock_world")
		if (rl[k + 1] - rl[k]).cross(cb - rl[k]).dot(n) > 0.0:
			b.tri(rl[k], rl[k + 1], cb, 0.7)
			_faces.append_array([rl[k], rl[k + 1], cb])
		else:
			b.tri(rl[k], cb, rl[k + 1], 0.7)
			_faces.append_array([rl[k], cb, rl[k + 1]])


## Четырёхугольник, повёрнутый лицом к точке toward (или от неё) + грани для коллизии.
func _oquad(mat: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, toward: Vector3, facing: bool) -> void:
	var nrm := (b - a).cross(c - a)
	var want := (toward - a) if facing else (a - toward)
	if nrm.dot(want) < 0.0:
		var t := b
		b = d
		d = t
	m(mat).quad(a, b, c, d, rng.randf_range(0.6, 0.85))
	_faces.append_array([a, b, c, a, c, d])


# ---------------------------------------------------------------- зоны

func w_zones() -> void:
	var g := _group(world, "SpawnZones")
	var zone_script := load(SDIR + "spawn_zone.gd")
	for z: Array in SPAWN_ZONES:
		var key: String = z[0]
		var zc: Vector2 = ZONES[key][0]
		var zr: float = ZONES[key][1]
		var node := Node3D.new()
		node.name = String(z[1]).replace(" ", "")
		node.set_script(zone_script)
		node.position = gp(zc.x, zc.y)
		node.set("zone_name", z[1])
		node.set("enemy_type", z[2])
		node.set("radius", zr * 0.7)
		node.set("max_enemies", z[3])
		g.add_child(node)
		var pts: Array[Vector3] = []
		if key == "flame_caves":
			for cv: Array in caves:
				for t: float in [0.3, 0.62, 0.88]:
					var p: Vector2 = (cv[0] as Vector2) + (cv[1] as Vector2) * float(cv[2]) * t
					pts.append(Vector3(p.x, cave_floor(cv, t) + 0.1, p.y))
		else:
			pts = _spawn_points(zc, zr * 0.62, 10, 8800 + key.length() * 31)
		for i in pts.size():
			var mk := Marker3D.new()
			mk.name = "SpawnPoint_%02d" % (i + 1)
			mk.position = pts[i] - node.position
			node.add_child(mk)
			clearings.append([Vector2(pts[i].x, pts[i].z), 5.0])
		stats["spawn_" + key] = pts.size()
		clearings.append([zc, zr * (0.22 if key == "burning_forest" else 0.42)])
	_landmarks(_group(world, "Landmarks"))


func _spawn_points(c: Vector2, r: float, n: int, seed_value: int) -> Array[Vector3]:
	rng.seed = seed_value
	var out: Array[Vector3] = []
	var tries := 0
	while out.size() < n and tries < 4000:
		tries += 1
		var a := rng.randf() * TAU
		var p := c + Vector2(cos(a), sin(a)) * sqrt(rng.randf()) * r
		if not ground_ok(p, 7.0, 0.3, 0.86, false):
			continue
		var ok := true
		for q in out:
			if Vector2(q.x, q.z).distance_to(p) < 12.0:
				ok = false
				break
		if ok:
			out.append(Vector3(p.x, height_at(p.x, p.y) + 0.1, p.y))
	return out


func _landmarks(g: Node3D) -> void:
	var tower := _shared("abandoned_watchtower", mesh_watchtower)
	var column := [_shared("ruin_column_0", func() -> ArrayMesh: return mesh_column(0)), _shared("ruin_column_1", func() -> ArrayMesh: return mesh_column(1)),
		_shared("ruin_column_2", func() -> ArrayMesh: return mesh_column(2))]
	var wallr := [_shared("ruin_wall_0", func() -> ArrayMesh: return mesh_wall_ruin(0)), _shared("ruin_wall_1", func() -> ArrayMesh: return mesh_wall_ruin(1))]
	var statue := _shared("broken_statue", mesh_statue_ruin)
	var skel := [_shared("beast_skeleton_0", func() -> ArrayMesh: return mesh_ribcage(0)), _shared("beast_skeleton_1", func() -> ArrayMesh: return mesh_ribcage(1))]
	var obs := [_shared("crystals_obsidian_0", func() -> ArrayMesh: return mesh_crystals(0, "obsidian")), _shared("crystals_obsidian_2", func() -> ArrayMesh: return mesh_crystals(2, "obsidian"))]
	# нагорье грифонов: скалы-шпили и брошенная башня
	var hl: Vector2 = ZONES["griffin_highlands"][0]
	_wm(g, "Highlands_Spires", func() -> void:
		for k in 10:
			var p := _find_spot(hl, 30.0, 95.0, 1300 + k, 8.0, 0.6)
			if p == Vector3.INF:
				continue
			var h := rng.randf_range(16.0, 40.0)
			var r := rng.randf_range(3.0, 6.0)
			draw_spire(p, h, r, 1400 + k)
			_wcyl(p - Vector3(0, 2, 0), h * 0.7, r * 0.75)
			clearings.append([Vector2(p.x, p.z), r + 3.0]))
	_tower_at(g, tower, _find_spot(hl, 25.0, 60.0, 1501, 8.0, 0.9))
	# земли огненных ящеров: каменные арки и обсидиан
	var lz: Vector2 = ZONES["lizard_territory"][0]
	_wm(g, "Lizard_Arches", func() -> void:
		for k in 3:
			var p := _find_spot(lz, 25.0, 70.0, 1600 + k, 6.0, 0.8)
			if p == Vector3.INF:
				continue
			var yaw := rng.randf() * PI
			var ax := Vector3(cos(yaw), 0, sin(yaw))
			var span := rng.randf_range(9.0, 14.0)
			var peak := rng.randf_range(10.0, 15.0)
			for sg: float in [-1.0, 1.0]:
				var pts := PackedVector3Array()
				for i in 7:
					var a := PI * 0.5 * i / 6.0
					var q := p + ax * sg * span * cos(a) + Vector3(0, peak * sin(a) - 2.0, 0)
					pts.append(q)
				taper("rock_world", pts, 3.4, 2.1, 7, 0.8)
				_wcyl(p + ax * sg * span - Vector3(0, 2, 0), peak * 0.6, 3.0)
			draw_rock("rock_world", p + Vector3(0, peak - 1.0, 0), 2.6, 0.7, 1700 + k, 8, 5)
			clearings.append([Vector2(p.x, p.z), span + 4.0]))
	rng.seed = 1800
	for k in 22:
		var p := _find_spot(lz, 10.0, 80.0, 1800 + k, 3.0, 0.75)
		if p != Vector3.INF:
			_place(g, obs[k % 2], p, rng.randf() * TAU, rng.randf_range(1.0, 2.4))
	# поля магмовых зверей: огромные валуны, жерла, дымы
	var mf: Vector2 = ZONES["magma_fields"][0]
	var vents: Array[Vector3] = []
	_wm(g, "Magma_Boulders", func() -> void:
		for k in 12:
			var p := _find_spot(mf, 30.0, 88.0, 1900 + k, 5.0, 0.7)
			if p == Vector3.INF:
				continue
			var r := rng.randf_range(3.0, 7.0)
			draw_rock("rock_world", p, r, rng.randf_range(0.5, 0.8), 2000 + k, 9, 6)
			_wsph(p + Vector3(0, r * 0.15, 0), r * 0.8)
			clearings.append([Vector2(p.x, p.z), r + 2.0])
		for k in 4:
			var p := _find_spot(mf, 15.0, 70.0, 2100 + k, 6.0, 0.85)
			if p == Vector3.INF:
				continue
			draw_vent(p, 2.2, 2200 + k)
			vents.append(p)
			clearings.append([Vector2(p.x, p.z), 5.0]))
	# пепельная пустошь: скелеты гигантов и жерла
	var aw: Vector2 = ZONES["ashen_wasteland"][0]
	for k in 3:
		var p := _find_spot(aw, 20.0, 75.0, 2300 + k, 6.0, 0.85)
		if p == Vector3.INF:
			continue
		var s := rng.randf_range(3.0, 4.2)
		_place(g, skel[k % 2], p - Vector3(0, 0.4, 0), rng.randf() * TAU, s)
		_wsph(p + Vector3(0, 1.0 * s * 0.5, 0), 1.6 * s * 0.6)
		clearings.append([Vector2(p.x, p.z), 5.0 * s * 0.5 + 3.0])
	_wm(g, "Wasteland_Vents", func() -> void:
		for k in 5:
			var p := _find_spot(aw, 10.0, 80.0, 2400 + k, 6.0, 0.85)
			if p == Vector3.INF:
				continue
			draw_vent(p, 1.8, 2500 + k)
			vents.append(p)
			clearings.append([Vector2(p.x, p.z), 4.0]))
	var vfx := _group(g, "VentFX")
	for p in vents:
		_fx(vfx, "smoke", p + Vector3(0, 0.5, 0), 3.0, 14, 9.0, 1200.0)
		_fx(vfx, "sparks", p + Vector3(0, 0.3, 0), 1.0, 12, 1.5, 200.0)
		_light(vfx, p + Vector3(0, 1.5, 0), LAVA_COL, 1.8, 10.0, 0.15)
	# древние руины: колоннада, стены, разбитые статуи, башня
	var ru: Vector2 = ZONES["ancient_ruins"][0]
	rng.seed = 2600
	var yaw0 := rng.randf() * PI
	var ax := Vector2(cos(yaw0), sin(yaw0))
	var ay := Vector2(-ax.y, ax.x)
	for i in 5:
		for sg: float in [-1.0, 1.0]:
			var p2 := ru + ax * (i - 2) * 7.0 + ay * sg * 8.0
			if not ground_ok(p2, 4.0, 0.02, 0.7, false):
				continue
			_place(g, column[(i + int(sg > 0)) % 3], gp(p2.x, p2.y, -0.1), yaw0 + rng.randf() * 0.3, 1.2, Vector3(1.7, 6.0, 1.7), 3.0)
	for k in 5:
		var p := _find_spot(ru, 18.0, 50.0, 2700 + k, 4.0, 0.8)
		if p != Vector3.INF:
			_place(g, wallr[k % 2], p - Vector3(0, 0.1, 0), rng.randf() * TAU, 1.0, Vector3(9.0, 3.0, 1.2), 1.5)
			clearings.append([Vector2(p.x, p.z), 6.0])
	var sp := gp(ru.x, ru.y)
	_place(g, statue, sp, yaw0, 1.4, Vector3(2.4, 2.6, 2.4), 1.3)
	clearings.append([ru, 24.0])
	_tower_at(g, tower, _find_spot(ru, 26.0, 50.0, 2801, 6.0, 0.9))
	# ещё одна башня у дороги к полям магмы
	_tower_at(g, tower, _find_spot(Vector2(-110, 185), 10.0, 25.0, 2901, 6.0, 0.9))


func _tower_at(g: Node3D, mesh: ArrayMesh, p: Vector3) -> void:
	if p == Vector3.INF:
		return
	var yaw := rng.randf() * TAU
	_place(g, mesh, p - Vector3(0, 0.2, 0), yaw, 1.0)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var off := Basis(Vector3.UP, yaw) * Vector3(sx * 1.5, 0, sz * 1.5)
			var s := BoxShape3D.new()
			s.size = Vector3(0.35, 11.0, 0.35)
			wshapes.append([Transform3D(Basis.IDENTITY, p + off + Vector3(0, 5.5, 0)), s])
	clearings.append([Vector2(p.x, p.z), 5.0])
	stats["watchtowers"] = int(stats.get("watchtowers", 0)) + 1


# ---------------------------------------------------------------- лес, кусты, трава, камни

func _bucket(mesh: ArrayMesh, t: Transform3D, vis: float, shadow: bool) -> void:
	var key := "%s|%d|%d" % [mesh.resource_name, int(floor(t.origin.x / 125.0)), int(floor(t.origin.z / 125.0))]
	if not buckets.has(key):
		buckets[key] = [mesh, [], vis, shadow]
	(buckets[key][1] as Array).append(t)


func _flush_buckets(parent: Node3D) -> void:
	var keys := buckets.keys()
	keys.sort()
	for key: String in keys:
		var b: Array = buckets[key]
		var ts: Array = b[1]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = b[0]
		mm.instance_count = ts.size()
		for i in ts.size():
			mm.set_instance_transform(i, ts[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = key.replace("|", "_").replace("-", "m")
		mmi.multimesh = mm
		mmi.visibility_range_end = b[2]
		mmi.visibility_range_end_margin = 30.0
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if b[3] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi)
	buckets = {}


func _upright(pos: Vector3, yaw: float, s: float, tilt: float) -> Transform3D:
	var tb := Basis(Vector3(cos(yaw * 1.7), 0, sin(yaw * 1.7)), tilt) * Basis(Vector3.UP, yaw)
	return Transform3D(tb.scaled(Vector3(s, s, s)), pos)


func w_scatter() -> void:
	var g := _group(world, "Nature")
	var trees: Array[ArrayMesh] = []
	for v in 6:
		trees.append(_shared("burnt_tree_%d" % v, func() -> ArrayMesh: return mesh_tree(v)))
	var bushes: Array[ArrayMesh] = []
	for v in 3:
		bushes.append(_shared("charred_bush_%d" % v, func() -> ArrayMesh: return mesh_bush(v)))
	var grass: Array[ArrayMesh] = []
	for v in 3:
		grass.append(_shared("ash_grass_%d" % v, func() -> ArrayMesh: return mesh_grass(v)))
	var rocks: Array[ArrayMesh] = []
	for v in 5:
		rocks.append(_shared("boulder_%d" % v, func() -> ArrayMesh: return mesh_rock(v)))
	var obs: Array[ArrayMesh] = [_shared("crystals_obsidian_0", func() -> ArrayMesh: return mesh_crystals(0, "obsidian")),
		_shared("crystals_obsidian_2", func() -> ArrayMesh: return mesh_crystals(2, "obsidian"))]
	var trunk_shape := CylinderShape3D.new()
	trunk_shape.radius = 0.45
	trunk_shape.height = 7.0
	var cells := {}
	var tree_pts: Array[Vector2] = []
	# густой горящий лес
	var fc: Vector2 = ZONES["burning_forest"][0]
	var fr: float = ZONES["burning_forest"][1]
	rng.seed = 31
	var count := 0
	for i in 16000:
		if count >= 1450:
			break
		var a := rng.randf() * TAU
		var p := fc + Vector2(cos(a), sin(a)) * sqrt(rng.randf()) * (fr + 10.0)
		var w := zone_w(p, "burning_forest")
		if rng.randf() > w * 1.3:
			continue
		if not ground_ok(p, 6.0, 0.02, 0.72) or not _spaced(cells, p, 3.3):
			continue
		_add_tree(trees, p, rng.randi_range(0, 5), trunk_shape, true)
		tree_pts.append(p)
		count += 1
	# редкие деревья по всему острову, сломанные — в пустоши
	rng.seed = 32
	var others := 0
	for i in 9000:
		var p := Vector2(rng.randf_range(-440, 440), rng.randf_range(-500, 440))
		var h := height_at(p.x, p.y)
		if h > 70.0:
			continue
		var d := 0.035 + 0.3 * zone_w(p, "ashen_wasteland") + 0.06 * zone_w(p, "ancient_ruins")
		d *= 1.0 - 0.85 * zone_w(p, "magma_fields")
		d *= 1.0 - zone_w(p, "burning_forest")
		if rng.randf() > d:
			continue
		if not ground_ok(p, 6.0, 0.02, 0.75) or not _spaced(cells, p, 4.0):
			continue
		var v := rng.randi_range(0, 5)
		if zone_w(p, "ashen_wasteland") > 0.3:
			v = 2 if rng.randf() < 0.5 else 5
		_add_tree(trees, p, v, trunk_shape, false)
		tree_pts.append(p)
		others += 1
	stats["trees"] = count + others
	# кусты
	rng.seed = 33
	var nb := 0
	for i in 9000:
		var p: Vector2
		if i < 6000:
			var a := rng.randf() * TAU
			p = fc + Vector2(cos(a), sin(a)) * sqrt(rng.randf()) * (fr + 15.0)
			if rng.randf() > zone_w(p, "burning_forest") + 0.1:
				continue
		else:
			p = Vector2(rng.randf_range(-440, 440), rng.randf_range(-500, 440))
			if rng.randf() > 0.25 or height_at(p.x, p.y) > 80.0:
				continue
		if not ground_ok(p, 4.0, 0.02, 0.7) or not _spaced(cells, p, 1.3, false):
			continue
		var t := _upright(gp(p.x, p.y, -0.05), rng.randf() * TAU, rng.randf_range(0.8, 1.8), rng.randf_range(0.0, 0.12))
		_bucket(bushes[rng.randi_range(0, 2)], t, 260.0, false)
		nb += 1
	stats["bushes"] = nb
	# пепельная трава
	rng.seed = 34
	var ng := 0
	for i in 16000:
		var p := Vector2(rng.randf_range(-440, 440), rng.randf_range(-500, 440))
		var h := height_at(p.x, p.y)
		if h > 110.0 or rng.randf() > 0.55 + 0.45 * maxf(zone_w(p, "burning_forest"), zone_w(p, "ashen_wasteland")):
			continue
		if not ground_ok(p, 2.5, 0.25, 0.65, false):
			continue
		var t := _upright(gp(p.x, p.y, -0.02), rng.randf() * TAU, rng.randf_range(0.8, 1.6), 0.0)
		_bucket(grass[rng.randi_range(0, 2)], t, 120.0, false)
		ng += 1
	stats["grass"] = ng
	# валуны
	rng.seed = 35
	var nr := 0
	for i in 5000:
		if nr >= 750:
			break
		var p := Vector2(rng.randf_range(-450, 450), rng.randf_range(-510, 450))
		if not ground_ok(p, 3.0, 0.02, 0.55):
			continue
		var s := 0.3 + pow(rng.randf(), 3.0) * 3.4
		var pos := gp(p.x, p.y, -0.15 * s)
		var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), pos)
		_bucket(rocks[rng.randi_range(0, 4)], t, 900.0, s > 1.0)
		if s > 1.3:
			_wsph(pos + Vector3(0, 0.2 * s, 0), s * 0.75)
		nr += 1
	stats["rocks"] = nr
	# обсидиан у лавы
	rng.seed = 36
	var no := 0
	for i in 2000:
		if no >= 170:
			break
		var r: Array = river_pts[rng.randi_range(0, river_pts.size() - 1)]
		var line: PackedVector2Array = r[0]
		var k := rng.randi_range(0, line.size() - 1)
		var a := rng.randf() * TAU
		var p := line[k] + Vector2(cos(a), sin(a)) * rng.randf_range(8.0, 22.0)
		if not ground_ok(p, 3.0, 0.02, 0.7):
			continue
		var t := _upright(gp(p.x, p.y, -0.1), rng.randf() * TAU, rng.randf_range(0.7, 1.8), rng.randf_range(0.0, 0.2))
		_bucket(obs[rng.randi_range(0, 1)], t, 500.0, true)
		no += 1
	stats["obsidian"] = no
	_flush_buckets(g)
	# горящие деревья: пламя, дым, свет
	var fx := _group(g, "BurningTrees")
	rng.seed = 37
	var burning := 0
	for t: Transform3D in _forest_trees:
		if burning >= 34 or rng.randf() > 0.04:
			continue
		var s := t.basis.get_scale().x
		var up := t.basis.y.normalized()
		for k in rng.randi_range(2, 3):
			var hh := rng.randf_range(1.5, 6.5) * s
			var p := t.origin + up * hh + Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.8, 0.8)) * s
			_fx(fx, "fire", p, rng.randf_range(0.9, 1.6), 18, 0.9, 260.0)
		_fx(fx, "smoke", t.origin + up * 8.0 * s, 1.8, 10, 7.0, 400.0)
		_light(fx, t.origin + up * 4.0 * s, FIRE_COL, 2.4, 15.0, 0.25)
		burning += 1
	stats["burning_trees"] = burning


func _spaced(cells: Dictionary, p: Vector2, dist: float, store: bool = true) -> bool:
	var cell := Vector2i(int(floor(p.x / 4.0)), int(floor(p.y / 4.0)))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var key := cell + Vector2i(dx, dz)
			if cells.has(key):
				for q: Vector2 in cells[key]:
					if q.distance_to(p) < dist:
						return false
	if store:
		if not cells.has(cell):
			cells[cell] = []
		(cells[cell] as Array).append(p)
	return true


func _add_tree(trees: Array[ArrayMesh], p: Vector2, v: int, trunk: CylinderShape3D, forest: bool) -> void:
	var s := rng.randf_range(0.85, 1.35)
	var t := _upright(gp(p.x, p.y, -0.15), rng.randf() * TAU, s, rng.randf_range(0.0, 0.08))
	_bucket(trees[v], t, 700.0, true)
	wshapes.append([Transform3D(Basis.IDENTITY, t.origin + Vector3(0, 3.5, 0)), trunk])
	if forest and v % 3 != 2:
		_forest_trees.append(t)


# ---------------------------------------------------------------- декор по острову

func w_decor() -> void:
	var g := _group(world, "Decor")
	var pit := _shared("fire_pit", mesh_fire_pit)
	var debris := [_shared("burning_debris_0", func() -> ArrayMesh: return mesh_debris(0)), _shared("burning_debris_1", func() -> ArrayMesh: return mesh_debris(1))]
	var bones := [_shared("bones_0", func() -> ArrayMesh: return mesh_bones(0)), _shared("bones_1", func() -> ArrayMesh: return mesh_bones(1))]
	var equip := [_shared("abandoned_equipment_0", func() -> ArrayMesh: return mesh_equipment(0)),
		_shared("abandoned_equipment_1", func() -> ArrayMesh: return mesh_equipment(1)), _shared("abandoned_equipment_2", func() -> ArrayMesh: return mesh_equipment(2))]
	var statue := _shared("broken_statue", mesh_statue_ruin)
	var column := _shared("ruin_column_0", func() -> ArrayMesh: return mesh_column(0))
	var skel := _shared("beast_skeleton_0", func() -> ArrayMesh: return mesh_ribcage(0))
	var fx := _group(g, "DecorFX")
	# кострища у дорог и в зонах
	var pit_spots := [ZONES["burning_forest"][0], ZONES["ashen_wasteland"][0], ZONES["magma_fields"][0], ZONES["griffin_highlands"][0],
		Vector2(-150, -12), Vector2(110, 178), Vector2(0, -150), Vector2(130, -70)]
	for i in pit_spots.size():
		var p := _find_spot(pit_spots[i], 8.0, 30.0, 3000 + i, 6.0, 0.88)
		if p == Vector3.INF:
			continue
		_place(g, pit, p, rng.randf() * TAU, 1.0, Vector3(2.0, 0.6, 2.0), 0.3)
		_fire(fx, p + Vector3(0, 0.35, 0), 0.9, true, 1.8, 10.0)
		clearings.append([Vector2(p.x, p.z), 3.0])
	# горящие обломки
	var deb_spots := [ZONES["burning_forest"][0] + Vector2(30, 20), ZONES["burning_forest"][0] + Vector2(-25, -30), ZONES["ashen_wasteland"][0] + Vector2(-30, 10),
		ZONES["magma_fields"][0] + Vector2(20, -25), ZONES["ancient_ruins"][0] + Vector2(10, 25), Vector2(70, 120), Vector2(-90, 60)]
	for i in deb_spots.size():
		var p := _find_spot(deb_spots[i], 0.0, 25.0, 3100 + i, 5.0, 0.85)
		if p == Vector3.INF:
			continue
		_place(g, debris[i % 2], p, rng.randf() * TAU, 1.0, Vector3(3.6, 0.6, 3.6), 0.3)
		for k in 2:
			_fx(fx, "fire", p + Vector3(rng.randf_range(-1.2, 1.2), 0.3, rng.randf_range(-1.2, 1.2)), 0.8, 12, 0.9, 220.0)
		_fx(fx, "smoke", p + Vector3(0, 1.5, 0), 1.6, 8, 6.0, 400.0)
		_light(fx, p + Vector3(0, 1.0, 0), FIRE_COL, 1.8, 10.0, 0.25)
	# кости и брошенное снаряжение по зонам и вдоль дорог
	var zone_keys := ["burning_forest", "griffin_highlands", "lizard_territory", "magma_fields", "ashen_wasteland", "flame_caves", "ancient_ruins"]
	rng.seed = 3200
	for i in 18:
		var zk: String = zone_keys[i % zone_keys.size()]
		var p := _find_spot(ZONES[zk][0], 15.0, float(ZONES[zk][1]) * 0.9, 3300 + i, 4.0, 0.85)
		if p == Vector3.INF:
			continue
		if i % 2 == 0:
			_place(g, bones[(i / 2) % 2], p, rng.randf() * TAU, 1.0)
		else:
			_place(g, equip[(i / 2) % 3], p, rng.randf() * TAU, 1.0)
	for i in 8:
		var pp: Array = path_pts[i % path_pts.size()]
		var line: PackedVector2Array = pp[0]
		var k := rng.randi_range(int(line.size() * 0.3), line.size() - 1)
		var dir := (line[mini(k + 1, line.size() - 1)] - line[maxi(k - 1, 0)]).normalized()
		var p2 := line[k] + Vector2(-dir.y, dir.x) * (7.0 if i % 2 == 0 else -7.0)
		if ground_ok(p2, 4.0, 0.3, 0.8, false):
			_place(g, equip[i % 3] if i % 3 != 1 else bones[i % 2], gp(p2.x, p2.y), rng.randf() * TAU, 1.0)
	# разбитые статуи и одинокие колонны
	for i in 3:
		var spots := [Vector2(-60, 160), Vector2(120, -40), Vector2(-150, -120)]
		var p := _find_spot(spots[i], 0.0, 25.0, 3400 + i, 5.0, 0.88)
		if p != Vector3.INF:
			_place(g, statue, p, rng.randf() * TAU, 1.3, Vector3(2.4, 2.6, 2.4), 1.3)
			_place(g, column, p + Vector3(5.0, -0.1, 3.0), rng.randf() * TAU, 1.0, Vector3(1.7, 4.0, 1.7), 2.0)
	# скелет на склоне вулкана
	var vs := _find_spot(Vector2(60, -200), 0.0, 30.0, 3500, 6.0, 0.8)
	if vs != Vector3.INF:
		_place(g, skel, vs - Vector3(0, 0.3, 0), 0.7, 3.0)


# ---------------------------------------------------------------- небо: летающие скалы и далёкие горы

func w_sky() -> void:
	var g := _group(world, "SkyDecor")
	var fr: Array[ArrayMesh] = []
	for v in 6:
		fr.append(_shared("floating_rock_%d" % v, func() -> ArrayMesh: return mesh_float_rock(v)))
	var tree := _shared("burnt_tree_0", func() -> ArrayMesh: return mesh_tree(0))
	rng.seed = 4100
	var placed := 0
	var tries := 0
	while placed < 38 and tries < 600:
		tries += 1
		var a := rng.randf() * TAU
		var s := 4.0 + pow(rng.randf(), 2.0) * 26.0
		var r := island_r(a) + s * 1.4 + rng.randf_range(25.0, 260.0)
		var y := rng.randf_range(-90.0, 130.0)
		var p := Vector3(cos(a) * r, y, sin(a) * r)
		var node := _place(g, fr[placed % 6], p, rng.randf() * TAU, s)
		node.set_meta("bob", rng.randf_range(0.5, 1.5))
		node.add_to_group("floating_rocks", true)
		if s > 16.0 and rng.randf() < 0.6:
			for k in rng.randi_range(1, 3):
				var o := Vector3(rng.randf_range(-0.5, 0.5), 0.0, rng.randf_range(-0.5, 0.5))
				var tt := MeshInstance3D.new()
				tt.name = "Tree_%d" % k
				tt.mesh = tree
				tt.transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE / s * rng.randf_range(0.8, 1.2)), o)
				node.add_child(tt)
		placed += 1
	stats["floating_rocks"] = placed
	var mtn := _wm(g, "DistantMountains", func() -> void:
		rng.seed = 31337
		for k in 34:
			var a := TAU * k / 34.0 + rng.randf_range(-0.06, 0.06)
			var dist := rng.randf_range(1500.0, 2300.0)
			var c := Vector3(cos(a) * dist, -260.0 + rng.randf_range(-40.0, 40.0), sin(a) * dist)
			var h := rng.randf_range(320.0, 640.0)
			var r := h * rng.randf_range(0.9, 1.4)
			var rings: Array = []
			for i in 7:
				var t := float(i) / 6.0
				var rr := r * pow(1.0 - t, 1.15) * rng.randf_range(0.85, 1.1)
				rings.append(rg(c.y + h * t, rr, rr * rng.randf_range(0.7, 1.0), c.x + rng.randf_range(-0.08, 0.08) * r * t, c.z + rng.randf_range(-0.08, 0.08) * r * t))
			m("rock_world").loft(rings, 9, {"phase": rng.randf() * TAU, "shade": 0.55})
			if rng.randf() < 0.35:
				_fx(g, "smoke", c + Vector3(0, h, 0), 18.0, 10, 14.0, 6000.0))
	mtn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------------------------------------------------------------- пепел и искры вокруг игрока

func w_ambient_fx() -> void:
	var g := _group(world, "AmbientFX")
	g.position = spawn_pos
	var e := _fx(g, "embers", Vector3.ZERO, 1.0, 700, 9.0, 0.0)
	e.visibility_aabb = AABB(Vector3(-60, -30, -60), Vector3(120, 80, 120))
	e.local_coords = false
	var a := _fx(g, "ash", Vector3(0, 6, 0), 1.0, 900, 12.0, 0.0)
	a.visibility_aabb = AABB(Vector3(-60, -40, -60), Vector3(120, 80, 120))
	a.local_coords = false


func w_markers() -> void:
	var sp := Marker3D.new()
	sp.name = "PlayerSpawn"
	sp.position = spawn_pos
	world.add_child(sp)
	var cam := Camera3D.new()
	cam.name = "OverviewCamera"
	cam.transform = Transform3D(Basis.IDENTITY, Vector3(430, 300, 470)).looking_at(Vector3(0, 30, -70), Vector3.UP)
	cam.far = 6000.0
	cam.fov = 60.0
	cam.current = true
	world.add_child(cam)


func w_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "WorldCollision"
	world.add_child(body)
	for i in wshapes.size():
		var cs := CollisionShape3D.new()
		cs.name = "S%04d" % i
		cs.transform = wshapes[i][0]
		cs.shape = wshapes[i][1]
		body.add_child(cs)
	stats["collision_shapes"] = wshapes.size()


# ---------------------------------------------------------------- сохранение

func save_world(r: Node3D) -> Error:
	for sub in ["textures", "materials"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FDIR + sub))
	for k in textures:
		var err := _save_res(textures[k], FDIR + "textures/%s.res" % k)
		if err != OK:
			return err
	for k in mats:
		var err := _save_res(mats[k], FDIR + "materials/%s.tres" % k)
		if err != OK:
			return err
	_set_owner(r, r)
	var ps := PackedScene.new()
	var err := ps.pack(r)
	if err != OK:
		return err
	return ResourceSaver.save(ps, FDIR + "FireIsland.scn", ResourceSaver.FLAG_COMPRESS)


## Сцена для прогулки: остров + персонаж от первого лица.
func save_explore_scene() -> Error:
	var ps: PackedScene = ResourceLoader.load(FDIR + "FireIsland.scn", "", ResourceLoader.CACHE_MODE_REPLACE)
	var root := Node3D.new()
	root.name = "FireIslandExplore"
	var island := ps.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	root.add_child(island)
	island.owner = root
	var ex := CharacterBody3D.new()
	ex.name = "Explorer"
	ex.set_script(load(SDIR + "explorer.gd"))
	ex.position = spawn_pos
	root.add_child(ex)
	ex.owner = root
	var cs := CollisionShape3D.new()
	cs.name = "Capsule"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	cs.shape = cap
	cs.position = Vector3(0, 0.9, 0)
	ex.add_child(cs)
	cs.owner = root
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 1.62, 0)
	ex.add_child(head)
	head.owner = root
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.far = 6000.0
	cam.fov = 75.0
	head.add_child(cam)
	cam.owner = root
	var out := PackedScene.new()
	var err := out.pack(root)
	root.free()
	if err != OK:
		return err
	return ResourceSaver.save(out, FDIR + "FireIslandExplore.tscn")

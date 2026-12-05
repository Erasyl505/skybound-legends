extends SceneTree
# Assembles First_Island_Floating_Village.tscn from island/data/island.{json,bin} (written by tools/gen/gen.py)
# and exports First_Island_Floating_Village.glb.
# Run:  godot --headless --path . --script tools/build_island.gd [-- --no-glb]

const DATA := "res://island/data/"
const SCENE_OUT := "res://First_Island_Floating_Village.tscn"
var GLB_OUT := ProjectSettings.globalize_path("res://First_Island_Floating_Village.glb")
var blob: PackedByteArray
var man: Dictionary
var iroot: Node3D
var groups := {}
var mats := {}
var asset_cache := {}
var mesh_cache := {}
var tex_cache := {}
var stats := {}

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	man = JSON.parse_string(FileAccess.get_file_as_string(DATA + "island.json"))
	blob = FileAccess.get_file_as_bytes(DATA + "island.bin")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://island/meshes"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://island/materials"))
	iroot = Node3D.new(); iroot.name = "First_Island_Floating_Village"
	for g in ["Island_Terrain", "Village", "Village_Defenses", "Forest", "River_And_Lake", "Mountain", "Dungeon_Entrance", "Colosseum", "Landmarks", "Sky_And_Clouds", "Spawn_Markers", "Lighting", "Cameras", "Collisions"]:
		ensure(g)
	_materials()
	_environment()
	_meshes(); print("meshes ", Time.get_ticks_msec() - t0)
	_multimeshes(); print("multimesh ", Time.get_ticks_msec() - t0)
	_assets(); print("assets ", Time.get_ticks_msec() - t0)
	_lights(); _markers(); _cameras(); _collisions()
	_mountain_group()
	print("nodes built ", Time.get_ticks_msec() - t0)
	_set_owner(iroot, iroot)
	var ps := PackedScene.new()
	var err := ps.pack(iroot)
	print("pack ", err)
	err = ResourceSaver.save(ps, SCENE_OUT)
	print("SAVED SCENE ", err, " ", Time.get_ticks_msec() - t0)
	if not "--no-glb" in OS.get_cmdline_user_args():
		_export_glb()
	var f := FileAccess.open("res://island/data/build_stats.json", FileAccess.WRITE); f.store_string(JSON.stringify(stats, " ")); f.close()
	print("DONE ", Time.get_ticks_msec() - t0)
	quit()

# ---------------------------------------------------------------- helpers
func ensure(path: String) -> Node3D:
	if path == "": return iroot
	if groups.has(path): return groups[path]
	var parts := path.split("/")
	var parent: Node3D = iroot
	var acc := ""
	for p in parts:
		acc = p if acc == "" else acc + "/" + p
		if not groups.has(acc):
			var n := Node3D.new(); n.name = p; parent.add_child(n); groups[acc] = n
		parent = groups[acc]
	return parent

func arr(ref: Array) -> Variant:
	var o: int = int(ref[0]); var l: int = int(ref[1])
	return bytes_to_var(blob.slice(o, o + l))

func _set_owner(n: Node, o: Node) -> void:
	for c in n.get_children():
		c.owner = o
		if c.scene_file_path == "": _set_owner(c, o)

func tex(path: String) -> Texture2D:
	if not tex_cache.has(path): tex_cache[path] = load(path)
	return tex_cache[path]

func safe(s: String) -> String:
	return s.replace("/", "_").replace(" ", "_").replace(":", "_")

# ---------------------------------------------------------------- materials (glTF-compatible StandardMaterial3D)
func _mat(name: String, setup: Callable) -> void:
	var m := StandardMaterial3D.new(); m.resource_name = name
	setup.call(m)
	ResourceSaver.save(m, "res://island/materials/%s.tres" % name)
	m.take_over_path("res://island/materials/%s.tres" % name)
	mats[name] = m

func _materials() -> void:
	var T := "res://island/textures/"; var NT := "res://assets/nature/Textures/"; var VT := "res://assets/village/Textures/"; var VN := "res://assets/village/Textures/Normals Godot-Unity/"
	_mat("Terrain_Ground", func(m):
		m.albedo_texture = tex(T + "ground_detail.png"); m.vertex_color_use_as_albedo = true
		m.normal_enabled = true; m.normal_texture = tex(T + "ground_normal.png"); m.normal_scale = 0.55
		m.roughness = 0.96; m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC)
	for nm in ["Terrain_Rock", "Underside_Rock"]:
		_mat(nm, func(m):
			m.albedo_texture = tex(NT + "Rocks_Diffuse.png"); m.vertex_color_use_as_albedo = true
			m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3(0.085, 0.085, 0.085)
			m.roughness = 0.92; m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC)
	var brick := func(base: String, nrm: String, tint: Color, rough: String):
		return func(m):
			m.albedo_texture = tex(VT + base); m.albedo_color = tint; m.vertex_color_use_as_albedo = true
			m.normal_enabled = true; m.normal_texture = tex(VN + nrm)
			if rough != "": m.roughness_texture = tex(VT + rough)
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mat("Stone_Wall", brick.call("T_UnevenBrick_BaseColor.png", "T_UnevenBrick_Normal.png", Color(0.82, 0.8, 0.76), "T_UnevenBrick_Roughness.png"))
	_mat("Stone_Repair", brick.call("T_Brick_BaseColor.png", "T_Brick_Normal.png", Color(0.62, 0.6, 0.56), "T_Brick_Roughness.png"))
	_mat("Stone_Foundation", brick.call("T_UnevenBrick_BaseColor.png", "T_UnevenBrick_Normal.png", Color(0.6, 0.58, 0.55), "T_UnevenBrick_Roughness.png"))
	_mat("Stone_Bridge", brick.call("T_UnevenBrick_BaseColor.png", "T_UnevenBrick_Normal.png", Color(0.72, 0.71, 0.67), "T_UnevenBrick_Roughness.png"))
	_mat("Stone_Ancient", brick.call("T_RockTrim_BaseColor.png", "T_RockTrim_Normal.png", Color(0.5, 0.5, 0.5), ""))
	_mat("Colosseum_Stone", brick.call("T_UnevenBrick_BaseColor.png", "T_UnevenBrick_Normal.png", Color(0.78, 0.73, 0.64), "T_UnevenBrick_Roughness.png"))
	_mat("Soil", func(m):
		m.albedo_texture = tex(T + "ground_detail.png"); m.albedo_color = Color(0.2, 0.14, 0.09); m.roughness = 1.0; m.uv1_scale = Vector3(3, 3, 1))
	_mat("Wood_Dark", brick.call("T_WoodTrim_BaseColor.png", "T_WoodTrim_Normal.png", Color(0.9, 0.86, 0.82), "T_WoodTrim_Roughness.png"))
	_mat("Wood_Door", brick.call("T_WoodTrim_BaseColor.png", "T_WoodTrim_Normal.png", Color(0.7, 0.62, 0.55), "T_WoodTrim_Roughness.png"))
	_mat("Wood_Weathered", brick.call("T_WoodTrim_BaseColor.png", "T_WoodTrim_Normal.png", Color(0.72, 0.72, 0.7), "T_WoodTrim_Roughness.png"))
	_mat("Roof_Tiles", brick.call("T_RoundTiles_BaseColor.png", "T_RoundTiles_Normal.png", Color(0.72, 0.66, 0.62), "T_RoundTiles_Roughness.png"))
	_mat("Wood_Palisade", func(m):
		m.albedo_texture = tex(NT + "Bark_DeadTree.png"); m.normal_enabled = true; m.normal_texture = tex(NT + "Bark_DeadTree_Normal.png")
		m.albedo_color = Color(0.85, 0.8, 0.75); m.roughness = 0.95)
	var plain := func(c: Color, rough: float, metal := 0.0):
		return func(m):
			m.albedo_color = c; m.roughness = rough; m.metallic = metal; m.vertex_color_use_as_albedo = true
	_mat("Iron", plain.call(Color(0.14, 0.14, 0.15), 0.5, 0.8))
	_mat("Gold", plain.call(Color(0.78, 0.6, 0.26), 0.35, 1.0))
	_mat("Cloth_Red", plain.call(Color(0.36, 0.08, 0.07), 0.9))
	_mat("Cloth_Canvas", plain.call(Color(0.52, 0.47, 0.37), 0.92))
	_mat("Cloth_Green", plain.call(Color(0.15, 0.22, 0.14), 0.92))
	_mat("Cloth_Hide", plain.call(Color(0.32, 0.23, 0.15), 0.85))
	_mat("Straw", plain.call(Color(0.6, 0.5, 0.27), 0.95))
	_mat("Bone", plain.call(Color(0.7, 0.65, 0.53), 0.7))
	_mat("Moss", plain.call(Color(0.12, 0.2, 0.06), 1.0))
	_mat("Void", plain.call(Color(0.012, 0.012, 0.014), 1.0))
	_mat("Collision", plain.call(Color(1, 0, 1), 1.0))
	_mat("Glass_Bottle", func(m):
		m.albedo_color = Color(0.35, 0.45, 0.32, 0.8); m.vertex_color_use_as_albedo = true; m.roughness = 0.1; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA)
	var glow := func(c: Color, e: float):
		return func(m):
			m.albedo_color = c * 0.6; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = e; m.roughness = 0.6
	_mat("Lantern_Glow", glow.call(Color(1.0, 0.62, 0.3), 4.0))
	_mat("Ember_Glow", glow.call(Color(1.0, 0.36, 0.1), 5.0))
	_mat("Rune_Glow", glow.call(Color(0.3, 0.9, 0.85), 2.4))
	var decal := func(c: Color):
		return func(m):
			m.albedo_texture = tex(T + "soot.png"); m.albedo_color = c; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.roughness = 1.0
	_mat("Soot", decal.call(Color(1, 1, 1, 0.9)))
	_mat("Paw_Print", decal.call(Color(1, 1, 1, 0.75)))
	_mat("Banner", func(m):
		m.albedo_texture = tex(T + "banner_faded.png"); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; m.alpha_scissor_threshold = 0.5
		m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.roughness = 0.95)
	var water := func(c: Color, uvs: float):
		return func(m):
			m.albedo_color = c; m.vertex_color_use_as_albedo = true; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.2; m.metallic_specular = 0.35; m.normal_enabled = true; m.normal_texture = tex(T + "water_normal.png"); m.normal_scale = 0.22
			m.uv1_scale = Vector3(uvs, uvs, 1)
	_mat("Water_Lake", water.call(Color(0.03, 0.085, 0.09, 0.92), 1.0))
	_mat("Water_River", water.call(Color(0.06, 0.13, 0.12, 0.86), 1.0))
	_mat("Water_Marsh", water.call(Color(0.05, 0.065, 0.035, 0.93), 1.0))
	_mat("Waterfall", func(m):
		m.albedo_texture = tex(T + "waterfall_streaks.png"); m.albedo_color = Color(0.86, 0.93, 0.96, 0.95); m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.emission_enabled = true
		m.emission = Color(0.35, 0.42, 0.45); m.roughness = 0.2)
	_mat("Waterfall_Mist", func(m):
		m.albedo_texture = tex(T + "waterfall_streaks.png"); m.albedo_color = Color(0.9, 0.95, 1.0, 0.5); m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.roughness = 0.6)
	_mat("Cloud_Sea", func(m):
		m.albedo_texture = tex(T + "cloud_sea.png"); m.vertex_color_use_as_albedo = true; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.albedo_color = Color(0.82, 0.85, 0.9, 0.95))

# ---------------------------------------------------------------- environment & sun
func _environment() -> void:
	var L := ensure("Lighting")
	var we := WorldEnvironment.new(); we.name = "WorldEnvironment"
	var e := Environment.new()
	var sky := Sky.new(); var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.11, 0.2, 0.33); sm.sky_horizon_color = Color(0.74, 0.6, 0.46)
	sm.ground_bottom_color = Color(0.1, 0.12, 0.14); sm.ground_horizon_color = Color(0.58, 0.58, 0.56)
	sm.sun_angle_max = 20.0; sm.sky_curve = 0.12
	sky.sky_material = sm; e.sky = sky; e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_energy = 0.75; e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX; e.tonemap_exposure = 1.0
	e.ssao_enabled = true; e.ssao_radius = 1.6; e.ssao_intensity = 1.6
	e.ssr_enabled = true; e.ssr_max_steps = 48
	e.glow_enabled = true; e.glow_intensity = 0.45; e.glow_bloom = 0.0; e.glow_hdr_threshold = 1.3
	e.fog_enabled = true; e.fog_light_color = Color(0.6, 0.6, 0.6); e.fog_density = 0.00016; e.fog_aerial_perspective = 0.35; e.fog_sky_affect = 0.15
	e.fog_height = -110.0; e.fog_height_density = 0.0022
	e.adjustment_enabled = true; e.adjustment_saturation = 1.06; e.adjustment_contrast = 1.05
	we.environment = e; L.add_child(we)
	ResourceSaver.save(e, "res://island/materials/Island_Environment.tres"); e.take_over_path("res://island/materials/Island_Environment.tres")
	var sun := DirectionalLight3D.new(); sun.name = "Sun_Late_Afternoon"
	sun.rotation_degrees = Vector3(-30, -132, 0); sun.light_color = Color(1.0, 0.84, 0.64); sun.light_energy = 1.75
	sun.shadow_enabled = true; sun.directional_shadow_max_distance = 650.0; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_blur = 1.5
	L.add_child(sun)
	var fill := DirectionalLight3D.new(); fill.name = "Sky_Bounce_Fill"; fill.rotation_degrees = Vector3(-60, 40, 0)
	fill.light_color = Color(0.55, 0.65, 0.8); fill.light_energy = 0.22; fill.shadow_enabled = false; fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	L.add_child(fill)

# ---------------------------------------------------------------- procedural meshes
func _meshes() -> void:
	var n_col := 0
	for e in man.meshes:
		var am := ArrayMesh.new(); am.resource_name = e.name
		for s in e.surfaces:
			var a := []; a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = arr(s.p); a[Mesh.ARRAY_NORMAL] = arr(s.n); a[Mesh.ARRAY_TEX_UV] = arr(s.uv)
			a[Mesh.ARRAY_COLOR] = arr(s.c); a[Mesh.ARRAY_INDEX] = arr(s.i)
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			am.surface_set_material(am.get_surface_count() - 1, mats.get(s.mat, mats["Void"]))
			am.surface_set_name(am.get_surface_count() - 1, s.mat)
		if e.get("collision", false):
			var body := StaticBody3D.new(); body.name = e.name
			var cs := CollisionShape3D.new(); cs.name = "Shape"; cs.shape = am.create_trimesh_shape()
			var sp := "res://island/meshes/%s_shape.res" % safe(e.name)
			ResourceSaver.save(cs.shape, sp); cs.shape.take_over_path(sp)
			body.add_child(cs); ensure(e.parent).add_child(body); n_col += 1
			continue
		var path := "res://island/meshes/%s.res" % safe(e.name)
		ResourceSaver.save(am, path, ResourceSaver.FLAG_COMPRESS); am.take_over_path(path)
		var mi := MeshInstance3D.new(); mi.name = e.name; mi.mesh = am
		if e.name.begins_with("Cloud_Sea") or e.name.begins_with("Decals"): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if e.name.contains("Water") or e.name.contains("Waterfall") or e.name.contains("Pools"): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ensure(e.parent).add_child(mi, true)
	stats["terrain_collision_bodies"] = n_col

# ---------------------------------------------------------------- MultiMesh vegetation
func _asset_mesh(asset: String) -> Array:
	# returns [Mesh, Transform3D of the mesh node inside the source scene]
	if mesh_cache.has(asset): return mesh_cache[asset]
	var path := "res://assets/%s/glTF/%s.gltf" % [asset.get_slice("/", 0), asset.get_slice("/", 1)]
	var ps: PackedScene = load(path)
	var inst := ps.instantiate()
	var found: Array = [null, Transform3D()]
	var stack := [[inst, Transform3D()]]
	while stack.size() > 0:
		var it = stack.pop_back(); var n: Node = it[0]; var xf: Transform3D = it[1]
		if n is Node3D and n != inst: xf = xf * (n as Node3D).transform
		if n is MeshInstance3D and found[0] == null:
			found = [(n as MeshInstance3D).mesh, xf]
		for c in n.get_children(): stack.append([c, xf])
	inst.free()
	var mesh: Mesh = found[0]
	var mp := "res://island/meshes/asset_%s.res" % safe(asset)
	var dup: Mesh = mesh.duplicate()
	_recolour_leaves(dup, asset)
	ResourceSaver.save(dup, mp, ResourceSaver.FLAG_COMPRESS); dup.take_over_path(mp)
	mesh_cache[asset] = [dup, found[1]]
	return mesh_cache[asset]

const LEAF_TINTS := {"TwistedTree_1": Color(0.2, 0.31, 0.12), "TwistedTree_2": Color(0.27, 0.33, 0.13), "TwistedTree_3": Color(0.16, 0.26, 0.11),
	"TwistedTree_4": Color(0.24, 0.3, 0.1), "TwistedTree_5": Color(0.36, 0.13, 0.08), "Bush_Common": Color(0.2, 0.3, 0.12), "Bush_Common_Flowers": Color(0.22, 0.31, 0.13)}
func _recolour_leaves(m: Mesh, asset: String) -> void:
	# The kit's twisted-tree / bush leaves use a red atlas: swap to the neutral (white) variant tinted to the island palette.
	var key := asset.get_slice("/", 1)
	for i in m.get_surface_count():
		var mat := m.surface_get_material(i) as StandardMaterial3D
		if mat == null: continue
		var tp := mat.albedo_texture.resource_path if mat.albedo_texture else ""
		if tp.ends_with("Leaves_TwistedTree_C.png"):
			var nm := mat.duplicate() as StandardMaterial3D
			nm.albedo_texture = load("res://assets/nature/Textures/Leaves_TwistedTree.png")
			nm.albedo_color = LEAF_TINTS.get(key, Color(0.2, 0.3, 0.12))
			m.surface_set_material(i, nm)
		elif tp.ends_with("Leaves_NormalTree_C.png") or tp.ends_with("Leaf_Pine_C.png"):
			var nm2 := mat.duplicate() as StandardMaterial3D
			nm2.albedo_color = Color(0.78, 0.82, 0.74)   # slightly darker, less saturated canopy
			m.surface_set_material(i, nm2)

func _multimeshes() -> void:
	var total := 0
	for e in man.multimesh:
		var info := _asset_mesh(e.asset)
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = info[0]
		mm.instance_count = int(e.count)
		var buf: PackedFloat32Array = arr(e.buf)
		var nx: Transform3D = info[1]
		if nx != Transform3D.IDENTITY:
			for i in mm.instance_count:
				var b := i * 12
				var t := Transform3D(Basis(Vector3(buf[b], buf[b + 4], buf[b + 8]), Vector3(buf[b + 1], buf[b + 5], buf[b + 9]), Vector3(buf[b + 2], buf[b + 6], buf[b + 10])), Vector3(buf[b + 3], buf[b + 7], buf[b + 11]))
				mm.set_instance_transform(i, t * nx)
		else:
			mm.buffer = buf
		var mp := "res://island/meshes/mm_%s_%s.res" % [safe(e.parent), safe(e.name)]
		ResourceSaver.save(mm, mp, ResourceSaver.FLAG_COMPRESS); mm.take_over_path(mp)
		var mmi := MultiMeshInstance3D.new(); mmi.name = e.name; mmi.multimesh = mm
		if float(e.vis_end) > 0.0:
			mmi.visibility_range_end = float(e.vis_end); mmi.visibility_range_end_margin = 20.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if not e.shadow: mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ensure(e.parent).add_child(mmi, true)
		total += int(e.count)
	stats["multimesh_instances"] = total

# ---------------------------------------------------------------- kit asset instances
func _assets() -> void:
	for a in man.assets:
		var path := "res://assets/%s/glTF/%s.gltf" % [a.path.get_slice("/", 0), a.path.get_slice("/", 1)]
		if not asset_cache.has(path): asset_cache[path] = load(path)
		var ps: PackedScene = asset_cache[path]
		if ps == null: continue
		var n: Node3D = ps.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		n.name = a.name
		var c: Array = a.cols
		n.transform = Transform3D(Basis(Vector3(c[0][0], c[0][1], c[0][2]), Vector3(c[1][0], c[1][1], c[1][2]), Vector3(c[2][0], c[2][1], c[2][2])), Vector3(a.pos[0], a.pos[1], a.pos[2]))
		ensure(a.parent).add_child(n, true)
	stats["kit_instances"] = man.assets.size()

# ---------------------------------------------------------------- lights, markers, cameras, collisions
func _lights() -> void:
	for l in man.lights:
		var area: String = l.parent.get_slice("/", 0)
		var p := ensure("Lighting/" + area)
		var o := OmniLight3D.new(); o.name = l.name
		o.position = Vector3(l.pos[0], l.pos[1], l.pos[2]); o.light_color = Color(l.color[0], l.color[1], l.color[2])
		o.light_energy = float(l.energy); o.omni_range = float(l.range); o.omni_attenuation = 1.2
		o.shadow_enabled = bool(l.shadow)
		o.distance_fade_enabled = true; o.distance_fade_begin = 160.0; o.distance_fade_length = 40.0
		p.add_child(o, true)
	stats["lights"] = man.lights.size()

func _markers() -> void:
	for m in man.markers:
		var p := ensure(m.parent)
		var mk := Marker3D.new(); mk.name = m.name
		mk.position = Vector3(m.pos[0], m.pos[1], m.pos[2]); mk.rotation.y = float(m.yaw)
		mk.gizmo_extents = 1.0
		for k in m.meta: if m.meta[k] != null: mk.set_meta(k, m.meta[k])
		mk.add_to_group("island_markers", true)
		p.add_child(mk, true)
	# group-level metadata on the spawn collections
	for g in ["Spawn_Wolves", "Spawn_Goblins", "Spawn_Ogres", "Spawn_Slimes"]:
		var n := ensure("Spawn_Markers/" + g); n.set_meta("enemy_type", g.trim_prefix("Spawn_").to_lower().trim_suffix("s").replace("wolve", "wolf"))
	stats["markers"] = man.markers.size()

func _cameras() -> void:
	var p := ensure("Cameras")
	for c in man.cameras:
		var cam := Camera3D.new(); cam.name = c.name
		var pos := Vector3(c.pos[0], c.pos[1], c.pos[2]); var tgt := Vector3(c.target[0], c.target[1], c.target[2])
		cam.position = pos
		var up := Vector3.UP if absf((tgt - pos).normalized().y) < 0.98 else Vector3(0, 0, -1)
		cam.basis = Basis.looking_at(tgt - pos, up)
		cam.fov = float(c.fov); cam.far = 9000.0; cam.near = 0.1
		if float(c.ortho) > 0.0: cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = float(c.ortho)
		p.add_child(cam, true)
		if c.name == "CAM_19_Player_Start": cam.current = true

func _collisions() -> void:
	var bodies := {}
	for c in man.collisions:
		var gp: String = c.parent
		if not bodies.has(gp):
			var b := StaticBody3D.new(); b.name = gp.get_slice("/", gp.get_slice_count("/") - 1) + "_Static"
			ensure(gp).add_child(b); bodies[gp] = b
		var cs := CollisionShape3D.new(); cs.name = c.name
		var bs := BoxShape3D.new(); bs.size = Vector3(c.size[0], c.size[1], c.size[2]); cs.shape = bs
		var k: Array = c.cols
		cs.transform = Transform3D(Basis(Vector3(k[0][0], k[0][1], k[0][2]), Vector3(k[1][0], k[1][1], k[1][2]), Vector3(k[2][0], k[2][1], k[2][2])), Vector3(c.pos[0], c.pos[1], c.pos[2]))
		bodies[gp].add_child(cs, true)
	# invisible safety barrier just inside the rim (natural rocks + lip are the visible edge)
	var barrier := StaticBody3D.new(); barrier.name = "Edge_Safety_Barrier"; ensure("Collisions").add_child(barrier)
	var hf: Dictionary = man.heightfield
	var H: PackedFloat32Array = arr(hf.buf)
	var ng := int(hf.ng); var cell := float(hf.cell); var half := float(hf.half)
	var n := 240
	for k in n:
		var a0 := TAU * k / n; var a1 := TAU * (k + 1) / n
		var p0 := Vector2(cos(a0), sin(a0)) * (_edge_r(a0) - 9.0); var p1 := Vector2(cos(a1), sin(a1)) * (_edge_r(a1) - 9.0)
		var mid := (p0 + p1) * 0.5
		var ix := clampi(int(round((mid.x + half) / cell)), 0, ng - 1); var iz := clampi(int(round((mid.y + half) / cell)), 0, ng - 1)
		var y := H[ix + iz * ng]
		var cs := CollisionShape3D.new(); cs.name = "Barrier_%03d" % k
		var bs := BoxShape3D.new(); bs.size = Vector3(p0.distance_to(p1) + 0.6, 14.0, 1.0); cs.shape = bs
		var dir := (p1 - p0).normalized()
		cs.transform = Transform3D(Basis(Vector3(dir.x, 0, dir.y), Vector3.UP, Vector3(-dir.y, 0, dir.x)), Vector3(mid.x, y + 5.0, mid.y))
		barrier.add_child(cs)
	stats["collision_boxes"] = man.collisions.size() + n

func _edge_r(a: float) -> float:
	return 1060.0 + 55.0 * sin(3.0 * a + 0.4) + 38.0 * sin(5.0 * a + 1.9) + 18.0 * sin(11.0 * a + 0.7)

func _mountain_group() -> void:
	# Mountain district = mountain terrain chunks are in Island_Terrain; summit gate + spring grotto live in Landmarks.
	# Re-parent the mountain-specific landmark pieces so the Mountain collection is self-contained.
	var m := ensure("Mountain")
	m.set_meta("note", "Mountain terrain is part of Island_Terrain chunks (north); summit trilithon and spring grotto are here")
	var lm := ensure("Landmarks")
	for c in lm.get_children():
		if c.name.begins_with("Grotto_Rock"):
			lm.remove_child(c); m.add_child(c, true)

# ---------------------------------------------------------------- glTF export
func _export_glb() -> void:
	var t0 := Time.get_ticks_msec()
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	# collision bodies and markers export as plain nodes; vegetation MultiMeshes become instanced nodes
	# Grass and small undergrowth (~130k instances) stay Godot-only: glTF has no instancing, so every instance would
	# become its own node. Trees and rocks are exported (as linked-mesh nodes).
	var held := []
	for n in iroot.find_children("*", "Node3D", true, false):
		if n.name in ["Grass", "Undergrowth"] and n.get_parent() != null:
			held.append([n, n.get_parent()])
	for h in held: h[1].remove_child(h[0])
	print("glTF: held back ", held.size(), " grass/undergrowth groups")
	# Godot's glTF writer emits one node per MultiMesh instance but without its transform: tag each MultiMesh
	# with a unique name and record the transforms, tools/optimize_glb.py writes them back.
	var side := {}; var k := 0
	for n in iroot.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		if mmi.multimesh == null: continue
		k += 1; var tag := "MMX%05d_" % k
		# get_instance_transform() is a stub under the headless dummy renderer, the raw buffer is kept: read that
		var bf: PackedFloat32Array = mmi.multimesh.buffer
		if bf.size() != mmi.multimesh.instance_count * 12:
			push_error("multimesh buffer missing for " + String(mmi.name)); continue
		var xs := PackedFloat32Array()
		for i in mmi.multimesh.instance_count:
			var o := i * 12
			xs.append_array([bf[o], bf[o + 4], bf[o + 8], 0.0, bf[o + 1], bf[o + 5], bf[o + 9], 0.0,
				bf[o + 2], bf[o + 6], bf[o + 10], 0.0, bf[o + 3], bf[o + 7], bf[o + 11], 1.0])
		side[tag] = {"name": String(mmi.name), "n": mmi.multimesh.instance_count, "xf": xs}
		mmi.name = tag + String(mmi.name)
	var fs := FileAccess.open(ProjectSettings.globalize_path("res://island/data/glb_instances.json"), FileAccess.WRITE)
	var plain := {}
	for key in side: plain[key] = {"name": side[key].name, "n": side[key].n, "xf": Array(side[key].xf)}
	fs.store_string(JSON.stringify(plain)); fs.close()
	print("glTF: recorded ", side.size(), " multimesh groups")
	var err := doc.append_from_scene(iroot, st)
	print("glTF append ", err, " ", Time.get_ticks_msec() - t0)
	err = doc.write_to_filesystem(st, GLB_OUT)
	print("GLB WRITTEN ", err, " ", Time.get_ticks_msec() - t0)

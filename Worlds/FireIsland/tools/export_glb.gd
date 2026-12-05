extends SceneTree
## Экспорт острова в модель .glb (без --headless!):
## Godot --path <проект> --script res://Worlds/FireIsland/tools/export_glb.gd
## Частицы и скрипты в .glb не попадают — для игры используй FireIsland.scn.

const SRC := "res://Worlds/FireIsland/FireIsland.scn"
const OUT := "res://Worlds/FireIsland/Model/FireIsland_model.glb"


func _initialize() -> void:
	var scn: Node3D = load(SRC).instantiate()
	root.add_child(scn)
	await process_frame
	var model := Node3D.new()
	model.name = "FireIsland_model"
	_copy(scn, model, Transform3D.IDENTITY)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_scene(model, state)
	if err == OK:
		err = doc.write_to_filesystem(state, OUT)
	print("GLB export: ", "OK " + OUT if err == OK else "FAIL %d" % err)
	model.free()
	quit(0 if err == OK else 1)


func _copy(n: Node, out: Node3D, parent_xf: Transform3D) -> void:
	var xf := parent_xf
	if n is Node3D:
		xf = parent_xf * (n as Node3D).transform
	if n is GPUParticles3D or n is Light3D or n is Camera3D or n is CollisionObject3D:
		return
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and (n as MeshInstance3D).visible:
		_add_mesh(out, (n as MeshInstance3D).mesh, xf, n as MeshInstance3D)
	elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
		var mm := (n as MultiMeshInstance3D).multimesh
		for i in mm.instance_count:
			_add_mesh(out, mm.mesh, xf * mm.get_instance_transform(i), null)
	for c in n.get_children():
		_copy(c, out, xf)


func _add_mesh(out: Node3D, mesh: Mesh, xf: Transform3D, src: MeshInstance3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _baked(mesh, src)
	mi.transform = xf
	out.add_child(mi)


var _cache := {}

## glTF не понимает шейдеры: лаву, портал и луч заменяем светящимся StandardMaterial3D.
func _baked(mesh: Mesh, src: MeshInstance3D) -> Mesh:
	var need := false
	for s in mesh.get_surface_count():
		var em := _mat(mesh, s, src)
		if em is ShaderMaterial or em != mesh.surface_get_material(s) or _tri(em):
			need = true
	if not need:
		return mesh
	var key := [mesh, src.material_override if src else null]
	if _cache.has(key):
		return _cache[key]
	var copy: Mesh = mesh.duplicate()
	for s in copy.get_surface_count():
		var m := _mat(mesh, s, src)
		if m is ShaderMaterial:
			m = _emissive(m)
		elif _tri(m):
			m = _flat(m)
		copy.surface_set_material(s, m)
	_cache[key] = copy
	return copy


func _mat(mesh: Mesh, s: int, src: MeshInstance3D) -> Material:
	if src:
		if src.material_override:
			return src.material_override
		if src.get_surface_override_material(s):
			return src.get_surface_override_material(s)
	return mesh.surface_get_material(s)


func _tri(m: Material) -> bool:
	return m is BaseMaterial3D and (m as BaseMaterial3D).uv1_triplanar


var _flat_cache := {}

## Triplanar-текстуры glTF не умеет: красим материал средним цветом текстуры.
func _flat(m: BaseMaterial3D) -> BaseMaterial3D:
	if _flat_cache.has(m):
		return _flat_cache[m]
	var f: BaseMaterial3D = m.duplicate()
	var avg := Color(1, 1, 1)
	if m.albedo_texture:
		var img := m.albedo_texture.get_image()
		if img:
			img = img.duplicate()
			if img.is_compressed():
				img.decompress()
			img.resize(1, 1, Image.INTERPOLATE_BILINEAR)
			avg = img.get_pixel(0, 0)
	f.albedo_color = m.albedo_color * avg
	f.albedo_texture = null
	f.normal_enabled = false
	f.normal_texture = null
	f.uv1_triplanar = false
	f.uv1_world_triplanar = false
	_flat_cache[m] = f
	return f


func _emissive(sm: ShaderMaterial) -> StandardMaterial3D:
	var path := sm.shader.resource_path if sm.shader else ""
	var col := Color(1.0, 0.45, 0.1)
	if "portal" in path or "beam" in path:
		col = Color(1.0, 0.7, 0.25)
	var m := StandardMaterial3D.new()
	m.albedo_color = col.darkened(0.3)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 2.0
	if "beam" in path:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = 0.35
	return m

extends SceneTree
func _aabb(n: Node, xf: Transform3D, acc: Array) -> void:
	var t := xf
	if n is Node3D: t = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var a: AABB = t * (n as MeshInstance3D).mesh.get_aabb()
		acc[0] = a if acc[0] == null else (acc[0] as AABB).merge(a)
		acc[1] += 1
	for c in n.get_children(): _aabb(c, t, acc)
func _init() -> void:
	var dirs := {"res://assets/nature/glTF/": ".gltf", "res://assets/village/glTF/": ".gltf", "res://assets/cave/": ".glb"}
	for d in dirs:
		for f in DirAccess.get_files_at(d):
			if not f.ends_with(dirs[d]): continue
			var ps: PackedScene = load(d + f)
			if ps == null: print("FAIL ", f); continue
			var n := ps.instantiate(); var acc := [null, 0]; _aabb(n, Transform3D(), acc)
			var a: AABB = acc[0]
			print("SZ %s meshes=%d pos=(%.2f,%.2f,%.2f) size=(%.2f,%.2f,%.2f)" % [f.get_basename(), acc[1], a.position.x, a.position.y, a.position.z, a.size.x, a.size.y, a.size.z])
			n.free()
	quit()

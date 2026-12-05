extends SceneTree
## Дерево сцены со скриптами: --script res://game/tools/probe_tree.gd -- <scene> <depth> [подстрока пути]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var root := (load(a[0]) as PackedScene).instantiate()
	var depth := int(a[1]) if a.size() > 1 else 3
	var filt: String = a[2] if a.size() > 2 else ""
	get_root().add_child(root)
	await process_frame
	_dump(root, root, 0, depth, filt)
	quit()

func _dump(root: Node, n: Node, d: int, maxd: int, filt: String) -> void:
	if d > maxd:
		return
	var path := String(root.get_path_to(n))
	if filt == "" or path.findn(filt) >= 0:
		var s: Script = n.get_script()
		var extra := ""
		if n is Node3D:
			var p: Vector3 = (n as Node3D).global_position
			extra = " (%.1f,%.1f,%.1f)" % [p.x, p.y, p.z]
		print("  ".repeat(d), n.name, " [", n.get_class(), "] ", s.resource_path.get_file() if s else "", extra, " kids=", n.get_child_count())
	for c in n.get_children():
		_dump(root, c, d + 1, maxd, filt)

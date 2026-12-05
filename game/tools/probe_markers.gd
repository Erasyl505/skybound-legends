extends SceneTree
## Выгрузка маркеров/ключевых узлов сцен (для расстановки контента). Запуск: --headless --script res://game/tools/probe_markers.gd -- <scene>
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var path: String = args[0] if args.size() > 0 else "res://game/First_Island_World.scn"
	var filt: String = args[1] if args.size() > 1 else ""
	var root := (load(path) as PackedScene).instantiate()
	get_root().add_child(root)
	await process_frame
	var out := []
	for n in root.find_children("*", "Node3D", true, false):
		var nm := String(n.name)
		var t := n.get_class()
		if t == "Marker3D" or nm.findn("spawn") >= 0 or nm.findn("npc") >= 0 or nm.findn("portal") >= 0 or nm.findn("gate") >= 0 or nm.findn("dungeon") >= 0 or nm.findn("boss") >= 0 or nm.findn("arena") >= 0 or nm.findn("entrance") >= 0 or nm.findn("marker") >= 0 or nm.findn("zone") >= 0 or (filt != "" and nm.findn(filt) >= 0):
			var p: Vector3 = (n as Node3D).global_position
			out.append("%s\t%s\t%s\t(%.1f, %.1f, %.1f)" % [t, nm, String(root.get_path_to(n)).left(90), p.x, p.y, p.z])
	print("COUNT ", out.size())
	for l in out.slice(0, 400):
		print(l)
	quit()

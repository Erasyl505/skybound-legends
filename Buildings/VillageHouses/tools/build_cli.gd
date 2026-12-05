extends SceneTree
## Godot --headless --path <проект> --script res://Buildings/VillageHouses/tools/build_cli.gd

func _initialize() -> void:
	var Writer = load("res://Buildings/VillageHouses/tools/village_scene_writer.gd")
	var err: Error = Writer.rebuild()
	print("VillageHouses build: ", "OK" if err == OK else "FAIL %d" % err)
	quit(0 if err == OK else 1)

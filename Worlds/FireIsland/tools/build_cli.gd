extends SceneTree
## Godot --headless --path <проект> --script res://Worlds/FireIsland/tools/build_cli.gd

func _initialize() -> void:
	var Writer = load("res://Worlds/FireIsland/tools/fire_scene_writer.gd")
	var err: Error = Writer.rebuild()
	print("FireIsland build: ", "OK" if err == OK else "FAIL %d" % err)
	quit(0 if err == OK else 1)

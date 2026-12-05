extends SceneTree
## Сборка из командной строки:
## Godot --headless --path <проект> --script res://Buildings/PirateAuctionHouse/tools/build_cli.gd

func _initialize() -> void:
	var Writer = load("res://Buildings/PirateAuctionHouse/tools/house_scene_writer.gd")
	var err: Error = Writer.rebuild()
	print("PirateAuctionHouse build: ", "OK" if err == OK else "FAIL %d" % err)
	quit(0 if err == OK else 1)

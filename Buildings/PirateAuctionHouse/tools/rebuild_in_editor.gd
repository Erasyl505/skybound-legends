@tool
extends EditorScript
## Пересобрать аукционный дом из редактора: откройте этот файл и нажмите File → Run (Ctrl+Shift+X).

func _run() -> void:
	var Writer = load("res://Buildings/PirateAuctionHouse/tools/house_scene_writer.gd")
	var err: Error = Writer.rebuild()
	print("PirateAuctionHouse: ", "готово" if err == OK else "ошибка %d" % err)
	EditorInterface.get_resource_filesystem().scan()

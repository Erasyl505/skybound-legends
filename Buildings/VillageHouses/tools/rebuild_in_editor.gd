@tool
extends EditorScript
## Пересобрать дома деревни из редактора: откройте файл и нажмите File → Run (Ctrl+Shift+X).

func _run() -> void:
	var Writer = load("res://Buildings/VillageHouses/tools/village_scene_writer.gd")
	var err: Error = Writer.rebuild()
	print("VillageHouses: ", "готово" if err == OK else "ошибка %d" % err)
	EditorInterface.get_resource_filesystem().scan()

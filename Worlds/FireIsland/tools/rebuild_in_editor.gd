@tool
extends EditorScript
## Открой этот файл в редакторе Godot и нажми File → Run (Ctrl+Shift+X), чтобы пересобрать остров.

func _run() -> void:
	var Writer = load("res://Worlds/FireIsland/tools/fire_scene_writer.gd")
	var err: Error = Writer.rebuild()
	print("FireIsland build: ", "OK" if err == OK else "FAIL %d" % err)
	EditorInterface.get_resource_filesystem().scan()

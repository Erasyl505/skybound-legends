extends SceneTree
## Проверка: все скрипты проекта загружаются и компилируются.
func _init() -> void:
	var bad := 0
	for d in ["res://game/rpg/", "res://game/scripts/", "res://Worlds/FireIsland/scripts/", "res://Characters/Heroes/scripts/"]:
		for f in DirAccess.get_files_at(d):
			if not f.ends_with(".gd"):
				continue
			var s := ResourceLoader.load(d + f, "", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
			if s == null or not s.can_instantiate():
				print("FAIL ", d + f)
				bad += 1
	print("CHECK DONE, failures: ", bad)
	quit()

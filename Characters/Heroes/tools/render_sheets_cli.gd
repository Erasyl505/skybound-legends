extends SceneTree
## Рендерит концепт-листы трёх классов в res://Characters/Heroes/concept/*.png.
## Запуск (НЕ headless): Godot --path <проект> --script res://Characters/Heroes/tools/render_sheets_cli.gd

const Sheet := preload("res://Characters/Heroes/ConceptSheet.tscn")
const NAMES := {"swordsman": "Swordsman_Kai_Mei", "paladin": "Paladin_Ryujin_Hana", "archer": "Archer_Ren_Yuna"}


func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	var dir := "res://Characters/Heroes/concept/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for cls in ["swordsman", "paladin", "archer"]:
		var s: Control = Sheet.instantiate()
		s.set("hero_class", cls)
		s.set("for_render", true)
		root.add_child(s)
		for i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var p: String = dir + "ConceptSheet_" + NAMES[cls] + ".png"
		print(cls, " ", img.get_size(), " -> ", img.save_png(ProjectSettings.globalize_path(p)))
		s.queue_free()
		await process_frame
	quit()

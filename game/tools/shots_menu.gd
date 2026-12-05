extends SceneTree
## Снимки главного меню, выбора героя и начала игры:
##   Godot --path . --script res://game/tools/shots_menu.gd -- <папка>

var out := ""


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	_run.call_deferred()


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, tag])
	print("[shot] ", tag)


func _run() -> void:
	var gs := root.get_node("GameState")
	gs.set("save_path", OS.get_user_data_dir() + "/test_save.json")
	gs.call("reset_progress")
	change_scene_to_file("res://game/First_Island_World.scn")
	await _wait(5.0)
	await _shot("m01_menu")
	await _wait(6.0)
	await _shot("m02_menu_later")
	var menu := current_scene.get_node("MainMenu")
	menu.call("_new_game")
	await _wait(4.5)
	await _shot("m03_select_kai")
	menu.set("cls", "paladin")
	menu.set("female", true)
	menu.call("_refresh")
	await _wait(1.0)
	await _shot("m04_select_hana")
	menu.set("cls", "archer")
	menu.set("female", false)
	menu.call("_refresh")
	await _wait(1.0)
	await _shot("m05_select_ren")
	menu.call("_start_game")
	await _wait(3.5)
	await _shot("m06_game_start")
	var pl := current_scene.get_node("GameLayer/Player")
	print("player script: ", pl.get_script().resource_path, " hero=", pl.get("hero_id"), " frozen=", pl.get("frozen"))
	var e := InputEventKey.new()
	e.physical_keycode = KEY_W
	e.pressed = true
	Input.parse_input_event(e)
	await _wait(2.5)
	e = InputEventKey.new()
	e.physical_keycode = KEY_W
	e.pressed = false
	Input.parse_input_event(e)
	await _wait(0.6)
	await _shot("m07_walked")
	print("pos ", (pl as Node3D).global_position)
	gs.call("notify", "Ворота гробницы содрогнулись. Где-то в глубине пробудилась древняя сила…", 5.0)
	gs.call("set_paused", false)
	await _wait(1.2)
	await _shot("m08_scroll")
	gs.call("set_paused", true)
	await _wait(0.5)
	await _shot("m09_pause")
	gs.call("set_paused", false)
	quit()

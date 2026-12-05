extends Node3D
## Витрина всех героев: кликни по герою (или нажми 1–6), чтобы сразу играть за него на Огненном острове.

const HeroData := preload("res://Characters/Heroes/scripts/hero_data.gd")
const PLAY_SCENE := "res://Characters/Heroes/PlayFireIsland.tscn"
const ORDER := ["kai", "mei", "ryujin", "hana", "ren", "yuna"]
const NODES := ["Kai", "Mei", "Ryujin", "Hana", "Ren", "Yuna"]


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var layer := CanvasLayer.new()
	add_child(layer)
	var l := Label.new()
	l.text = "Кликни по герою или нажми 1–6, чтобы играть за него"
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	l.position = Vector2(30, 20)
	layer.add_child(l)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		var k: int = e.physical_keycode - KEY_1
		if k >= 0 and k < 6:
			_play(k)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return
		var best := -1
		var best_d := 140.0
		for i in NODES.size():
			var n := get_node_or_null(NODES[i]) as Node3D
			if n == null:
				continue
			var p := n.global_position + Vector3(0, 0.9, 0)
			if cam.is_position_behind(p):
				continue
			var d := cam.unproject_position(p).distance_to(e.position)
			if d < best_d:
				best_d = d
				best = i
		if best >= 0:
			_play(best)


func _play(i: int) -> void:
	HeroData.select(ORDER[i])
	get_tree().change_scene_to_file(PLAY_SCENE)

extends SceneTree
## Автотест героя в настоящей игровой сцене: имитирует нажатия, пишет журнал и делает скриншоты.
## Godot --path <проект> --script res://Characters/Heroes/tools/play_test_cli.gd -- <hero_id> <папка_для_png>

const HeroData := preload("res://Characters/Heroes/scripts/hero_data.gd")

var out := ""
var id := ""
var pl: Node


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	id = a[0]
	out = a[1]
	root.size = Vector2i(1600, 900)
	HeroData.select(id)
	change_scene_to_file("res://Characters/Heroes/PlayFireIsland.tscn")
	_run()


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _act(n: String, pressed: bool) -> void:
	var e := InputEventAction.new()
	e.action = n
	e.pressed = pressed
	Input.parse_input_event(e)
	if pressed:
		Input.action_press(n)
	else:
		Input.action_release(n)


func _tap(n: String) -> void:
	_act(n, true)
	await process_frame
	await process_frame
	_act(n, false)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, id, tag])
	_log(tag)


func _log(tag: String) -> void:
	var dummies := []
	for d in current_scene.get_tree().get_nodes_in_group("enemies"):
		dummies.append(int(d.get("hp")))
	print("[%s] state=%s anim=%s hp=%.0f st=%.0f vel=%.1f pos=%s enemies=%s" % [tag, pl.get("state"), pl.get("anim").call("current"),
		float(pl.get("hp")), float(pl.get("stamina")), Vector3(pl.velocity.x, 0, pl.velocity.z).length(), str(pl.global_position.snapped(Vector3.ONE * 0.1)), str(dummies)])


func _face(target: Vector3) -> void:
	var d: Vector3 = target - pl.global_position
	pl.set("_yaw", atan2(-d.x, -d.z))
	pl.set("_pitch", -0.2)


func _run() -> void:
	await _wait(1.0)
	pl = current_scene.get_node("HeroPlayer")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _wait(1.0)
	await _shot("00_idle")
	var cls: String = pl.get("cls")
	# Общая локомоция.
	pl.set("_yaw", PI * 0.5)
	_act("move_forward", true)
	await _wait(0.8)
	await _shot("01_run")
	_act("sprint", true)
	await _wait(0.8)
	await _shot("02_sprint")
	_act("sprint", false)
	_act("move_forward", false)
	await _wait(0.15)
	await _shot("03_stop")
	await _wait(0.8)
	await _tap("jump")
	await _wait(0.3)
	await _shot("04_jump")
	await _wait(1.0)
	await _tap("crouch")
	_act("move_left", true)
	await _wait(0.6)
	await _shot("05_crouch_walk")
	_act("move_left", false)
	await _tap("crouch")
	await _wait(0.5)
	_act("move_right", true)
	await _tap("dodge")
	await _wait(0.15)
	await _shot("06_dodge")
	_act("move_right", false)
	await _wait(1.0)
	await _tap("sit")
	await _wait(1.6)
	await _shot("07_sit")
	await _tap("sit")
	await _wait(1.4)
	match cls:
		"swordsman":
			await _sword()
		"paladin":
			await _paladin()
		"archer":
			await _archer()
	_log("end")
	quit()


func _approach(target: Vector3, stop_dist: float) -> void:
	_face(target)
	_act("move_forward", true)
	for i in 200:
		await physics_frame
		_face(target)
		var d: Vector3 = target - pl.global_position
		d.y = 0
		if d.length() < stop_dist:
			break
	_act("move_forward", false)
	await _wait(0.4)


func _sword() -> void:
	var d2: Vector3 = current_scene.get_node("TrainingDummy2").global_position
	await _approach(d2, 2.0)
	_face(d2)
	for i in 4:
		await _tap("attack")
		await _wait(0.12 if i < 3 else 0.2)
		await _shot("10_combo%d" % (i + 1))
		await _wait(0.18)
	await _wait(1.0)
	_act("attack", true)
	await _wait(1.0)
	await _shot("11_hold_heavy")
	_act("attack", false)
	await _wait(1.2)
	await _tap("special")
	await _wait(0.25)
	await _shot("12_spin")
	await _wait(0.8)
	pl.set("stamina", 100.0)
	await _tap("ability")
	await _wait(0.3)
	await _shot("13_dash")
	await _wait(1.0)
	var sp: Vector3 = current_scene.get_node("SparringDummy").global_position
	await _approach(sp, 2.6)
	_act("aim_block", true)
	for i in 10:
		_face(sp)
		await _wait(0.5)
		if i == 3:
			await _shot("14_guard")
	_log("after_guard")
	_act("aim_block", false)
	await _tap("jump")
	await _wait(0.25)
	await _tap("attack")
	await _wait(0.15)
	await _shot("15_air")
	await _wait(1.0)


func _paladin() -> void:
	var sp: Vector3 = current_scene.get_node("SparringDummy").global_position
	await _approach(sp, 2.6)
	_face(sp)
	_act("aim_block", true)
	for i in 14:
		_face(sp)
		await _wait(0.5)
		if i == 2:
			await _shot("10_block")
		_log("block_%d" % i)
	_act("aim_block", false)
	await _wait(0.4)
	_act("move_back", true)
	_act("aim_block", true)
	await _wait(0.5)
	await _shot("11_block_walk_back")
	_act("move_back", false)
	await _tap("attack")
	await _wait(0.12)
	await _shot("12_counter")
	_act("aim_block", false)
	await _wait(1.0)
	pl.set("stamina", 120.0)
	_face(sp)
	await _tap("ability")
	await _wait(0.32)
	await _shot("13_shield_bash")
	await _wait(1.0)
	var d2: Vector3 = current_scene.get_node("TrainingDummy2").global_position
	await _approach(d2, 2.2)
	for i in 3:
		await _tap("attack")
		await _wait(0.5)
		await _shot("14_heavy%d" % (i + 1))
		await _wait(0.45)
	await _wait(0.8)
	_act("attack", true)
	await _wait(1.9)
	await _shot("15_charge")
	_act("attack", false)
	await _wait(0.2)
	await _shot("16_charged_strike")
	await _wait(1.2)
	pl.set("stamina", 120.0)
	await _tap("special")
	await _wait(0.5)
	await _shot("17_slam_air")
	await _wait(0.4)
	await _shot("18_slam_hit")
	await _wait(1.0)


func _archer() -> void:
	pl.global_position = Vector3(0, 24.3, 21)
	pl.velocity = Vector3.ZERO
	await _wait(0.5)
	var d2: Vector3 = current_scene.get_node("TrainingDummy2").global_position + Vector3(0, 1.2, 0)

	_face(d2)
	_act("aim_block", true)
	await _wait(0.5)
	_face(d2)
	pl.set("_pitch", 0.02)
	await _shot("10_aim")
	_act("attack", true)
	await _wait(0.5)
	await _shot("11_draw_half")
	await _wait(0.7)
	await _shot("12_draw_full")
	_act("attack", false)
	await _wait(0.06)
	await _shot("13_release")
	await _wait(0.5)
	_log("after_shot")
	_act("move_left", true)
	_act("attack", true)
	await _wait(0.8)
	await _shot("14_aim_walk")
	_act("attack", false)
	_act("move_left", false)
	await _wait(0.4)
	_act("aim_block", false)
	await _wait(0.4)
	_face(current_scene.get_node("TrainingDummy1").global_position)
	await _tap("ability")
	await _wait(0.55)
	await _shot("15_rapid")
	await _wait(1.0)
	pl.set("stamina", 100.0)
	await _tap("special")
	await _wait(1.1)
	await _shot("16_special")
	await _wait(1.0)
	await _tap("attack")
	await _wait(0.5)
	await _shot("17_quick")
	await _wait(1.0)

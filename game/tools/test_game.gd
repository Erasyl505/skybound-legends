extends SceneTree
## Полный автотест игры (с окном, делает снимки):
##   Godot_console.exe --path <проект> --script res://game/tools/test_game.gd -- <папка_для_снимков>
## Прогресс пишется во временный файл сохранения — настоящее сохранение игрока не трогается.

const WORLD := "res://game/First_Island_World.scn"
const DUNGEON := "res://game/SkeletonKingDungeon.scn"
const FINAL := "res://game/FinalChamber.scn"

var out := ""
var gs: Node
var pl: CharacterBody3D
var fails: Array = []
var checks := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	_run.call_deferred()


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, tag])
	print("[shot] ", tag)


func check(name: String, ok: bool, info: String = "") -> void:
	checks += 1
	print("[check] ", "OK  " if ok else "FAIL", " ", name, "  ", info)
	if not ok:
		fails.append(name)


func key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func press(k: Key) -> void:
	key(k, true)
	await _wait(0.15)
	key(k, false)
	await _wait(0.15)


func load_scene(path: String, spawn: String = "") -> void:
	gs.set("spawn_point", spawn)
	change_scene_to_file(path)
	await _wait(2.5)
	pl = (current_scene.get_node_or_null("GameLayer/Player") if current_scene.has_node("GameLayer/Player") else current_scene.get_node_or_null("Player")) as CharacterBody3D
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func gy(x: float, z: float) -> float:
	var sp: PhysicsDirectSpaceState3D = (current_scene as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 400, z), Vector3(x, -100, z))
	q.exclude = [pl.get_rid()]
	var r: Dictionary = sp.intersect_ray(q)
	return float(r.position.y) if not r.is_empty() else 0.0


func put(p: Vector3, yaw: float, pitch: float = -6.0) -> void:
	if pl.has_method("place"):
		pl.call("place", p + Vector3(0, 0.1, 0), yaw, deg_to_rad(pitch) - 0.12)
		return
	pl.global_position = p + Vector3(0, 0.1, 0)
	pl.velocity = Vector3.ZERO
	pl.rotation.y = yaw
	(pl.get_node("Head") as Node3D).rotation.x = deg_to_rad(pitch)


## поворот игрока из a к точке b
func face(a: Vector3, b: Vector3) -> float:
	var d := b - a
	return atan2(-d.x, -d.z)


func view(tag: String, x: float, z: float, tx: float, tz: float, pitch: float = -4.0, dy: float = 0.0, t: float = 1.0) -> void:
	var p := Vector3(x, gy(x, z) + dy, z)
	put(p, face(p, Vector3(tx, p.y, tz)), pitch)
	await _wait(t)
	await _shot(tag)


func _run() -> void:
	await _wait(0.5)
	gs = root.get_node("GameState")
	gs.set("save_path", OS.get_user_data_dir() + "/test_save.json")
	gs.set("menu_done", true)
	Engine.set_meta("selected_hero", "ren")
	var a := OS.get_cmdline_user_args()
	var ph: Array = a.slice(1) if a.size() > 1 else ["island", "gate", "dungeon", "final"]
	if "island" in ph:
		gs.call("reset_progress")
		await _island_views()
		await _walk_test()
		await _dungeon_gate_test()
		await _colosseum_test()
	if "gate" in ph:
		if not "island" in ph:
			gs.call("load_game")
			await load_scene(WORLD, "FinalGate_Return")
		await _gate_cases()
	if "dungeon" in ph:
		await _dungeon_test()
	if "final" in ph:
		await _final_test()
	print("==== RESULT: ", checks - fails.size(), "/", checks, " passed. FAILS: ", fails)
	quit(0 if fails.is_empty() else 1)


# ---------------------------------------------------------------- остров: снимки

func _island_views() -> void:
	await load_scene(WORLD)
	check("player spawned in village", pl.global_position.distance_to(Vector3(0, 24, 262)) < 3.0, str(pl.global_position))
	check("game state autoload", gs != null)
	await _wait(1.0)
	check("player stands on ground", pl.is_on_floor() and pl.global_position.y > 22.0, str(pl.global_position))
	await _shot("i01_spawn")
	await view("i02_plaza", -2, 172, -2, 150, -6)
	await view("i03_plaza_close", 8, 158, -2, 150, -10)
	await view("i04_tavern_street", 8, 130, 25, 128, -2)
	await view("i05_store_smithy", -4, 168, 20, 169, -2)
	await view("i06_rook_balcony", -4, 190, 5, 201, 16)
	await view("i07_healer_courtyard", -19, 266, -19, 250, -10)
	await view("i08_damaged_house", -97, 80, -84, 80, -4)
	await view("i09_houses_row", -40, 200, -10, 200, -2)
	await view("i10_dungeon_gate", 40, -372, 40, -407, 12)
	await view("i11_dungeon_plaza", 64, -360, 30, -395, 4)
	await view("i12_colosseum", -580, -280, -620, -280, 4)
	await view("i13_colosseum_wide", -620, -236, -620, -300, 10, 0.0)
	await view("i14_hidden_gate", 925, 392, 925, 440, 12)
	await view("i15_hidden_gate_close", 925, 418, 925, 440, 6)
	await view("i16_mural", 886, 462, 882, 470, 0)
	await view("i17_viewpoint", 994, 330, 1040, 390, -4)
	await view("i18_sky_islands", 0, 330, 0, 900, 6, 60.0, 0.25)
	await view("i19_waterfall_massif", 960, 380, 925, 450, 6)


func _walk_test() -> void:
	put(Vector3(0, gy(0, 262), 262), 0.0, 0)
	await _wait(0.5)
	var p0 := pl.global_position
	key(KEY_W, true)
	await _wait(1.2)
	key(KEY_W, false)
	await _wait(0.3)
	check("player walks (W)", pl.global_position.distance_to(p0) > 2.0, "%.1f m" % pl.global_position.distance_to(p0))


# ---------------------------------------------------------------- врата Короля-Скелета

func _dungeon_gate_test() -> void:
	var door := current_scene.get_node("GameLayer/SkeletonKingGate")
	var portal := door.get_node("Portal")
	check("skeleton gate: portal closed at start", not bool(portal.get("enabled")))
	var use := door.get_node("Use") as Node3D
	put(use.global_position + Vector3(0, 0.3, 0), face(use.global_position, door.global_position), 8)
	await _wait(0.6)
	await _shot("g01_gate_closed")
	await press(KEY_E)
	await _wait(2.5)
	await _shot("g02_gate_opening")
	await _wait(5.0)
	check("skeleton gate: opened by E", bool(portal.get("enabled")), "")
	check("skeleton gate: state saved", bool(gs.call("get_flag", "skeleton_gate_open", false)))
	await _shot("g03_gate_open")


# ---------------------------------------------------------------- колизей

func _colosseum_test() -> void:
	var arena := current_scene.get_node("GameLayer/ColosseumArena")
	var boss := arena.get_node("Boss") as Node3D
	check("colossus: asleep before fight", String(boss.get("state")) == "sleep")
	check("artifact: cannot be taken before boss", not bool(gs.call("collect_artifact", "heart_colossus")))
	var c: Vector3 = (arena as Node3D).global_position
	put(c + Vector3(30, 0.3, 0), face(c + Vector3(30, 0, 0), c), 0)
	await _wait(2.5)
	check("colosseum: arena started", String(arena.get("state")) in ["intro", "fight"], String(arena.get("state")))
	await _shot("c01_intro")
	await _wait(4.0)
	var closed := 0
	for k in 4:
		if not bool(arena.get_node("Gate%d" % k).get("is_open")):
			closed += 1
	check("colosseum: 4 gates closed", closed == 4, str(closed))
	check("colossus: awake", String(boss.get("state")) not in ["sleep", "wake"], String(boss.get("state")))
	put(c + Vector3(14, 0.3, 4), face(c + Vector3(14, 0, 4), boss.global_position), 2)
	await _wait(2.0)
	await _shot("c02_fight")
	var hp0 := float(boss.get("hp"))
	boss.call("take_damage", hp0 * 0.6, pl, false)
	await _wait(0.5)
	check("colossus: phase 2 below half hp", float(boss.get("hp")) < hp0 * 0.5)
	boss.call("take_damage", 99999.0, pl, false)
	await _wait(4.0)
	check("colossus: defeated", bool(gs.call("boss_defeated", "stone_colossus")))
	check("colosseum: gates reopened", bool(arena.get_node("Gate0").get("is_open")))
	var drop := arena.get_node_or_null("Reward/Drop") as Node3D
	check("artifact: dropped by colossus", drop != null)
	if drop != null:
		await _wait(0.5)
		put(drop.global_position + Vector3(2.0, 0.2, 0), face(drop.global_position + Vector3(2, 0, 0), drop.global_position), -12)
		await _wait(0.8)
		await _shot("c03_artifact_drop")
		await press(KEY_E)
		await _wait(2.0)
		check("artifact: Heart of the Colossus collected", bool(gs.call("has_artifact", "heart_colossus")))
		await _shot("c04_collected")
	# повторный визит: босс не возрождается, артефакт не выпадает второй раз
	await load_scene(WORLD, "Colosseum_Spawn")
	arena = current_scene.get_node("GameLayer/ColosseumArena")
	await _wait(1.0)
	check("colosseum reload: boss stays dead", not (arena.get_node("Boss") as Node3D).visible or String(arena.get_node("Boss").get("state")) == "dead")
	check("colosseum reload: no second artifact", arena.get_node_or_null("Reward/Drop") == null)


# ---------------------------------------------------------------- Великие врата: случаи 1–9

func _gate_cases() -> void:
	var gate := current_scene.get_node("GameLayer/HiddenFinalGate")
	# 1. только Сердце Колосса: остальные гнёзда сообщают, что артефакта нет
	check("1. magma socket: missing", String(gate.call("try_insert", "core_magma_tyrant", "core_magma_tyrant")) == "missing")
	check("1. frost socket: missing", String(gate.call("try_insert", "heart_frost_yeti", "heart_frost_yeti")) == "missing")
	# 2. неверный артефакт в гнездо отвергается и не тратится
	check("2. wrong item rejected", String(gate.call("try_insert", "core_magma_tyrant", "heart_colossus")) == "wrong")
	check("2. wrong item not consumed", bool(gs.call("has_artifact", "heart_colossus")) and not bool(gs.call("is_inserted", "core_magma_tyrant")))
	# 3. вставка клавишей E у своего гнезда
	var s := gate.get_node("Sockets/heart_colossus") as Node3D
	put(s.global_position + Vector3(0, 0.2, -2.2), face(s.global_position + Vector3(0, 0, -2.2), s.global_position), -14)
	await _wait(0.5)
	await _shot("h01_socket_prompt")
	await press(KEY_E)
	await _wait(1.0)
	check("3. heart inserted with E", bool(gs.call("is_inserted", "heart_colossus")))
	check("3. socket glows", (s.get_node("Glow") as Node3D).visible)
	await _shot("h02_socket_lit")
	# 4. повторная вставка невозможна
	check("4. duplicate prevented", String(gate.call("try_insert", "heart_colossus", "heart_colossus")) == "done")
	check("4. gate still sealed", String(gate.get("state")) == "sealed")
	# 5. сохранение и загрузка: вставленный артефакт остаётся в гнезде
	gs.call("save_game")
	gs.call("from_dict", {})
	gs.call("load_game")
	await load_scene(WORLD, "FinalGate_Return")
	gate = current_scene.get_node("GameLayer/HiddenFinalGate")
	await _wait(0.5)
	check("5. reload keeps socket", bool(gs.call("is_inserted", "heart_colossus")) and (gate.get_node("Sockets/heart_colossus/Glow") as Node3D).visible)
	check("5. reload others empty", not (gate.get_node("Sockets/heart_frost_yeti/Glow") as Node3D).visible)
	check("5. reload spawn at gate", pl.global_position.distance_to(gate.global_position) < 20.0, str(pl.global_position))
	# 6. другие артефакты — от боссов других островов (здесь выдаём через GameState, как после их победы)
	for b: Array in [["frostbound_yeti", "heart_frost_yeti"], ["magma_tyrant", "core_magma_tyrant"]]:
		gs.call("defeat_boss", b[0])
		gs.call("collect_artifact", b[1])
	check("6. other artifacts owned", bool(gs.call("has_artifact", "heart_frost_yeti")) and bool(gs.call("has_artifact", "core_magma_tyrant")))
	# 7. порядок любой: сначала лёд, потом огонь
	check("7. frost inserted", String(gate.call("try_insert", "heart_frost_yeti", "heart_frost_yeti")) == "ok")
	check("7. gate sealed with 2 of 3", String(gate.get("state")) == "sealed")
	await _wait(0.5)
	await view("h03_two_sockets", 925, 402, 925, 440, 10)
	check("7. fire inserted", String(gate.call("try_insert", "core_magma_tyrant", "core_magma_tyrant")) == "ok")
	# 8. последовательность открытия
	await _wait(1.0)
	check("8. opening started", String(gate.get("state")) == "opening", String(gate.get("state")))
	await _wait(2.5)
	await _shot("h04_opening_a")
	await _wait(3.0)
	await _shot("h05_opening_b")
	await _wait(6.0)
	check("8. gate open", String(gate.get("state")) == "open", String(gate.get("state")))
	check("8. portal enabled", bool(gate.get_node("Portal").get("enabled")))
	check("8. gate state saved", bool(gs.get("gate_open")))
	await view("h06_gate_open", 925, 404, 925, 440, 8)
	await view("h07_gate_inside", 925, 430, 925, 460, 2)
	# 9. после загрузки врата сразу открыты, артефакты остаются у игрока
	gs.call("save_game")
	gs.call("from_dict", {})
	gs.call("load_game")
	await load_scene(WORLD, "FinalGate_Return")
	gate = current_scene.get_node("GameLayer/HiddenFinalGate")
	await _wait(0.5)
	check("9. reload: gate open", String(gate.get("state")) == "open" and bool(gate.get_node("Portal").get("enabled")))
	check("9. artifacts permanent", bool(gs.call("has_artifact", "heart_colossus")) and bool(gs.call("has_artifact", "core_magma_tyrant")) and bool(gs.call("has_artifact", "heart_frost_yeti")))
	# испорченное сохранение: вставлено без артефакта — не принимается
	gs.call("from_dict", {"sockets": {"heart_colossus": true}, "gate_open": true})
	check("9. corrupt save rejected", not bool(gs.call("is_inserted", "heart_colossus")) and not bool(gs.get("gate_open")))
	gs.call("load_game")


# ---------------------------------------------------------------- подземелье Короля-Скелета

func cell(c: int, r: int, l: int) -> Vector3:
	return Vector3(-165.0 + 6.0 * c + 3.0, -19.5 + 3.0 * l, -244.6 - 6.0 * r - 3.0)


func dview(tag: String, c: Vector2i, l: int, yaw_deg: float, pitch: float = -6.0, off: Vector3 = Vector3.ZERO) -> void:
	put(cell(c.x, c.y, l) + off, deg_to_rad(yaw_deg), pitch)
	await _wait(1.0)
	await _shot(tag)


func _dungeon_test() -> void:
	await load_scene(DUNGEON, "FromIsland")
	check("dungeon: spawn at entrance", pl.global_position.distance_to(cell(27, 0, 19)) < 3.0, str(pl.global_position))
	await _wait(0.5)
	await _shot("d01_entrance")
	await dview("d02_forgotten_hall", Vector2i(27, 7), 15, 0, 4, Vector3(0, 0, 2))
	await dview("d03_guard_quarters", Vector2i(21, 9), 15, 90, -4)
	await dview("d04_sunken", Vector2i(14, 14), 15, 90, -14)
	await dview("d05_sunken_b", Vector2i(8, 14), 15, -90, -12)
	await dview("d06_trial", Vector2i(8, 19), 13, 0, 0, Vector3(0, 0, 2))
	await dview("d07_mechanism", Vector2i(23, 21), 13, -90, -4)
	await dview("d08_labyrinth", Vector2i(42, 20), 9, 0, 0)
	await dview("d09_corridor", Vector2i(39, 34), 3, 90, 2)
	await dview("d10_throne_entry", Vector2i(34, 34), 3, 90, 4)
	var dg := current_scene.get_node("VolcanoDungeon")
	var arena := dg.get_node("Arena")
	var boss := arena.get_node("Boss") as Node3D
	check("dungeon: boss is Skeleton King", String(boss.get("title")) == "Король-Скелет")
	# вход в тронный зал → облёт → бой
	put(cell(31, 33, 3), deg_to_rad(90), 0)
	await _wait(2.0)
	check("throne: awakening started", String(arena.get("state")) in ["intro", "fight"], String(arena.get("state")))
	await _shot("d11_awakening")
	await _wait(5.5)
	check("throne: fight", String(arena.get("state")) == "fight", String(arena.get("state")))
	put(boss.global_position + Vector3(0, 0.2, 9), 0.0, 2)
	await _wait(0.5)
	await _shot("d12_king")
	boss.call("take_damage", 99999.0, pl, false)
	await _wait(4.0)
	check("throne: king defeated", bool(gs.call("get_flag", "skeleton_king_defeated", false)) and bool(gs.call("boss_defeated", "skeleton_king")))
	check("throne: treasury opened", bool(arena.get_node("TreasuryDoor").get("is_open")))
	# выход на остров
	var ex := dg.get_node("Exit/ExitPortal") as Area3D
	pl.global_position = ex.global_position + Vector3(0, -2.4, 0)
	pl.velocity = Vector3.ZERO
	await _wait(3.0)
	pl = (current_scene.get_node_or_null("GameLayer/Player") if current_scene.has_node("GameLayer/Player") else current_scene.get_node_or_null("Player")) as CharacterBody3D
	check("dungeon exit: back on island", String(current_scene.scene_file_path) == WORLD and pl.global_position.distance_to(Vector3(40, 76, -386)) < 4.0, "%s %s" % [current_scene.scene_file_path, pl.global_position])


# ---------------------------------------------------------------- финальный зал

func _final_test() -> void:
	await load_scene(FINAL, "FromGate")
	check("final: spawn at gate", pl.global_position.distance_to(Vector3(0, 0, 47)) < 3.0, str(pl.global_position))
	await _wait(0.5)
	await _shot("f01_hall")
	put(Vector3(-30, 0.2, 30), face(Vector3(-30, 0, 30), Vector3.ZERO), 6)
	await _wait(0.2)
	var arena := current_scene.get_node("Arena")
	var boss := arena.get_node("Boss") as Node3D
	check("final: boss hidden in platform", boss.global_position.y < -3.0, str(boss.global_position))
	await _shot("f02_hall_side")
	put(Vector3(0, 0.2, 34), 0.0, 2)
	await _wait(2.5)
	check("final: intro", String(arena.get("state")) == "intro", String(arena.get("state")))
	await _shot("f03_intro_rise")
	await _wait(5.5)
	check("final: fight", String(arena.get("state")) == "fight", String(arena.get("state")))
	check("final: boss risen", boss.global_position.y > -0.5, str(boss.global_position))
	check("final: entry portcullis closed", not bool(arena.get_node("EntryPortcullis").get("is_open")))
	put(boss.global_position + Vector3(0, 0, 14), 0.0, 6)
	await _wait(0.4)
	await _shot("f04_void_lord")
	boss.call("take_damage", float(boss.get("max_hp")) * 0.55, pl, false)
	await _wait(1.0)
	var lc := (current_scene.get_node("PhaseLights/Phase0") as OmniLight3D).light_color
	check("final: phase 2 light", lc.r > 0.75, str(lc))
	await _shot("f05_phase2")
	boss.call("take_damage", 99999.0, pl, false)
	await _wait(4.0)
	check("final: villain defeated", bool(gs.call("get_flag", "final_boss_defeated", false)))
	check("final: exit opened", bool(current_scene.get_node("ExitPortal").get("enabled")))
	await _shot("f06_victory")

extends Node
## Автотест SKYBOUND LEGENDS (запуск: godot --headless --path . -- autotest [part]).
## Проходит игру по шагам и печатает TEST OK / TEST FAIL. Части: all (по умолчанию), story, islands.

var rpg: Node
var gs: Node
var w: Node
var fails := 0
var oks := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rpg = get_node("/root/RPG")
	gs = get_node("/root/GameState")
	w = get_node("/root/World")
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	if cond:
		oks += 1
		print("TEST OK   ", what)
	else:
		fails += 1
		print("TEST FAIL ", what)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func secs(t: float) -> void:
	await get_tree().create_timer(t).timeout


func pl() -> CharacterBody3D:
	return get_tree().get_first_node_in_group("player") as CharacterBody3D


func hud() -> Node:
	return get_tree().get_first_node_in_group("rpg_hud")


func tp(x: float, z: float) -> void:
	var y: float = w.call("_ground", x, z)
	pl().call("place", Vector3(x, y + 0.4, z), 0.0)
	await frames(3)


func press(action: String) -> void:
	Input.action_press(action)
	await frames(2)
	Input.action_release(action)
	await frames(1)


func goto(path: String, spawn: String = "") -> void:
	gs.set("spawn_point", spawn)
	get_tree().change_scene_to_file(path)
	await secs(2.5)
	await frames(10)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var part := String(args[1]) if args.size() > 1 else "all"
	print("TEST START part=", part)
	await secs(2.0)
	if part in ["all", "story"]:
		await _story()
	if part in ["all", "islands"]:
		await _islands()
	print("TEST DONE ok=%d fail=%d" % [oks, fails])
	get_tree().quit()


func _story() -> void:
	# 1. главное меню
	var menu := get_tree().current_scene.get_node_or_null("MainMenu")
	ok(menu != null, "главное меню открыто при запуске")
	if menu == null:
		return
	var texts: Array = []
	for b in menu.find_children("*", "Button", true, false):
		texts.append((b as Button).text)
	for t: String in ["Начать игру", "Продолжить", "Выбор персонажа", "Настройки", "Настройки графики", "Настройки звука", "Управление", "Выход"]:
		ok(texts.has(t), "кнопка меню «%s»" % t)
	menu.call("_open_settings", "controls")
	await frames(3)
	ok(menu.get("settings_box").get("tab") == "controls", "вкладка «Управление» открывается")
	menu.call("_show", "main")
	# 2. выбор класса → подтверждение → вступление
	menu.call("_go_select", false)
	menu.set("cls", "paladin")
	menu.set("female", true)
	menu.call("_refresh")
	menu.call("_start_game")
	await secs(1.6)
	ok(get_tree().current_scene.scene_file_path.ends_with("Intro.tscn"), "после выбора класса — вступление в библиотеке")
	ok(String(rpg.get("cls")) == "paladin", "класс Маг (паладин Света) выбран")
	await secs(3.0)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_SPACE
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(3)
	var evr := InputEventKey.new()
	evr.physical_keycode = KEY_SPACE
	evr.pressed = false
	Input.parse_input_event(evr)
	await secs(3.5)
	ok(get_tree().current_scene.scene_file_path.ends_with("First_Island_World.scn"), "вступление пропускается, герой на острове")
	ok(bool(gs.call("get_flag", "intro_seen", false)), "флаг intro_seen — вступление не повторится")
	await secs(2.0)
	# пропуск облёта
	Input.action_press("ui_cancel")
	await frames(3)
	Input.action_release("ui_cancel")
	await secs(2.5)
	ok(bool(gs.call("get_flag", "woke", false)), "рассвет и пробуждение героя")
	ok(hud() != null, "HUD создан")
	ok(String(rpg.call("quest_state", "c0_home")) == "active", "пролог «Утро наследника» активен")
	ok(not bool(pl().get("frozen")), "управление героем после пробуждения")
	# медальон
	var med: Node3D = w.get("_medallion")
	ok(med != null, "медальон на столе у дома")
	if med != null:
		pl().global_position = med.global_position + Vector3(1.0, -0.6, 0)
		await frames(2)
		Input.action_press("interact")
		await secs(0.4)
		Input.action_release("interact")
	ok(bool(gs.call("get_flag", "medallion_taken", false)), "медальон взят")
	# прощание с соседями
	hud().call("open_dialogue", "healer", null)
	hud().call("close_all")
	hud().call("open_dialogue", "merchant", null)
	hud().call("close_all")
	await frames(3)
	ok(bool(rpg.call("quest_done", "c0_home")), "пролог завершён после прощания")
	ok(String(rpg.call("quest_state", "c1_guild")) == "active", "задание «Первые шаги» выдано")
	ok(w.call("quest_target") != null, "маркер цели задания на карте")
	# гильдия
	hud().call("open_dialogue", "registrar", null)
	hud().call("_dlg_action", "license", "")
	hud().call("close_all")
	hud().call("open_dialogue", "hunter", null)
	hud().call("close_all")
	ok(int(rpg.call("count", "q_license")) == 1, "удостоверение авантюриста получено")
	await tp(-185, 150)
	await secs(0.6)
	ok(bool(rpg.call("quest_done", "c1_guild")), "«Первые шаги» выполнено у леса")
	ok(String(rpg.call("quest_state", "c1_elder")) == "active", "следующее сюжетное задание — староста")
	# зона прокачки и мобы
	await tp(-232, 172)
	await secs(1.5)
	var mobs := get_tree().get_nodes_in_group("mobs")
	ok(mobs.size() >= 4, "мобы появились в зоне (%d)" % mobs.size())
	var xp0 := int(rpg.get("xp")) + int(rpg.get("level")) * 100000
	if mobs.size() > 0:
		var m: Node = mobs[0]
		m.call("take_damage", 99999.0, pl(), false)
		await secs(0.5)
		ok(String(m.get("state")) == "dead", "моб погибает")
	ok(int(rpg.get("xp")) + int(rpg.get("level")) * 100000 > xp0, "опыт за убийство начислен")
	await secs(1.5)
	# окна интерфейса
	for win: String in ["inventory", "stats", "skills", "quests", "map", "artifacts", "smith", "auction"]:
		hud().call("toggle_window", win)
		await frames(2)
		ok(hud().get("_open") == win, "окно «%s» открывается" % win)
		hud().call("close_all")
	hud().call("toggle_window", "shop", "emerald_general")
	await frames(2)
	ok(hud().get("_open") == "shop", "окно магазина")
	var g0 := int(rpg.get("gold"))
	var r: String = rpg.call("buy", "p_hp_s", 1)
	ok(r == "" and int(rpg.get("gold")) < g0, "покупка зелья")
	hud().call("close_all")
	# прокачка: опыт, очки, навыки
	rpg.call("add_xp", 3000)
	ok(int(rpg.get("level")) >= 5, "уровень растёт (%d)" % int(rpg.get("level")))
	ok(bool(rpg.call("add_stat", "mag")), "очко характеристики вкладывается")
	var sk: Array = rpg.call("class_skills")
	var lr: String = rpg.call("learn_skill", String(sk[0]["id"]))
	ok(lr == "", "навык изучается")
	pl().set("stamina", 100.0)
	w.call("use_skill", 0)
	await frames(3)
	ok(float((hud().get("skills_cd") as Array)[0]) > 0.0, "навык применяется (перезарядка)")
	# инвентарь: экипировка и сравнение
	rpg.call("add_item", "w_staff_2" if true else "", 1)
	var inv: Array = rpg.get("inventory")
	ok(inv.size() > 0, "предметы в инвентаре (%d)" % inv.size())
	# сохранение и загрузка
	ok(bool(gs.call("save_game")), "автосохранение/сохранение")
	var lvl := int(rpg.get("level"))
	rpg.set("level", 1)
	ok(bool(gs.call("load_game")) and int(rpg.get("level")) == lvl, "загрузка восстанавливает уровень")
	ok(bool(gs.call("save_game", "manual")), "ручное сохранение")
	# врата подземелья: уровень
	rpg.set("level", 3)
	await tp(40, -380)
	await secs(0.6)
	var d := pl().global_position.distance_to(Vector3(40, pl().global_position.y, -400.4))
	ok(d > 9.0, "низкий уровень не пускает в Подземелье нежити")
	rpg.set("level", lvl)
	rpg.call("apply_to_player")


func _islands() -> void:
	gs.call("reset_progress")
	rpg.call("new_game", "swordsman")
	gs.set("hero", "kai")
	gs.set("menu_done", true)
	rpg.set("level", 12)
	# Подземелье нежити → Магмовый Голем
	await goto("res://game/SkeletonKingDungeon.scn", "FromIsland")
	var b := get_tree().get_first_node_in_group("bosses")
	ok(b != null and String(b.get("boss_id")) == "magma_golem", "в Подземелье нежити — Магмовый Голем")
	ok(hud() != null, "HUD в подземелье")
	if b != null:
		b.call("activate")
		await secs(2.6)
		ok(String(b.get("state")) == "fight", "босс вступает в бой")
		b.call("take_damage", float(b.get("max_hp")) * 0.6, pl(), false)
		ok(int(b.get("phase")) >= 1, "смена фазы босса")
		await secs(2.5)
		b.call("take_damage", 999999.0, pl(), false)
		await secs(1.5)
		ok(bool(gs.call("boss_defeated", "magma_golem")), "Магмовый Голем повержен")
		var drop := get_tree().current_scene.find_child("Drop", true, false)
		var art: Node = null
		for n in get_tree().current_scene.find_children("*", "Node3D", true, false):
			if n.get_script() != null and (n.get_script() as Script).resource_path.ends_with("artifact_pickup.gd"):
				art = n
		ok(art != null or drop != null, "выпал артефакт Сердце Углей")
		if art != null:
			art.call("take")
		await frames(5)
		ok(bool(gs.call("has_artifact", "core_magma_tyrant")), "Сердце Углей собрано")
		ok(int(gs.call("get_flag", "medallion_stage", 0)) >= 1, "медальон: видение (этап 1)")
	# огненный остров
	await goto("res://game/Infernal_World.tscn", "@portal")
	ok(get_tree().get_nodes_in_group("npcs").size() >= 5, "NPC огненного острова (%d)" % get_tree().get_nodes_in_group("npcs").size())
	ok((w.get("_spawners") as Array).size() >= 4, "зоны прокачки огненного острова (%d)" % (w.get("_spawners") as Array).size())
	var lord := get_tree().get_first_node_in_group("bosses")
	ok(lord != null and String(lord.get("boss_id")) == "magma_lord", "в Святилище — Магма-Лорд")
	# зимний остров
	await goto("res://game/Frostfall_World.tscn", "@portal")
	ok(get_tree().get_nodes_in_group("npcs").size() >= 6, "NPC зимнего острова (%d)" % get_tree().get_nodes_in_group("npcs").size())
	ok((w.get("_spawners") as Array).size() >= 3, "зоны прокачки зимнего острова (%d)" % (w.get("_spawners") as Array).size())
	var titan := get_tree().get_first_node_in_group("bosses")
	ok(titan != null and String(titan.get("boss_id")) == "frost_titan", "Ледяной Титан на месте")
	var y: float = w.call("_ground", -230.0, 354.0)
	ok(y > -9000.0, "у зимнего острова есть коллизия земли (y=%.1f)" % y)
	# финал
	await goto("res://game/FinalChamber.scn", "FromGate")
	var az := get_tree().get_first_node_in_group("bosses")
	ok(az != null and String(az.get("boss_id")) == "azrak", "в Зале Вечности — Азрак")
	if az != null:
		az.call("activate")
		await secs(1.0)
		az.set("_t", 5.0)
		await secs(0.5)
		az.call("take_damage", 999999.0, pl(), false)
		await secs(6.5)
		ok(bool(gs.call("get_flag", "final_boss_defeated", false)), "Азрак повержен")
		ok(w.get("_ending") != null, "финальный экран «Легенда восстановлена»")



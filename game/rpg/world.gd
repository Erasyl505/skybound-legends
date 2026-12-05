extends Node
## Режиссёр мира SKYBOUND LEGENDS (автозагрузка World).
## Узнаёт текущую сцену (Изумрудная Гавань, Пепельное Владычество, Королевство Вечного Льда, подземелья, Зал Вечности)
## и наполняет её: HUD, зоны прокачки с мобами, NPC с диалогами, места для заданий, порталы между островами,
## уровни доступа в подземелья, боссы (Магмовый Голем, Магма-Лорд, Ледяной Титан, Азрак), сюжетные события
## медальона AURELION, пробуждение героя, щенок и питомец, навыки (3–5), музыка по зонам, финал.

const DB := preload("res://game/rpg/rpg_db.gd")
const FX := preload("res://game/rpg/fx.gd")
const Spawner := preload("res://game/rpg/spawner.gd")
const NPC := preload("res://game/rpg/npc.gd")
const Mob := preload("res://game/rpg/mob.gd")
const Pickup := preload("res://game/rpg/pickup.gd")
const Projectile := preload("res://game/rpg/projectile.gd")
const Boss := preload("res://game/rpg/boss.gd")
const Pet := preload("res://game/rpg/pet.gd")
const NatureCollision := preload("res://game/rpg/nature_collision.gd")
const HUD := preload("res://game/rpg/hud.gd")
const HeroData := preload("res://Characters/Heroes/scripts/hero_data.gd")
const NPC_DIR := "res://Characters/NPC/scenes/"

## Дополнительные действия ввода (переназначаются в настройках).
const ACTIONS := {"ui_inventory": KEY_I, "ui_stats": KEY_U, "ui_skills": KEY_K, "ui_quests": KEY_J, "ui_map": KEY_M,
	"potion_hp": KEY_1, "potion_sp": KEY_2, "skill_1": KEY_3, "skill_2": KEY_4, "skill_3": KEY_5, "pet_cmd": KEY_Y}

## Места для заданий: id -> [x, z, радиус, остров].
const PLACES := {
	"forest_edge": [-185.0, 150.0, 18.0, "emerald"], "standing_stones": [-300.0, 380.0, 14.0, "emerald"],
	"pup_tracks": [-165.0, 178.0, 10.0, "emerald"], "undead_gate": [40.0, -385.0, 22.0, "emerald"],
	"final_gate": [925.0, 440.0, 40.0, "emerald"], "frost_archive": [-60.0, -140.0, 12.0, "frostfall"],
}
const PORTAL_POS := {"emerald": Vector3(-30, 24, 200), "infernal": Vector3(0, 32.7, 0), "frostfall": Vector3(-212, 30, 372)}
const PUP_TRAIL := [Vector2(-178, 196), Vector2(-196, 222), Vector2(-212, 250), Vector2(-228, 278), Vector2(-240, 304), Vector2(-250, 326)]
const SCENE_KIND := {"First_Island_World": "emerald", "Infernal_World": "infernal", "Frostfall_World": "frostfall",
	"SkeletonKingDungeon": "undead", "FinalChamber": "final", "Intro": "intro"}

var scene: Node
var kind := ""
var hud: CanvasLayer
var player: CharacterBody3D
var _pending := false
var _tick := 0.0
var _gate_msg_t := 0.0
var _lowhp_t := 0.0
var _music_zone := ""
var _boss_music := false
var _spawners: Array = []
var _gates: Array = []   # [node, level, pos, radius]
var _portal: Node3D
var _portal_t := 0.0
var _medallion: Node3D
var _stones: Node3D
var _trail_marks: Array = []
var _puppy: CharacterBody3D
var _record: Node3D
var _archive: Node3D
var _cut := false
var _e_prev := false
var _e_edge := false
var _ending: CanvasLayer
var _female := false
var _rpg: Node
var _gs: Node
var _au: Node


func _ready() -> void:
	_rpg = get_node("/root/RPG")
	_gs = get_node("/root/GameState")
	_au = get_node_or_null("/root/Audio")
	for a: String in ACTIONS:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
			var k := InputEventKey.new()
			k.physical_keycode = ACTIONS[a]
			InputMap.action_add_event(a, k)
	_gs.call("apply_keybinds")
	get_tree().node_added.connect(_on_node_added)
	_rpg.connect("changed", func() -> void: _apply_stats.call_deferred())
	if OS.get_cmdline_user_args().has("autotest"):
		var t := Node.new()
		t.set_script(load("res://game/tools/autotest.gd"))
		get_tree().root.add_child.call_deferred(t)


func _apply_stats() -> void:
	if player != null and is_instance_valid(player):
		_rpg.call("apply_to_player", player)


# ---------------------------------------------------------------- подмена боссов и врагов подземелий при загрузке

func _owner_path(n: Node) -> String:
	var o := n.owner
	while o != null:
		if o.scene_file_path != "":
			return o.scene_file_path
		o = o.owner
	return ""


func _on_node_added(n: Node) -> void:
	var s: Script = n.get_script()
	if s == null:
		return
	var sp := s.resource_path.get_file()
	if sp == "dungeon_enemy.gd":
		var path := _owner_path(n)
		var lvl := 8
		if path.contains("FireIsland"):
			lvl = 15
		elif path.contains("FinalChamber"):
			lvl = 27
		elif path.contains("First_Island"):
			lvl = 12
		if String(n.get("kind")) == "boss":
			var id := ""
			if path.contains("SkeletonKingDungeon"):
				id = "magma_golem"
			elif path.contains("FireIsland"):
				id = "magma_lord"
			elif path.contains("FinalChamber"):
				id = "azrak"
			elif path.contains("First_Island"):
				id = "stone_colossus"  # Каменный Голем Колизея — необязательное испытание 12 уровня
			if id != "":
				n.set_script(Boss)
				n.call("setup", id)
				return
		else:
			n.set("max_hp", DB.mob_hp(lvl, 1.15))
			n.set("damage", DB.mob_dmg(lvl, 1.0))
		n.set_meta("rpg_level", lvl)
		n.connect("died", _on_dungeon_kill)
	elif sp == "dungeon_arena.gd":
		var path := _owner_path(n)
		var bid := "magma_golem" if path.contains("SkeletonKingDungeon") else ("magma_lord" if path.contains("FireIsland") else ("azrak" if path.contains("FinalChamber") else ("stone_colossus" if path.contains("First_Island") else "")))
		if bid != "":
			var t := String(DB.BOSSES[bid]["name"])
			n.set("boss_title", t)
			n.set("intro_text", {"magma_golem": "Жар поднимается из трещин… В глубине что-то шевелится.", "magma_lord": "Лава вскипает. Святилище закрылось за спиной.", "azrak": "Врата Вечности сомкнулись. Тьма смотрит на тебя.",
				"stone_colossus": "Решётки колизея с грохотом опустились! Руны на камне вспыхивают."}[bid])
			n.set("win_text", "%s повержен!" % t)
	elif sp == "dungeon_door.gd" and String(n.name).begins_with("Gate") and n.get_parent() != null and String(n.get_parent().name) == "ColosseumArena":
		# решётка должна перекрывать проход поперёк (раньше стояла вдоль прохода и делила его пополам)
		var g := n as Node3D
		var d := Vector3(g.position.x, 0, g.position.z).normalized()
		g.rotation.y = atan2(d.x, d.z)
	elif sp == "boss_reward.gd":
		var path := _owner_path(n)
		if path.contains("SkeletonKingDungeon"):
			n.set("boss_id", "magma_golem")
			n.set("artifact_id", "core_magma_tyrant")
			n.set("drop_scene", load("res://game/artifacts/Pickup_core_magma_tyrant.tscn"))
		elif path.contains("FinalChamber"):
			n.set("boss_id", "azrak")
		elif String(n.get("boss_id")) == "stone_colossus":
			n.set("artifact_id", "")
			n.set("flag", "colosseum_trial")


func _on_dungeon_kill(e: Node) -> void:
	var lvl := int(e.get_meta("rpg_level", 8))
	var boss := String(e.get("kind")) == "boss"
	var x := DB.mob_xp(lvl, 6.0 if boss else 1.3)
	_rpg.call("add_xp", x)
	_rpg.call("add_gold", DB.mob_gold(lvl, 8.0 if boss else 1.2), false)
	if (_rpg.get("pet") as Dictionary)["owned"]:
		_rpg.call("pet_xp", int(x * 0.35))
	if randf() < (1.0 if boss else 0.3):
		var pool := ["m_bone", "m_ore", "p_hp_s"] if lvl < 12 else (["m_ember", "m_scale", "p_hp_m"] if lvl < 20 else ["m_crystal", "m_frost", "p_hp_l"])
		Pickup.drop(e, (e as Node3D).global_position + Vector3(0, 1, 0), String(pool[randi() % pool.size()]), 1, 0)


# ---------------------------------------------------------------- сцена

func _kind_of(sc: Node) -> String:
	if sc == null:
		return ""
	var f := sc.scene_file_path.get_file().get_basename()
	return String(SCENE_KIND.get(f, ""))


func _process(dt: float) -> void:
	var cs := get_tree().current_scene
	if cs != scene:
		scene = cs
		kind = _kind_of(cs)
		_pending = kind != "" and kind != "intro"
		_reset_scene_state()
	if scene == null or kind == "" or kind == "intro":
		return
	var p := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if p != player and p != null and p.is_node_ready():
		player = p
		_on_player(p)
	if _pending and player != null:
		_pending = false
		_setup()
	if player == null or not is_instance_valid(player):
		return
	_hide_old_hud()
	var e_now := Input.is_action_pressed("interact") or Input.is_physical_key_pressed(KEY_E)
	_e_edge = e_now and not _e_prev and not bool(player.get("frozen"))
	_e_prev = e_now
	var menu := scene.get_node_or_null("MainMenu")
	if menu == null and not _cut:
		if kind == "emerald":
			_check_medallion()
			_check_puppy_pick()
		_check_ruins()
	if hud != null:
		hud.visible = menu == null and not _cut and _ending == null
	_tick -= dt
	_gate_msg_t -= dt
	_lowhp_t -= dt
	_portal_t -= dt
	if _tick <= 0.0 and menu == null:
		_tick = 0.25
		_check_places()
		_check_gates()
		_check_music()
		_check_pet()
		_check_story()
		if float(player.get("hp")) < float(player.get("max_hp")) * 0.25 and float(player.get("hp")) > 0.0 and _lowhp_t <= 0.0:
			_lowhp_t = 40.0
			hero_voice("lowhp")


func _reset_scene_state() -> void:
	hud = null
	player = null
	_spawners.clear()
	_gates.clear()
	_portal = null
	_medallion = null
	_stones = null
	_trail_marks.clear()
	_puppy = null
	_record = null
	_archive = null
	_cut = false
	_music_zone = ""
	_boss_music = false


func _on_player(p: CharacterBody3D) -> void:
	var id := String(_gs.get("hero"))
	_female = HeroData.HEROES.has(id) and bool(HeroData.HEROES[id]["female"])
	_rpg.call("apply_to_player", p)
	p.set("hp", float(p.get("max_hp")))
	p.set("stamina", float(p.get("max_stamina")))
	if hud != null:
		hud.call("set_player", p)


func _hide_old_hud() -> void:
	var old := player.get_node_or_null("HUD")
	if old == null or old.has_meta("rpg_trim"):
		return
	old.set_meta("rpg_trim", true)
	for c in old.get_children():
		if c is VBoxContainer:
			for l in c.get_children():
				if l is ProgressBar or (l is Label and l.get_index() <= 2):
					(l as Control).visible = false
			(c as Control).position = Vector2(24, 170)


func _setup() -> void:
	if hud == null or not is_instance_valid(hud):
		hud = HUD.new()
		hud.name = "RPGHud"
		scene.add_child(hud)
		hud.call("set_player", player)
	_rpg.call("apply_to_player", player)
	var sp := String(_gs.get("spawn_point"))
	match kind:
		"emerald":
			_setup_emerald()
		"infernal":
			_setup_infernal()
		"frostfall":
			_setup_frostfall()
		"undead":
			_music("dungeon")
		"final":
			_music("final")
	if kind in ["emerald", "infernal", "frostfall"]:
		# коллизии стволов, камней и гладкий настил мостов (вокруг героя)
		var nc := NatureCollision.new()
		scene.add_child(nc)
		nc.build(scene)
		nc.update_around(player.global_position)
		var isl: Dictionary = DB.ISLANDS[kind]
		hud.call("zone_banner", String(isl["name"]), "%s · уровни %d–%d" % [isl["en"], int(isl["level"][0]), int(isl["level"][1])])
		_rpg.call("quest_event", "reach", "isl_" + kind)
	elif kind == "undead":
		hud.call("zone_banner", "Подземелье нежити", "Рекомендуемый уровень: 6+")
	elif kind == "final":
		hud.call("zone_banner", "Зал Вечности", "Здесь заточён Азрак")
	# точка появления
	if sp == "@pos":
		var lp: Variant = (_gs.get("flags") as Dictionary).get("last_pos")
		if lp is Array and (lp as Array).size() == 3:
			player.call("place", Vector3(float(lp[0]), float(lp[1]) + 0.3, float(lp[2])), float(player.get("_yaw")))
	elif sp == "@portal" and PORTAL_POS.has(kind):
		var pp: Vector3 = PORTAL_POS[kind]
		var at := pp + Vector3(0, 0, 9)
		at.y = _ground(at.x, at.z, pp.y + 20.0)
		player.call("place", at + Vector3(0, 0.3, 0), 0.0)
		FX.burst(scene, at + Vector3(0, 1, 0), Color(0.6, 0.85, 1.0), 40, 6.0)
		_sfx("portal")
	_gs.set("spawn_point", "")
	if sp == "@wake" or (kind == "emerald" and bool(_gs.call("get_flag", "intro_seen", false)) and not bool(_gs.call("get_flag", "woke", false))):
		_wake_sequence.call_deferred()
	if String(_rpg.get("cls")) != "" and _rpg.call("active_quests").is_empty() and not bool(_gs.call("get_flag", "final_boss_defeated", false)):
		if String(_rpg.call("quest_state", "c0_home")) == "" and String(_rpg.call("quest_state", "c1_guild")) == "":
			_rpg.call("start_quest", "c0_home", true)


func _ground(x: float, z: float, from_y: float = 600.0) -> float:
	var sp := (scene as Node).get_viewport().world_3d.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from_y, z), Vector3(x, from_y - 900.0, z))
	q.collision_mask = 1
	if player != null:
		q.exclude = [player.get_rid()]
	var r := sp.intersect_ray(q)
	return float(r["position"].y) if not r.is_empty() else -9999.0


func _gpos(x: float, z: float, from_y: float = 600.0) -> Vector3:
	return Vector3(x, _ground(x, z, from_y), z)


func _zone(id: String, title: String, mobs: Array, at: Vector3, radius: float, count: int, points: Array = []) -> void:
	if at.y < -9000.0:
		return
	var s := Node3D.new()
	s.set_script(Spawner)
	s.name = "Zone_" + id
	s.set("mobs", mobs)
	s.set("zone_name", title)
	s.set("radius", radius)
	s.set("count", count)
	s.set("points", points)
	s.position = at
	scene.add_child(s)
	_spawners.append(s)


func _npc(file: String, id: String, x: float, z: float, face: Vector3, from_y: float = 600.0) -> CharacterBody3D:
	var y := _ground(x, z, from_y)
	if y < -9000.0:
		return null
	var n := NPC.create(NPC_DIR + file + ".tscn", id, Vector3(x, y + 0.05, z), atan2(face.x, face.z) + PI)
	scene.add_child(n)
	return n


func _poi(label: String, pos: Vector3, c: Color) -> Node3D:
	var m := Node3D.new()
	m.add_to_group("map_poi")
	m.set_meta("label", label)
	m.set_meta("color", c)
	m.position = pos
	scene.add_child(m)
	return m


func _sign(text: String, pos: Vector3, size: int = 64, c: Color = Color(1, 0.86, 0.5)) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 14
	l.pixel_size = 0.008
	l.modulate = c
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.position = pos
	scene.add_child(l)
	return l


# ---------------------------------------------------------------- Изумрудная Гавань

const VILLAGER_IDS := {"Староста Ведомир": "elder", "Кузнец Борислав": "smith", "Торговец Радим": "merchant",
	"Травница Зоряна": "healer", "Стражник Ярополк": "guard_n", "Малуша": "pup_girl"}
const VILLAGE_LINES := [
	"Говорят, над Пепельным Владычеством снова видели зарево.",
	"Гильдия авантюристов набирает новичков — может, и тебе пора?",
	"Бабушка рассказывала про Хранителей неба… Сказки, наверное.",
	"Ночью земля опять дрожала. Что-то просыпается в горах.",
	"Береги себя за воротами — волки нынче злые.",
	"Торговец Радим опять поднял цены на зелья!",
]


func _setup_emerald() -> void:
	_music("village")
	# жители деревни — подключаем к новой системе диалогов, старые реплики о Короле-Скелете заменяем
	var i := 0
	for v in get_tree().get_nodes_in_group("villagers"):
		var dn := String(v.get("display_name"))
		if VILLAGER_IDS.has(dn):
			v.set_meta("npc_id", VILLAGER_IDS[dn])
		v.set("lines", PackedStringArray([VILLAGE_LINES[i % VILLAGE_LINES.size()], VILLAGE_LINES[(i + 2) % VILLAGE_LINES.size()]]))
		i += 1
	# прежний аукционист-заглушка заменяется аукционистом Гримбальдом
	var old := scene.find_child("NPC_Auctioneer", true, false) as Node3D
	if old != null:
		old.visible = false
		old.process_mode = Node.PROCESS_MODE_DISABLED
		for c in old.find_children("*", "CollisionShape3D", true, false):
			(c as CollisionShape3D).disabled = true
	_npc("W_NPC_Townswoman", "registrar", -3.2, 87.7, Vector3(1, 0, 0))
	_npc("N_QG_Brann", "hunter", -124.0, 146.0, Vector3(1, 0, 0))
	_npc("N_QG_Mirna", "explorer", 12.0, 138.0, Vector3(-1, 0, 0.3))
	_npc("N_NPC_HerbMerchant", "herbs", 17.8, 167.5, Vector3(-1, 0, 0))
	_npc("N_NPC_Woodcutter", "auction", -27.0, 124.5, Vector3(0, 0, 1))
	_npc("N_NPC_RangerGuard", "ranger", -134.0, 160.0, Vector3(1, 0, 0))
	_npc("N_NPC_Farmer", "farmer", -60.0, 230.0, Vector3(0, 0, -1))
	_sign("ГИЛЬДИЯ АВАНТЮРИСТОВ", Vector3(-4.5, 30.5, 87.7), 72)
	_poi("Гильдия", Vector3(-5.7, 24, 87.7), Color(1, 0.85, 0.3))
	_poi("Аукцион", Vector3(-27, 24, 122), Color(0.9, 0.7, 1.0))
	_poi("Кузница", Vector3(-21, 24, 165), Color(1, 0.6, 0.3))
	_poi("Подземелье нежити (ур. 6)", Vector3(40, 77, -400), Color(0.85, 0.3, 0.3))
	_poi("Колизей (испытание, ур. 12)", Vector3(-620, 50, -280), Color(0.85, 0.5, 0.3))
	_poi("Врата Вечности", Vector3(925, 23, 440), Color(0.75, 0.5, 1.0))
	# зоны прокачки
	var wolves: Array = []
	var gob: Array = []
	var ogres: Array = []
	var slimes: Array = []
	for m in scene.find_children("Spawn_*_0*", "Node3D", true, false):
		var n := String(m.name)
		var gp := (m as Node3D).global_position
		if n.begins_with("Spawn_Wolves"):
			wolves.append(gp)
		elif n.begins_with("Spawn_Goblins"):
			gob.append(gp)
		elif n.begins_with("Spawn_Ogres"):
			ogres.append(gp)
		elif n.begins_with("Spawn_Slimes"):
			slimes.append(gp)
	_zone("edge", "Опушка Западного леса", [["slime", 3], ["wolf", 1]], _gpos(-232, 172), 30.0, 7)
	_zone("wolves", "Волчьи холмы", [["wolf", 3], ["boar", 1]], _gpos(-480, 170), 95.0, 10, wolves)
	_zone("goblins", "Гоблинские руины", [["goblin", 1]], _gpos(470, -235), 30.0, 7, gob)
	_zone("orcs", "Котловина орков", [["orc", 1]], _gpos(-300, -555), 30.0, 5, ogres)
	_zone("meadow", "Слизневые луга", [["slime", 2], ["boar", 1]], _gpos(610, 560), 70.0, 8, slimes)
	_zone("thicket", "Паучья чаща", [["spider", 2], ["boar", 1]], _gpos(150, 450), 35.0, 7)
	_zone("graves", "Старое кладбище", [["skel_warrior", 2], ["skel_archer", 1]], _gpos(-250, -50), 30.0, 6)
	# портал на другие острова
	_make_portal(PORTAL_POS["emerald"] + Vector3(0, _ground(PORTAL_POS["emerald"].x, PORTAL_POS["emerald"].z) - 24.0, 0))
	# врата подземелий: уровни доступа
	var gate := scene.find_child("SkeletonKingGate", true, false) as Node3D
	if gate != null:
		var portal := gate.get_node_or_null("Portal")
		_gates.append([portal, DB.DUNGEON_LEVEL["undead"], gate.global_position, 9.0, "Подземелье нежити"])
	var fg := scene.find_child("HiddenFinalGate", true, false) as Node3D
	if fg != null:
		_gates.append([fg.get_node_or_null("Portal"), DB.DUNGEON_LEVEL["final"], fg.global_position, 10.0, "Врата Вечности"])
	_setup_stones()
	_setup_puppy()


func _setup_stones() -> void:
	var c := _gpos(-300, 380)
	if c.y < -9000.0:
		return
	_stones = Node3D.new()
	_stones.name = "StandingStones"
	_stones.position = c
	scene.add_child(_stones)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.48, 0.5, 0.46)
	mat.roughness = 0.95
	var rune := FX.mat(Color(0.4, 1.0, 0.6))
	for i in 7:
		var a := TAU * i / 7.0
		var body := StaticBody3D.new()
		var p := Vector3(cos(a) * 8.0, 0, sin(a) * 8.0)
		p.y = _ground(c.x + p.x, c.z + p.z, c.y + 30.0) - c.y
		body.position = p
		body.rotation = Vector3(randf_range(-0.08, 0.08), a, randf_range(-0.08, 0.08))
		_stones.add_child(body)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.3, 4.2 + (i % 3) * 0.7, 0.8)
		mi.mesh = bm
		mi.material_override = mat
		mi.position.y = bm.size.y * 0.5 - 0.3
		body.add_child(mi)
		var r := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.5, 0.5, 0.05)
		r.mesh = rm
		r.material_override = rune
		r.position = Vector3(0, bm.size.y * 0.6, 0.43)
		body.add_child(r)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = bm.size
		cs.shape = sh
		cs.position.y = bm.size.y * 0.5 - 0.3
		body.add_child(cs)
	var altar := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.2
	cm.bottom_radius = 1.5
	cm.height = 0.8
	altar.mesh = cm
	altar.material_override = mat
	altar.position.y = 0.3
	_stones.add_child(altar)
	_poi("Круг камней", c, Color(0.5, 1.0, 0.6))


func _setup_puppy() -> void:
	var st := String(_rpg.call("quest_state", "c1_puppy"))
	if st != "active":
		return
	if bool(_gs.call("get_flag", "pup_found", false)):
		_spawn_puppy(player.global_position + Vector3(1.5, 0.3, 1.5), true)
	elif bool(_gs.call("get_flag", "pup_trail", false)):
		var e: Vector2 = PUP_TRAIL[PUP_TRAIL.size() - 1]
		_spawn_puppy(_gpos(e.x, e.y) + Vector3(0, 0.3, 0), false)


func _spawn_puppy(at: Vector3, following: bool) -> void:
	if _puppy != null and is_instance_valid(_puppy):
		return
	_puppy = CharacterBody3D.new()
	_puppy.set_script(Pet)
	_puppy.set("puppy_mode", true)
	_puppy.position = at
	scene.add_child(_puppy)
	_puppy.remove_from_group("pet")
	_puppy.add_to_group("puppy")
	_puppy.set("mode", "follow" if following else "stay")
	_puppy.set("_stay_at", at)


func _trail_step() -> void:
	# метки следов щенка: подсвечиваем следующую, герой идёт по ним
	if String(_rpg.call("quest_state", "c1_puppy")) != "active" or bool(_gs.call("get_flag", "pup_trail", false)):
		for m in _trail_marks:
			if is_instance_valid(m):
				(m as Node).queue_free()
		_trail_marks.clear()
		return
	if int(_rpg.call("current_obj", "c1_puppy")) != 1:
		return
	var idx := int(_gs.call("get_flag", "pup_step", 0))
	if _trail_marks.is_empty():
		for i in PUP_TRAIL.size():
			var v: Vector2 = PUP_TRAIL[i]
			var m := Node3D.new()
			m.position = _gpos(v.x, v.y) + Vector3(0, 0.08, 0)
			scene.add_child(m)
			for k in 3:
				var paw := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.16
				cm.bottom_radius = 0.16
				cm.height = 0.02
				paw.mesh = cm
				paw.material_override = FX.mat(Color(1.0, 0.85, 0.35), true, 0.85)
				paw.position = Vector3(k * 0.35 - 0.35, 0, (k % 2) * 0.4)
				m.add_child(paw)
			var l := Label3D.new()
			l.text = "🐾"
			l.font_size = 64
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.position.y = 1.2
			l.modulate = Color(1, 0.9, 0.5)
			m.add_child(l)
			_trail_marks.append(m)
	for i in _trail_marks.size():
		(_trail_marks[i] as Node3D).visible = i == idx or i == idx + 1
	if idx < _trail_marks.size() and player.global_position.distance_to((_trail_marks[idx] as Node3D).global_position) < 4.0:
		idx += 1
		_gs.call("set_flag", "pup_step", idx)
		_sfx("whine")
		if idx >= PUP_TRAIL.size():
			_gs.call("set_flag", "pup_trail", true)
			var e: Vector2 = PUP_TRAIL[PUP_TRAIL.size() - 1]
			var at := _gpos(e.x, e.y) + Vector3(0, 0.3, 0)
			_spawn_puppy(at, false)
			for k in 2:
				var w := CharacterBody3D.new()
				w.set_script(Mob)
				w.call("setup", "wolf", 2, at + Vector3(6 - k * 12, 0.5, 5))
				w.set("aggro", 30.0)
				scene.add_child(w)
			hud.call("toast", "Щенок прижался к камню — вокруг рыщут волки! Отгони их и подойди к малышу (E).", Color(1, 0.9, 0.6))
			_rpg.call("check_quests")
		else:
			hud.call("toast", "Следы ведут дальше… (%d/%d)" % [idx, PUP_TRAIL.size()], Color(1, 0.9, 0.6))


func puppy_reunion() -> void:
	var p := _puppy
	if p != null and is_instance_valid(p):
		p.queue_free()
	_puppy = null
	(_rpg.get("pet") as Dictionary)["owned"] = true
	hud.call("banner", "Новый друг!", "Лучик теперь ваш питомец. Он растёт вместе с вами (Y — команда).")
	_sfx("bark")
	_check_pet()


# ---------------------------------------------------------------- Пепельное Владычество

func _setup_infernal() -> void:
	_music("fire")
	var spawn := scene.find_child("PlayerSpawn", true, false) as Node3D
	var o := spawn.global_position if spawn != null else Vector3(0, 24, 20)
	_npc("F_QG_Kael", "kael", o.x + 7, o.z + 6, Vector3(-1, 0, 0))
	_npc("F_QG_Irsa", "irsa", o.x - 7, o.z + 8, Vector3(1, 0, 0))
	_npc("N_NPC_HerbMerchant", "sage", o.x - 12, o.z - 2, Vector3(1, 0, 0))
	_npc("F_NPC_EmberMerchant", "ember_merchant", o.x + 13, o.z - 4, Vector3(-1, 0, 0))
	_npc("F_NPC_Forgeworker", "forge", o.x + 14, o.z + 14, Vector3(-1, 0, -1))
	_npc("F_NPC_Miner", "miner", o.x - 14, o.z + 16, Vector3(1, 0, -1))
	var de := scene.find_child("DungeonEntrance", true, false) as Node3D
	if de != null:
		_npc("F_NPC_Guard", "fire_guard", de.global_position.x + 6, de.global_position.z + 14, Vector3(-1, 0, -1), de.global_position.y + 30.0)
		_gates.append([de, DB.DUNGEON_LEVEL["volcano"], de.global_position, 10.0, "Древнее Святилище"])
		_poi("Святилище (ур. 13)", de.global_position, Color(0.95, 0.35, 0.2))
	var zones := {"BurningForest": ["Пылающий лес", [["fire_imp", 2], ["fire_wolf", 2]]],
		"GriffinHighlands": ["Нагорье грифонов", [["griffin", 1]]],
		"FireLizardTerritory": ["Земли огненных ящериц", [["fire_lizard", 1]]],
		"MagmaBeastFields": ["Магмовые поля", [["magma_slime", 2], ["fire_golem", 1]]],
		"AshenWasteland": ["Пепельная пустошь", [["fire_wolf", 1], ["fire_golem", 1]]],
		"FlameCaves": ["Огненные пещеры", [["fire_imp", 1], ["magma_slime", 1]]]}
	var root := scene.find_child("SpawnZones", true, false)
	if root != null:
		for z in root.get_children():
			if not zones.has(String(z.name)):
				continue
			var pts: Array = []
			var c := Vector3.ZERO
			for m in z.get_children():
				if m is Node3D:
					pts.append((m as Node3D).global_position)
					c += (m as Node3D).global_position
			if pts.is_empty():
				continue
			c /= pts.size()
			var rad := 10.0
			for p: Vector3 in pts:
				rad = maxf(rad, Vector2(p.x - c.x, p.z - c.z).length())
			var e: Array = zones[String(z.name)]
			_zone(String(z.name), String(e[0]), e[1], c, rad, mini(pts.size(), 8), pts)
	# руины с Летописью пепла — у дороги к вулкану
	var rp := _gpos(-18, -150, 200.0)
	if rp.y > -9000.0:
		_record = _ruin(rp, "q_record", Color(1.0, 0.55, 0.2))
		_poi("Руины летописи", rp, Color(1.0, 0.6, 0.3))
	var pt := scene.find_child("PortalTrigger", true, false) as Area3D
	if pt != null:
		pt.body_entered.connect(func(b: Node3D) -> void:
			if b == player:
				portal_menu())
		_poi("Портал", pt.global_position, Color(0.6, 0.85, 1.0))


## Руины с сюжетной находкой: колонны, обломки, светящийся предмет (берётся клавишей E).
func _ruin(at: Vector3, item: String, glow: Color) -> Node3D:
	var r := Node3D.new()
	r.name = "Ruin_" + item
	r.position = at
	scene.add_child(r)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.36, 0.32, 0.3) if item == "q_record" else Color(0.75, 0.82, 0.9)
	mat.roughness = 0.9
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		var b := StaticBody3D.new()
		b.position = Vector3(cos(a) * 5.0, 0, sin(a) * 5.0)
		r.add_child(b)
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.45
		cm.bottom_radius = 0.55
		cm.height = (2.0 + i * 0.6) if i % 2 == 0 else 1.2
		mi.mesh = cm
		mi.material_override = mat
		mi.position.y = cm.height * 0.5 - 0.2
		b.add_child(mi)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.55
		sh.height = cm.height
		cs.shape = sh
		cs.position.y = cm.height * 0.5
		b.add_child(cs)
	var ped := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.4, 1.0, 1.0)
	ped.mesh = bm
	ped.material_override = mat
	ped.position.y = 0.4
	r.add_child(ped)
	var book := MeshInstance3D.new()
	var bk := BoxMesh.new()
	bk.size = Vector3(0.6, 0.12, 0.45)
	book.mesh = bk
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = glow.darkened(0.3)
	bmat.emission_enabled = true
	bmat.emission = glow
	bmat.emission_energy_multiplier = 1.5
	book.material_override = bmat
	book.position.y = 1.0
	book.name = "Item"
	r.add_child(book)
	var l := OmniLight3D.new()
	l.light_color = glow
	l.light_energy = 2.0
	l.omni_range = 6.0
	l.position.y = 1.6
	r.add_child(l)
	r.set_meta("item", item)
	return r


# ---------------------------------------------------------------- Королевство Вечного Льда

func _setup_frostfall() -> void:
	_music("winter")
	_npc("W_NPC_Innkeeper", "innkeeper", -206.2, 222.5, Vector3(0, 0, 1))
	_npc("W_NPC_Alchemist", "frost_alch", -256.0, 227.8, Vector3(0, 0, 1))
	_npc("W_NPC_Provisioner", "provisioner", -208.0, 274.0, Vector3(0, 0, -1))
	_npc("W_NPC_Blacksmith", "frost_smith", -252.4, 271.6, Vector3(0, 0, -1))
	_npc("W_QG_Hjalmar", "hjalmar", -222.0, 342.0, Vector3(0, 0, 1))
	_npc("W_QG_Sigrid", "sigrid", -240.0, 338.0, Vector3(0.5, 0, 1))
	_npc("W_NPC_Townswoman", "keeper", -232.0, 300.0, Vector3(0, 0, 1))
	_npc("W_NPC_Guard", "frost_guard", 46.0, -340.0, Vector3(-0.3, 0, 1), 200.0)
	_make_portal(_gpos(PORTAL_POS["frostfall"].x, PORTAL_POS["frostfall"].z, 200.0))
	_zone("wolves", "Волчьи снега", [["ice_wolf", 3], ["ice_spider", 1]], _gpos(-120, 260, 250.0), 45.0, 8)
	_zone("spiders", "Ледяные гроты", [["ice_spider", 2], ["ice_wolf", 1]], _gpos(-40, 120, 250.0), 35.0, 7)
	_zone("golems", "Склоны снежных великанов", [["snow_golem", 2], ["snow_troll", 1]], _gpos(60, -60, 250.0), 40.0, 6)
	_zone("spirits", "Долина метелей", [["frost_spirit", 2], ["ice_skeleton", 1]], _gpos(-150, -40, 250.0), 40.0, 6)
	# ледяное Святилище (подземелье) — враги по меткам, Ледяной Титан в глубине
	var pts: Array = []
	for m in scene.find_children("WinterDungeon_EnemySpawn_*", "Node3D", true, false):
		pts.append((m as Node3D).global_position)
	if not pts.is_empty():
		_zone("sanctum", "Ледяное Святилище", [["ice_skeleton", 2], ["frost_spirit", 1], ["snow_golem", 1]], pts[3] as Vector3, 80.0, 8, pts)
		(_spawners[_spawners.size() - 1] as Node).set("activate_dist", 120.0)
	var link := scene.find_child("WinterDungeon_Entrance_Link", true, false) as Node3D
	if link != null:
		_gates.append([null, DB.DUNGEON_LEVEL["frost"], link.global_position, 9.0, "Ледяное Святилище"])
		_poi("Ледяное Святилище (ур. 20)", link.global_position, Color(0.55, 0.85, 1.0))
	var bs := scene.find_child("BossSpawn", true, false) as Node3D
	var bpos := bs.global_position if bs != null else Vector3(180, 87.3, -664)
	if not bool(_gs.call("boss_defeated", "frost_titan")):
		var b := CharacterBody3D.new()
		b.set_script(Boss)
		b.call("setup", "frost_titan")
		b.set("standalone", true)
		b.set("wake_range", 30.0)
		b.name = "FrostTitan"
		b.position = bpos + Vector3(0, 0.5, 0)
		scene.add_child(b)
	elif not bool(_gs.call("has_artifact", "heart_frost_yeti")):
		_drop_artifact("heart_frost_yeti", bpos)
	var ap := _gpos(PLACES["frost_archive"][0], PLACES["frost_archive"][1], 250.0)
	if ap.y > -9000.0:
		_archive = _ruin(ap, "q_archive_note", Color(0.55, 0.85, 1.0))
		_poi("Древний архив", ap, Color(0.6, 0.9, 1.0))


# ---------------------------------------------------------------- порталы

func _make_portal(at: Vector3) -> void:
	if at.y < -9000.0:
		return
	_portal = Node3D.new()
	_portal.name = "SkyPortal"
	_portal.position = at
	scene.add_child(_portal)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.6
	tm.outer_radius = 3.1
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.5, 0.45, 0.4)
	rm.metallic = 0.6
	rm.roughness = 0.4
	rm.emission_enabled = true
	rm.emission = Color(0.4, 0.7, 1.0)
	rm.emission_energy_multiplier = 0.6
	ring.material_override = rm
	ring.rotation.x = PI * 0.5
	ring.position.y = 3.2
	_portal.add_child(ring)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.6
	cm.bottom_radius = 2.6
	cm.height = 0.05
	disc.mesh = cm
	disc.material_override = FX.mat(Color(0.45, 0.75, 1.0), true, 0.55)
	disc.rotation.x = PI * 0.5
	disc.position.y = 3.2
	_portal.add_child(disc)
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 3.4
	bm.bottom_radius = 3.8
	bm.height = 0.4
	base.mesh = bm
	base.material_override = rm
	base.position.y = 0.1
	_portal.add_child(base)
	FX.aura(_portal, Color(0.5, 0.8, 1.0), 2.4, 40, 3.0, 0.08).position.y = 1.0
	var l := OmniLight3D.new()
	l.light_color = Color(0.5, 0.8, 1.0)
	l.light_energy = 2.5
	l.omni_range = 12.0
	l.position.y = 3.2
	_portal.add_child(l)
	_sign("Небесный портал", Vector3(0, 7.2, 0), 54, Color(0.7, 0.9, 1.0)).reparent(_portal, false)
	_poi("Небесный портал", at, Color(0.6, 0.85, 1.0))


func portal_menu() -> void:
	if _portal_t > 0.0 or hud == null:
		return
	_portal_t = 4.0
	var opts: Array = []
	for isl: String in ["emerald", "infernal", "frostfall"]:
		if isl == kind:
			continue
		var d: Dictionary = DB.ISLANDS[isl]
		var why := _portal_lock(isl)
		opts.append(["%s — %s (уровни %d–%d)%s" % [d["name"], d["en"], int(d["level"][0]), int(d["level"][1]), "" if why == "" else "  🔒"], "travel", isl])
	opts.append(["Остаться", "close", ""])
	hud.call("show_custom", {"name": "Небесный портал", "text": "Руны портала мерцают. Медальон отзывается теплом. Куда направиться?", "options": opts})
	_sfx("portal_hum")


func _portal_lock(isl: String) -> String:
	match isl:
		"infernal":
			if not bool(_gs.call("boss_defeated", "magma_golem")):
				return "Портал спит. Его пробудит Сердце Углей — артефакт из Подземелья нежити."
		"frostfall":
			if not bool(_gs.call("boss_defeated", "magma_lord")):
				return "Ледяные руны молчат. Сначала верни печать Природы с огненного острова (Магма-Лорд)."
	return ""


func travel_to(isl: String) -> void:
	var why := _portal_lock(isl)
	if why != "":
		hud.call("close_all")
		hud.call("toast", why, Color(1, 0.6, 0.45))
		_sfx("locked")
		return
	hud.call("close_all")
	_sfx("portal")
	FX.burst(scene, player.global_position + Vector3(0, 1, 0), Color(0.6, 0.85, 1.0), 60, 8.0)
	_cut = true
	_fade(1.0, 0.6)
	await get_tree().create_timer(0.7).timeout
	_gs.call("travel", String(DB.ISLANDS[isl]["scene"]), "@portal")


# ---------------------------------------------------------------- проверки

func _check_places() -> void:
	var pp := player.global_position
	for id: String in PLACES:
		var e: Array = PLACES[id]
		if String(e[3]) != kind:
			continue
		if Vector2(pp.x - float(e[0]), pp.z - float(e[1])).length() < float(e[2]):
			if _rpg.call("quest_event", "reach", id):
				_on_place(id)
	# портал
	if _portal != null and kind != "infernal" and pp.distance_to(_portal.global_position + Vector3(0, 1.5, 0)) < 3.2:
		portal_menu()
	if kind == "emerald":
		_trail_step()
		_check_stones()


func _on_place(id: String) -> void:
	match id:
		"standing_stones":
			if _stones != null:
				Pickup.drop(scene, _stones.global_position + Vector3(0, 1.4, 0), "q_shard", 1)
				FX.pillar(scene, _stones.global_position, Color(0.4, 1.0, 0.6), 8.0, 1.2, 1.2)
				hud.call("toast", "Камни загудели — на алтаре блеснул осколок древней печати!", Color(0.6, 1, 0.7))
		"final_gate":
			if int(_gs.call("get_flag", "medallion_stage", 0)) < 4:
				_medallion_stage(4, "n_truth_4")
		"pup_tracks":
			hud.call("toast", "На влажной земле — крошечные следы лап. Они ведут в лес…", Color(1, 0.9, 0.6))


func _check_stones() -> void:
	if _stones == null or String(_rpg.call("quest_state", "c1_ruins")) != "active":
		return
	if int(_rpg.call("current_obj", "c1_ruins")) == 1 and int(_rpg.call("count", "q_shard")) == 0:
		if not _stones.has_meta("dropped"):
			_stones.set_meta("dropped", true)
			Pickup.drop(scene, _stones.global_position + Vector3(0, 1.4, 0), "q_shard", 1)


func _check_ruins() -> void:
	for r: Node3D in [_record, _archive]:
		if r == null or not is_instance_valid(r):
			continue
		var it := String(r.get_meta("item"))
		var active := false
		if it == "q_record":
			active = String(_rpg.call("quest_state", "c2_record")) == "active" and int(_rpg.call("current_obj", "c2_record")) == 1
		else:
			active = String(_rpg.call("quest_state", "c3_archive")) == "active" and int(_rpg.call("current_obj", "c3_archive")) == 1
		var item := r.get_node_or_null("Item") as Node3D
		if item != null:
			item.visible = active
			item.rotation.y += get_process_delta_time() * 1.2
		if not active or player.global_position.distance_to(r.global_position) > 3.5:
			continue
		_gs.call("prompt", "E — осмотреть находку")
		if _e_edge:
			if it == "q_record":
				_rpg.call("add_item", "q_record", 1)
				_rpg.call("check_quests")
				hud.call("banner", "Летопись пепла", "Обугленные страницы… и знак твоего медальона.")
			else:
				_rpg.call("quest_event", "reach", "frost_archive")
				hud.call("banner", "Древний архив", "Ледяные таблички хранят имена Хранителей.")
			_sfx("book_open")
			FX.pillar(scene, r.global_position, Color(1, 0.8, 0.4), 6.0, 1.0, 1.0)


func _check_gates() -> void:
	var lvl := int(_rpg.get("level"))
	for g: Array in _gates:
		var node: Node = g[0]
		var need := int(g[1])
		var ok := lvl >= need
		if node != null and is_instance_valid(node):
			if "enabled" in node:
				node.set("enabled", ok)
			elif node is Area3D:
				(node as Area3D).monitoring = ok
		if ok:
			continue
		var at: Vector3 = g[2]
		var d := player.global_position - at
		d.y = 0
		if d.length() < float(g[3]):
			if _gate_msg_t <= 0.0:
				_gate_msg_t = 3.0
				_gs.call("notify", "%s\nВаш уровень слишком низок. Необходимо достичь уровня %d." % [g[4], need], 3.5)
				_sfx("locked")
			var push := d.normalized() if d.length() > 0.1 else Vector3(0, 0, 1)
			player.global_position += push * (float(g[3]) + 1.5 - d.length())
			player.velocity = Vector3.ZERO


func _check_music() -> void:
	if _boss_music or _cut:
		return
	var z := ""
	var pp := player.global_position
	match kind:
		"emerald":
			z = "village" if Vector2(pp.x + 2, pp.z - 170).length() < 190.0 else "forest"
		"infernal":
			var dg := get_tree().get_first_node_in_group("volcano_dungeon")
			z = "volcano" if dg != null and dg.has_method("is_inside") and bool(dg.call("is_inside", pp)) else "fire"
		"frostfall":
			z = "dungeon" if pp.z < -365.0 else "winter"
		"undead":
			z = "dungeon"
		"final":
			z = "final"
	if z != _music_zone:
		_music_zone = z
		_music(z)
	# зима: в подземелье героя возвращает ко входу
	if kind == "frostfall":
		player.set("_spawn", Vector3(40, 93.6, -372.2) if pp.z < -365.0 else Vector3(-230, 30.5, 354))


func _music(n: String) -> void:
	if _au != null:
		_au.call("music", n, 2.5)


func _check_pet() -> void:
	if not bool((_rpg.get("pet") as Dictionary)["owned"]) or kind in ["", "intro"]:
		return
	if get_tree().get_first_node_in_group("pet") != null:
		return
	var p := CharacterBody3D.new()
	p.set_script(Pet)
	p.name = "PetLuchik"
	p.position = player.global_position + player.global_transform.basis.x * 1.5 + Vector3(0, 0.4, 0)
	scene.add_child(p)


func _check_puppy_pick() -> void:
	if _puppy == null or not is_instance_valid(_puppy) or bool(_gs.call("get_flag", "pup_found", false)):
		return
	if player.global_position.distance_to(_puppy.global_position) < 3.0:
		for m in get_tree().get_nodes_in_group("mobs"):
			if String(m.get("mob_id")) == "wolf" and String(m.get("state")) != "dead" and (m as Node3D).global_position.distance_to(_puppy.global_position) < 18.0:
				_gs.call("prompt", "Сначала отгоните волков!")
				return
		_gs.call("prompt", "E — взять щенка")
		if _e_edge:
			_gs.call("set_flag", "pup_found", true)
			_puppy.set("mode", "follow")
			if _au != null:
				_au.call("say", "puppy_found_f" if _female else "puppy_found", "")
			_sfx("bark")
			_rpg.call("check_quests")
			hud.call("toast", "Щенок радостно виляет хвостом и бежит за вами. Верните его Малуше!", Color(1, 0.9, 0.6))


func _check_medallion() -> void:
	if _medallion == null or not is_instance_valid(_medallion):
		return
	_medallion.rotation.y += get_process_delta_time() * 1.5
	if player.global_position.distance_to(_medallion.global_position) < 2.6:
		_gs.call("prompt", "E — взять семейный медальон")
		if _e_edge:
			_medallion.queue_free()
			_medallion = null
			_rpg.call("add_item", "q_medallion", 1)
			_gs.call("set_flag", "medallion_taken", true)
			_rpg.call("check_quests")
			hero_voice("medal")
			_sfx("pickup")
			hud.call("toast", "Медальон AURELION — у вас. Попрощайтесь с соседями: травница Зоряна живёт рядом, торговец Радим — на площади.", Color(1, 0.9, 0.6))


func _check_story() -> void:
	# все три печати у героя: открывается глава 4
	var all := true
	for id: String in _gs.get("ORDER"):
		if not bool(_gs.call("has_artifact", id)):
			all = false
	if all and String(_rpg.call("quest_state", "c4_gate")) == "" and bool(_rpg.call("quest_done", "c3_titan")):
		_rpg.call("start_quest", "c4_gate")
	if bool(_gs.get("gate_open")) and not bool(_gs.call("get_flag", "gate_open", false)):
		_gs.call("set_flag", "gate_open", true)
		_rpg.call("check_quests")


# ---------------------------------------------------------------- сюжет

func _medallion_stage(n: int, voice: String) -> void:
	if int(_gs.call("get_flag", "medallion_stage", 0)) >= n:
		return
	_gs.call("set_flag", "medallion_stage", n)
	var titles := ["", "Видение", "Летопись пепла", "Архив льда", "Правда наследника"]
	hud.call("banner", "Медальон AURELION — " + String(titles[n]), "Tab — артефакты и история медальона")
	if player != null:
		FX.pillar(scene, player.global_position, Color(1.0, 0.85, 0.4), 7.0, 1.4, 0.9)
	_sfx("artifact")
	hero_voice("artifact")
	if _au != null and voice != "":
		_au.call("say", voice, "")
	_gs.call("save_game")


func on_quest_started(_id: String) -> void:
	_sfx("quest_new")


func on_quest_done(id: String) -> void:
	match id:
		"c0_home":
			hud.call("banner", "Первые шаги", "Гильдия авантюристов — у северных казарм за площадью")
		"c1_guild":
			hero_voice("victory")
		"c1_puppy":
			puppy_reunion()
		"c2_record":
			_medallion_stage(2, "n_record_2")
		"c3_archive":
			_medallion_stage(3, "n_archive_3")


func on_artifact(id: String) -> void:
	_rpg.call("check_quests")
	match id:
		"core_magma_tyrant":
			_medallion_stage(1, "n_vision_1")
			if String(_rpg.call("quest_state", "c2_portal")) == "":
				_rpg.call("start_quest", "c2_portal")
		"heart_colossus":
			hud.call("toast", "Печать Природы возвращена. Портал на площади теперь слышит зов Королевства Вечного Льда.", Color(0.7, 1, 0.7))
		"heart_frost_yeti":
			hud.call("toast", "Все три печати собраны! Возвращайтесь в Изумрудную Гавань — к Вратам Вечности на востоке.", Color(0.8, 0.9, 1))


func boss_awake(b: Node) -> void:
	_boss_music = true
	var bid := String(b.get("boss_id"))
	_music(String(Boss.CFG[bid]["music"]))
	var intro := String(Boss.CFG[bid].get("intro", ""))
	if intro != "" and _au != null:
		_au.call("say", intro, String(b.get("title")))
	if bid == "azrak":
		_azrak_dialogue(b)


func _azrak_dialogue(b: Node) -> void:
	if bool(_gs.call("get_flag", "azrak_talked", false)) or _au == null:
		return
	_gs.call("set_flag", "azrak_talked", true)
	var lines := ["az_01", "az_02", "az_03", "az_04", "az_05"]
	var reply := "reply_%s_%s" % [String(_rpg.get("cls")), "f" if _female else "m"]
	var total := 0.0
	for l: String in lines:
		_au.call("say", l, "Азрак")
		total += float(_au.call("line_length", l)) + 0.3
	_au.call("say", reply, "")
	total += float(_au.call("line_length", reply)) + 0.5
	b.set("_t", -total)
	_cut = true
	if player != null:
		player.set("frozen", true)
	# кинокамера: Азрак и герой в кадре, пока звучит разговор
	var bn := b as Node3D
	var prev_cam := scene.get_viewport().get_camera_3d()
	var cam := Camera3D.new()
	cam.fov = 55.0
	scene.add_child(cam)
	var bp := bn.global_position
	var dir := player.global_position - bp
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.1 else Vector3(0, 0, 1)
	bn.rotation.y = atan2(-dir.x, -dir.z)
	var side := dir.cross(Vector3.UP)
	cam.global_position = bp + dir * 9.0 + side * 3.5 + Vector3(0, 3.0, 0)
	cam.look_at(bp + Vector3(0, 2.2, 0) + dir * 2.5, Vector3.UP)
	cam.make_current()
	var t := 0.0
	var hold := maxf(total, 3.0)
	while t < hold and is_instance_valid(cam) and is_instance_valid(bn):
		t += get_process_delta_time()
		# вступление арены по окончании возвращает свою камеру — держим кадр на Азраке
		if t > 0.2 and scene.get_viewport().get_camera_3d() != cam:
			cam.make_current()
		# медленный наезд камеры
		cam.global_position = cam.global_position.lerp(bp + dir * 6.5 + side * 2.5 + Vector3(0, 2.6, 0), get_process_delta_time() * 0.08)
		cam.look_at(bp + Vector3(0, 2.2, 0) + dir * 2.0, Vector3.UP)
		await get_tree().process_frame
	if is_instance_valid(cam):
		cam.queue_free()
	var pcam: Camera3D = null
	if player != null and is_instance_valid(player):
		pcam = player.find_child("Camera3D", true, false) as Camera3D
	if pcam != null:
		pcam.make_current()
	elif prev_cam != null and is_instance_valid(prev_cam):
		prev_cam.make_current()
	_cut = false
	if player != null and is_instance_valid(player):
		player.set("frozen", false)


func boss_defeated(b: Node) -> void:
	_boss_music = false
	_music_zone = ""
	var bid := String(b.get("boss_id"))
	_gs.call("defeat_boss", bid)
	_rpg.call("check_quests")
	hero_voice("victory")
	var art := String(DB.BOSSES[bid].get("artifact", ""))
	var has_reward := b.get_parent() != null and b.get_parent().get_node_or_null("Reward") != null
	if art != "" and not has_reward and not bool(_gs.call("has_artifact", art)):
		_drop_artifact(art, (b as Node3D).global_position)
	if bid == "stone_colossus":
		_gs.call("set_flag", "colosseum_trial", true)
		_rpg.call("add_item", "w_katana_3" if String(_rpg.get("cls")) == "swordsman" else ("w_bow_3" if String(_rpg.get("cls")) == "archer" else "a_chain_2"), 1)
		if hud != null:
			hud.call("toast", "Испытание Колизея пройдено! Награда — в сумке.", Color(1, 0.85, 0.35))
	if bid == "azrak":
		_gs.call("set_flag", "final_boss_defeated", true)
		_rpg.call("check_quests")
		await get_tree().create_timer(5.0).timeout
		_show_ending()


func _drop_artifact(id: String, at: Vector3) -> void:
	var ps := load("res://game/artifacts/Pickup_%s.tscn" % id) as PackedScene
	if ps == null:
		return
	var d := ps.instantiate() as Node3D
	d.position = at + Vector3(0, 0.2, 0)
	scene.add_child(d)


# ---------------------------------------------------------------- пробуждение героя (после вступления)

func _wake_sequence() -> void:
	if bool(_gs.call("get_flag", "woke", false)) or kind != "emerald":
		return
	_gs.call("set_flag", "woke", true)
	_cut = true
	player.set("frozen", true)
	var prev_cam := scene.get_viewport().get_camera_3d()
	var cam := Camera3D.new()
	cam.far = 6000.0
	cam.fov = 60.0
	scene.add_child(cam)
	cam.make_current()
	# пропуск только новым нажатием: клавиша, которой пропустили вступление, могла остаться зажатой
	var skip_prev := true
	var esc_prev := true
	# рассвет: тёплое низкое солнце
	var sun: DirectionalLight3D = null
	for l in scene.find_children("*", "DirectionalLight3D", true, false):
		sun = l
		break
	var sun_col := Color(1, 1, 1)
	var sun_rot := Vector3.ZERO
	if sun != null:
		sun_col = sun.light_color
		sun_rot = sun.rotation
		sun.light_color = Color(1.0, 0.72, 0.5)
		sun.rotation.x = -0.25
	_music("intro")
	if _au != null:
		for l: String in ["n_village_01", "n_village_02", "n_village_03"]:
			_au.call("say", l, "")
	var path := [Vector3(-260, 190, 520), Vector3(-80, 120, 380), Vector3(40, 60, 300), Vector3(16, 30, 268)]
	var look := [Vector3(0, 24, 150), Vector3(0, 24, 180), Vector3(8, 26, 256), Vector3(6, 26, 256)]
	var t := 0.0
	var total := 16.0
	while t < total and is_instance_valid(cam):
		var dt := get_process_delta_time()
		t += dt
		var k := clampf(t / total, 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		var f := k * (path.size() - 1)
		var i := mini(int(f), path.size() - 2)
		var u := f - i
		cam.global_position = (path[i] as Vector3).lerp(path[i + 1], u)
		var lk := (look[i] as Vector3).lerp(look[i + 1], u)
		cam.look_at(lk, Vector3.UP)
		if sun != null:
			sun.rotation.x = lerpf(-0.25, sun_rot.x, k * 0.6)
		var skip_now := Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_ENTER)
		var esc_now := Input.is_action_pressed("ui_cancel")
		if (esc_now and not esc_prev) or (skip_now and not skip_prev):
			break
		skip_prev = skip_now
		esc_prev = esc_now
		await get_tree().process_frame
	_fade(1.0, 0.5)
	await get_tree().create_timer(0.55).timeout
	if _au != null:
		_au.call("stop_voice")
	if sun != null:
		sun.light_color = sun_col.lerp(Color(1.0, 0.85, 0.7), 0.4)
		sun.rotation = sun_rot
	cam.queue_free()
	var pcam := player.get_node_or_null("Head/Camera3D") as Camera3D
	if pcam == null:
		pcam = player.find_child("Camera3D", true, false) as Camera3D
	if pcam != null:
		pcam.make_current()
	elif prev_cam != null and is_instance_valid(prev_cam):
		prev_cam.make_current()
	player.call("place", Vector3(3.6, 24.3, 256.3), PI * 0.5)
	# стол с медальоном у порога
	var at := _gpos(2.2, 259.0, 40.0)
	var table := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.2, 0.8, 0.8)
	table.mesh = bm
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.45, 0.3, 0.18)
	table.material_override = wm
	table.position = at + Vector3(0, 0.4, 0)
	scene.add_child(table)
	_medallion = Node3D.new()
	_medallion.position = at + Vector3(0, 1.05, 0)
	scene.add_child(_medallion)
	var md := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.09
	tm.outer_radius = 0.16
	md.mesh = tm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(1.0, 0.8, 0.35)
	gm.metallic = 0.9
	gm.roughness = 0.25
	gm.emission_enabled = true
	gm.emission = Color(1.0, 0.75, 0.3)
	gm.emission_energy_multiplier = 0.8
	md.material_override = gm
	md.rotation.x = PI * 0.5
	_medallion.add_child(md)
	var gl := OmniLight3D.new()
	gl.light_color = Color(1.0, 0.8, 0.4)
	gl.light_energy = 1.2
	gl.omni_range = 3.0
	_medallion.add_child(gl)
	_fade(0.0, 1.2)
	_cut = false
	player.set("frozen", false)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_music("village")
	_music_zone = "village"
	hero_voice("wake")
	if String(_rpg.call("quest_state", "c0_home")) == "":
		_rpg.call("start_quest", "c0_home", true)
	_rpg.set("tracked", "c0_home")
	hud.call("banner", "Изумрудная Гавань", "Утро наследника")
	_gs.call("save_game")


var _fader: CanvasLayer
var _fade_rect: ColorRect


func _fade(to: float, time: float) -> void:
	if _fader == null or not is_instance_valid(_fader):
		_fader = CanvasLayer.new()
		_fader.layer = 50
		_fade_rect = ColorRect.new()
		_fade_rect.color = Color(0, 0, 0, 0)
		_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fader.add_child(_fade_rect)
		scene.add_child(_fader)
	var tw := _fade_rect.create_tween()
	tw.tween_property(_fade_rect, "color:a", to, time)


# ---------------------------------------------------------------- финал

func _show_ending() -> void:
	if _ending != null:
		return
	_music("ending")
	_ending = CanvasLayer.new()
	_ending.layer = 40
	scene.add_child(_ending)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ending.add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 18)
	v.modulate.a = 0.0
	_ending.add_child(v)
	var UIStyle := load("res://game/scripts/ui_style.gd")
	var t := Label.new()
	t.text = "Легенда восстановлена.\nНебесные королевства спасены."
	UIStyle.call("text", t, 54, Color(1.0, 0.85, 0.45), true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var s := Label.new()
	s.text = "SKYBOUND LEGENDS: THE SHATTERED KINGDOM\n\nАзрак повержен. Врата Вечности сомкнулись навсегда.\nИмя рода AURELION снова звучит у каждого очага.\n\nУровень героя: %d   ·   Время в пути: %d мин" % [int(_rpg.get("level")), int(float(_rpg.get("playtime")) / 60.0)]
	UIStyle.call("text", s, 22, Color(0.92, 0.88, 0.8), false)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(s)
	var b := Button.new()
	b.text = "Продолжить исследование мира"
	UIStyle.call("menu_button", b, 24)
	b.custom_minimum_size = Vector2(460, 56)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(b)
	b.pressed.connect(func() -> void:
		_ending.queue_free()
		_ending = null
		player.set("frozen", false)
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_gs.call("save_game")
		_music_zone = "")
	player.set("frozen", true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var tw := bg.create_tween()
	tw.tween_property(bg, "color:a", 0.88, 2.5)
	tw.parallel().tween_property(v, "modulate:a", 1.0, 3.0)
	if _au != null:
		_au.call("say", "n_ending_1", "")
		_au.call("say", "n_ending_2", "")
	_gs.call("save_game")


# ---------------------------------------------------------------- навыки, голос, мелочи

func hero_voice(what: String) -> void:
	if _au != null and _au.call("has_line", ("f_" if _female else "m_") + what):
		_au.call("say", ("f_" if _female else "m_") + what, "")


func smith_fx() -> void:
	_sfx("anvil")
	if player != null:
		FX.burst(scene, player.global_position + Vector3(0, 1.2, 0), Color(1, 0.7, 0.3), 30, 5.0)


func _sfx(n: String) -> void:
	if _au != null:
		_au.call("sfx", n)


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("pet_cmd") and player != null and not bool(player.get("frozen")):
		var p := get_tree().get_first_node_in_group("pet")
		if p != null:
			p.call("cycle_mode")
			if hud != null:
				hud.call("toast", "Лучик: " + String(p.get("mode_name")), Color(0.8, 1, 0.7))


func use_skill(i: int) -> void:
	if player == null or bool(player.get("frozen")) or String(player.get("state")) == "dead":
		return
	var sk: Array = _rpg.call("class_skills")
	if i >= sk.size():
		return
	var s: Dictionary = sk[i]
	var rank := int(_rpg.call("skill_rank", String(s["id"])))
	if rank <= 0:
		hud.call("toast", "Навык «%s» не изучен (K — навыки)." % s["name"], Color(1, 0.7, 0.5))
		return
	var cds: Array = hud.get("skills_cd")
	if float(cds[i]) > 0.0:
		return
	if float(player.get("stamina")) < float(s["cost"]):
		hud.call("toast", "Не хватает энергии.", Color(1, 0.7, 0.5))
		return
	player.call("use_stamina", float(s["cost"]), 0.6)
	cds[i] = float(s["cd"])
	var d: Dictionary = _rpg.call("derived")
	var power := float(d["mpow"]) * 1.1 + float(d["atk"]) * 0.35 if s.get("magic", false) else float(d["atk"])
	var mult := float(s["k"]) * (1.0 + 0.2 * (rank - 1))
	var dmg := power * mult
	var col: Color = s["fx"]
	var crit := randf() < float(d["crit"])
	if crit:
		dmg *= 1.8
	if bool(player.call("can_act")):
		player.call("act", StringName(String(s.get("anim", "attack"))), {"face": true})
	var fwd: Vector3 = player.call("cam_forward")
	fwd.y = 0
	fwd = fwd.normalized()
	var pp := player.global_position
	match String(s["kind"]):
		"nova":
			var r := float(s.get("radius", 4.0))
			FX.ring(scene, pp + Vector3(0, 0.2, 0), r, col, 0.5)
			FX.burst(scene, pp + Vector3(0, 1.0, 0), col, 40, 7.0)
			for en in get_tree().get_nodes_in_group("enemies"):
				var n := en as Node3D
				if n != null and n.global_position.distance_to(pp) < r + 0.8 and n.has_method("take_damage"):
					n.call("take_damage", dmg, player, crit)
					if n.has_method("stagger"):
						n.call("stagger", (n.global_position - pp).normalized() * 4.0)
			_sfx("holy" if s.get("magic", false) else "swing")
		"bolt":
			Projectile.spawn(scene, pp + Vector3(0, 1.3, 0) + fwd * 1.2, fwd, {"speed": float(s.get("speed", 28.0)), "damage": dmg,
				"color": col, "friendly": true, "pierce": bool(s.get("pierce", false)), "slow": float(s.get("slow", 0.0)),
				"source": player, "kind": "wave" if String(_rpg.get("cls")) == "swordsman" else ("arrow" if String(_rpg.get("cls")) == "archer" else "orb"), "radius": 1.2, "life": 2.5})
			_sfx("magic_cast" if s.get("magic", false) else "arrow")
		"heal":
			var h := float(player.get("max_hp")) * float(s["k"]) + float(d["mpow"]) * 2.0 * (1.0 + 0.2 * (rank - 1))
			_rpg.call("heal_player", h)
			FX.aura(player, col, 0.8, 40, 2.0, 0.08).one_shot = true
			FX.burst(scene, pp + Vector3(0, 1.0, 0), col, 30, 3.0)
			_sfx("heal")
		"rain":
			var tgt: Vector3 = player.call("aim_point", 40.0)
			if tgt.distance_to(pp) > 30.0 or tgt == Vector3.ZERO:
				tgt = pp + fwd * 12.0
			var r := float(s.get("radius", 5.0))
			FX.telegraph(scene, tgt, r, 0.5, col)
			_sfx("arrow")
			for k in 3:
				await get_tree().create_timer(0.5 + k * 0.35).timeout
				if not is_instance_valid(scene):
					return
				FX.ring(scene, tgt + Vector3(0, 0.2, 0), r, col, 0.3)
				for en in get_tree().get_nodes_in_group("enemies"):
					var n := en as Node3D
					if n != null and n.global_position.distance_to(tgt) < r + 0.5 and n.has_method("take_damage"):
						n.call("take_damage", dmg * 0.45, player, crit)
		"buff":
			var bid := "dmg_trance" if String(_rpg.get("cls")) != "archer" else "speed"
			(_rpg.get("buffs") as Dictionary)[bid] = [float(s["k"]), float(s.get("time", 10.0))]
			_rpg.call("apply_to_player", player)
			FX.pillar(scene, pp, col, 4.0, 0.8, 1.0)
			_sfx("levelup")
			if bid == "dmg_trance":
				player.set("stamina", float(player.get("max_stamina")))


## Цель отслеживаемого задания для миникарты и карты (или null).
func quest_target() -> Variant:
	if player == null:
		return null
	var act: Array = _rpg.call("active_quests")
	var qid := String(_rpg.get("tracked"))
	if qid == "" or not _rpg.call("quest_active", qid):
		if act.is_empty():
			return null
		qid = String(act[0])
	var q: Dictionary = DB.QUESTS[qid]
	var i := int(_rpg.call("current_obj", qid))
	if i < 0 or i >= (q["obj"] as Array).size():
		return null
	var o: Dictionary = q["obj"][i]
	var id := String(o.get("id", ""))
	var home := _quest_island(qid, o)
	if home != "" and home != kind and kind in ["emerald", "infernal", "frostfall"]:
		return _portal.global_position if _portal != null else PORTAL_POS.get(kind)
	match String(o["t"]):
		"talk":
			return _npc_pos(id)
		"reach":
			if PLACES.has(id):
				var e: Array = PLACES[id]
				return Vector3(float(e[0]), player.global_position.y, float(e[1]))
		"kill":
			return _zone_pos(id)
		"collect":
			if id == "q_shard" and _stones != null:
				return _stones.global_position
			if id == "q_record" and _record != null:
				return _record.global_position
			if DB.MOBS.has(id):
				return _zone_pos(id)
			for m: String in DB.MOBS:
				for l: Array in DB.MOBS[m]["loot"]:
					if String(l[0]) == id:
						return _zone_pos(m)
		"flag":
			match id:
				"license":
					return _npc_pos("registrar")
				"medallion_taken":
					return _medallion.global_position if _medallion != null else null
				"pup_trail":
					var st := int(_gs.call("get_flag", "pup_step", 0))
					if st < PUP_TRAIL.size():
						var v: Vector2 = PUP_TRAIL[st]
						return Vector3(v.x, player.global_position.y, v.y)
				"pup_found":
					return _puppy.global_position if _puppy != null and is_instance_valid(_puppy) else null
				"gate_open":
					return Vector3(925, 23, 440)
				"upgraded_once":
					return _npc_pos("smith")
		"boss":
			match id:
				"magma_golem":
					return Vector3(40, 77, -400)
				"magma_lord":
					var de := scene.find_child("DungeonEntrance", true, false) as Node3D
					return de.global_position if de != null else null
				"frost_titan":
					return Vector3(40, 93, -363)
				"azrak":
					return Vector3(925, 23, 440)
	return null


func _quest_island(qid: String, o: Dictionary) -> String:
	var ch := int(DB.QUESTS[qid]["chapter"])
	if String(o["t"]) == "reach":
		var id := String(o["id"])
		if id.begins_with("isl_"):
			return id.substr(4)
		if PLACES.has(id):
			return String(PLACES[id][3])
	if qid in ["c4_gate", "c4_azrak"]:
		return "emerald"
	return ["", "emerald", "infernal", "frostfall", "emerald"][clampi(ch, 0, 4)]


func _npc_pos(id: String) -> Variant:
	for n in get_tree().get_nodes_in_group("npcs"):
		if String(n.get("npc_id")) == id:
			return (n as Node3D).global_position
	for v in get_tree().get_nodes_in_group("villagers"):
		if String(v.get_meta("npc_id", "")) == id:
			return (v as Node3D).global_position
	return null


func _zone_pos(mob: String) -> Variant:
	var best: Variant = null
	var bd := 1e9
	for s in _spawners:
		if not is_instance_valid(s):
			continue
		for e: Array in s.get("mobs"):
			if String(e[0]) == mob:
				var d := (s as Node3D).global_position.distance_to(player.global_position)
				if d < bd:
					bd = d
					best = (s as Node3D).global_position
	return best


func map_info() -> Dictionary:
	var zones: Array = []
	for s in _spawners:
		if is_instance_valid(s):
			zones.append(s.call("info"))
	match kind:
		"emerald":
			return {"title": "Изумрудная Гавань — EMERALD HAVEN", "size": 1900.0, "center": Vector3(150, 0, 20), "zones": zones}
		"infernal":
			return {"title": "Пепельное Владычество — INFERNAL DOMINION", "size": 900.0, "center": Vector3(-60, 0, -120), "zones": zones}
		"frostfall":
			return {"title": "Королевство Вечного Льда — FROSTFALL KINGDOM", "size": 1300.0, "center": Vector3(-20, 0, -150), "zones": zones}
	var c := player.global_position if player != null else Vector3.ZERO
	return {"title": "Подземелье", "size": 400.0, "center": c, "zones": zones}

extends "res://game/tools/fi_base.gd"
## Подземелье Короля-Скелета — отдельная сцена под горой Первого острова.
## Каркас (сетка залов, лестницы, мосты, двери, рычаги, сундуки, головоломки, контрольные точки) —
## из генератора Древнего Святилища; здесь он переосмыслен как гробница Короля-Скелета, 8 зон:
##  1. Забытый зал           — огромные врата, Зал Пробуждения, статуи, фрески, лучи света;
##  2. Покои стражей          — кладовая и караульная, стойки с оружием, первые скелеты;
##  3. Древнее испытание     — четыре вращающиеся рунные колонны, подсказки на стенах, рычаг сброса;
##  4. Затопленное святилище — зал сломанного моста над тёмной водой, синие кристаллы, капель;
##  5. Механическое испытание — нажимные плиты, зеркала с лучом, скрытый источник энергии;
##  6. Лабиринт             — Лабиринт Корней с ориентирами, срезкой и тайниками;
##  7. Коридор Короля        — статуи воинов, знамёна, оружие, последний привал;
##  8. Тронный зал           — трон, цепи, сине-зелёные печати, облёт камерой и пробуждение Короля-Скелета.

const ISLAND_WORLD := "res://game/First_Island_World.scn"

var stats_d := {}


func build_dungeon() -> Node3D:
	world = Node3D.new()
	world.name = "SkeletonKingDungeon"
	_env()
	_retheme_mats()
	vd_cells = {}
	vd_links = []
	_vd_layout()
	_tomb_mats()
	vd_root = Node3D.new()
	vd_root.name = "VolcanoDungeon"
	vd_root.set_script(load(SDIR + "volcano_dungeon.gd"))
	vd_root.set("everywhere", true)
	vd_root.set("keep_lighting", true)
	vd_root.set("player_max_hp", 120.0)
	vd_root.set("player_damage", 24.0)
	vd_root.set("die_text", "Вы пали… Тьма гробницы отпускает вас у последней контрольной точки.")
	vd_root.set("hazard_text", "Ледяная чёрная вода утянула вас вниз! Вы очнулись у контрольной точки.")
	world.add_child(vd_root)
	_vd_check()
	var zones := {}
	for c: Vector2i in vd_cells:
		zones[vd_cells[c]["z"]] = true
	for z: String in zones:
		_wm(vd_root, "Shell_" + z, func() -> void: _vd_draw_shell(z))
		_wm(vd_root, "Decor_" + z, func() -> void: _vd_draw_decor(z))
	_vd_lights()
	_vd_lava_areas()
	_vd_objects()
	vd_root.set("cells", _vd_bounds())
	_retheme_nodes(vd_root)
	_sunken_sanctuary()
	_throne_room()
	_antechamber()
	_tomb_dressing()
	_player_node()
	flush_collision(world, "DungeonCollision")
	print("  skeleton king dungeon: cells=", vd_cells.size(), " ", stats_d)
	return world


# ---------------------------------------------------------------- окружение и материалы

func _env() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.012, 0.016)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.46, 0.5)
	env.ambient_light_energy = 0.3
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.08
	env.fog_enabled = true
	env.fog_light_color = Color(0.04, 0.07, 0.09)
	env.fog_density = 0.018
	# холодная дымка гробницы (объёмный туман включается на среднем и высоком качестве)
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color(0.55, 0.68, 0.72)
	env.volumetric_fog_emission = Color(0.01, 0.02, 0.025)
	env.volumetric_fog_length = 48.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.8
	env.ssao_enabled = true
	we.environment = env
	world.add_child(we)


## Лава святилища становится тёмной водой с сине-зелёным отсветом (Затопленное святилище, пропасть лабиринта).
func _retheme_mats() -> void:
	var water := Materials._m(Color(0.02, 0.07, 0.09, 0.94), null, null, 0.04, 0.3, Color(0.04, 0.35, 0.36), 0.16)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.resource_name = "sunken_water"
	mats["lava"] = water
	var fall := Materials._m(Color(0.5, 0.8, 0.85, 0.45), null, null, 0.1, 0.0, Color(0.3, 0.75, 0.8), 0.8)
	fall.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fall.cull_mode = BaseMaterial3D.CULL_DISABLED
	fall.resource_name = "sunken_fall"
	mats["lava_fall"] = fall


## Проверка проходимости (без рельефа острова — подземелье теперь отдельная сцена).
func _vd_check() -> void:
	var start := Vector2i(27, 0)
	sn_seen = {start: 0}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d in VD_DIRS:
			var n: Vector2i = c + d
			if not _open(n) or _t(n) == "void":
				continue
			var fa := _floor_at(c, d)
			var fb := _floor_at(n, -d)
			if is_nan(fa) or is_nan(fb) or absf(fa - fb) > 0.05:
				continue
			if not sn_seen.has(n):
				sn_seen[n] = int(sn_seen[c]) + 1
				queue.append(n)
	var lost: Array = []
	for c: Vector2i in vd_cells:
		if _t(c) in ["lava", "void"]:
			continue
		if not sn_seen.has(c):
			lost.append(c)
	print("  dungeon: cells=", vd_cells.size(), " unreachable=", lost, " throne_steps=", sn_seen.get(SN_ARENA, -1))


# ---------------------------------------------------------------- Король-Скелет (модели босса)

func _sn_mesh_boss_body() -> ArrayMesh:
	var B := "bone"
	var A := "iron"
	var G := "gold"
	# ноги-кости в поножах
	for sx: float in [-1.0, 1.0]:
		m(B).cyl(Vector3(sx * 0.55, 0.15, 0), Vector3(sx * 0.5, 1.05, 0.05), 0.13, 0.12, 6)
		sphere(B, Vector3(sx * 0.5, 1.08, 0.05), 0.17, 6, 4)
		m(B).cyl(Vector3(sx * 0.5, 1.1, 0.05), Vector3(sx * 0.42, 2.05, 0.0), 0.15, 0.13, 6)
		m(A).box(Vector3(sx * 0.55, 0.6, 0.12), Vector3(0.34, 0.75, 0.12))
		m(A).box(Vector3(sx * 0.58, 0.1, 0.18), Vector3(0.45, 0.2, 0.75))
		m(G).box(Vector3(sx * 0.55, 0.98, 0.2), Vector3(0.36, 0.1, 0.06))
	# таз и позвоночник
	m(B).box(Vector3(0, 2.1, 0), Vector3(1.1, 0.35, 0.55))
	m("cloth_black").box(Vector3(0, 1.75, 0.05), Vector3(1.25, 0.8, 0.7))
	for k in 6:
		m(B).box(Vector3(0, 2.35 + k * 0.17, -0.1), Vector3(0.18, 0.12, 0.18))
	# рёбра под разбитым панцирем
	for k in 5:
		var y := 2.85 + k * 0.22
		var w := 0.75 - absf(k - 2) * 0.08
		for sx: float in [-1.0, 1.0]:
			taper(B, PackedVector3Array([Vector3(0, y, -0.1), Vector3(sx * w * 0.8, y - 0.05, 0.1), Vector3(sx * w * 0.6, y - 0.12, 0.42), Vector3(sx * 0.12, y - 0.15, 0.5)]), 0.05, 0.035, 4)
	m(A).loft([rg(3.55, 0.9, 0.55), rg(3.85, 1.0, 0.6), rg(4.0, 0.85, 0.5)], 10, {"cap_top": true})
	m(G).loft([rg(3.62, 0.92, 0.56), rg(3.7, 0.93, 0.57)], 10)
	# наплечники с шипами
	for sx: float in [-1.0, 1.0]:
		sphere(A, Vector3(sx * 1.05, 3.85, 0), 0.48, 8, 4, 0.75)
		m(G).box(Vector3(sx * 1.05, 4.18, 0), Vector3(0.7, 0.08, 0.7))
		for k in 3:
			taper(A, PackedVector3Array([Vector3(sx * (0.85 + k * 0.2), 4.15, -0.1 + k * 0.08), Vector3(sx * (0.95 + k * 0.25), 4.75 - k * 0.1, -0.2)]), 0.09, 0.01, 4)
	# левая рука опущена, на кисти — обрывок цепи
	m(B).cyl(Vector3(-1.1, 3.7, 0), Vector3(-1.2, 2.7, 0.15), 0.12, 0.1, 6)
	sphere(B, Vector3(-1.2, 2.7, 0.15), 0.13, 6, 4)
	m(B).cyl(Vector3(-1.2, 2.7, 0.15), Vector3(-1.15, 1.85, 0.35), 0.1, 0.09, 6)
	m(A).cyl(Vector3(-1.2, 2.4, 0.25), Vector3(-1.18, 2.1, 0.3), 0.17, 0.17, 8)
	big_chain(Vector3(-1.18, 2.15, 0.3), Vector3(-1.45, 0.5, 0.6), 0.28, 0.04, 0.2, "iron")
	m(B).box(Vector3(-1.15, 1.75, 0.38), Vector3(0.25, 0.22, 0.18))
	# шея и череп
	m(B).cyl(Vector3(0, 4.0, -0.05), Vector3(0, 4.3, 0), 0.12, 0.12, 6)
	sphere(B, Vector3(0, 4.62, 0.02), 0.42, 10, 6, 1.05)
	m(B).box(Vector3(0, 4.3, 0.22), Vector3(0.5, 0.2, 0.35))
	for k in 6:
		m(B).box(Vector3(-0.18 + k * 0.072, 4.2, 0.4), Vector3(0.05, 0.08, 0.04))
	m("black").box(Vector3(-0.16, 4.63, 0.39), Vector3(0.16, 0.14, 0.06))
	m("black").box(Vector3(0.16, 4.63, 0.39), Vector3(0.16, 0.14, 0.06))
	m("black").box(Vector3(0, 4.46, 0.42), Vector3(0.08, 0.1, 0.03))
	# корона
	m(G).loft([rg(4.88, 0.44, 0.44), rg(5.05, 0.46, 0.46)], 12, {"two_sided": true})
	for k in 7:
		var a := TAU * k / 7.0
		taper(G, PackedVector3Array([Vector3(cos(a) * 0.45, 5.03, sin(a) * 0.45), Vector3(cos(a) * 0.5, 5.4 + 0.12 * (k % 2), sin(a) * 0.5)]), 0.06, 0.01, 4)
	for k in 3:
		var a := PI * 0.5 + (k - 1) * 0.55
		m("gem_green").box(Vector3(cos(a) * 0.46, 4.96, sin(a) * 0.46), Vector3(0.08, 0.08, 0.04), Vector3(0, -a + PI * 0.5, 0))
	# рваный плащ
	var rows: Array = []
	for i in 6:
		var yy := 3.9 - i * 0.7
		var row := PackedVector3Array()
		for k in 7:
			var tt := float(k) / 6.0 - 0.5
			row.append(Vector3(tt * (2.0 + i * 0.18), yy, -0.6 - i * 0.12 - 0.12 * sin(k * 1.4 + i)))
		rows.append(row)
	m("cloth_black").sheet(rows, func(i: int, j: int) -> float: return -1.0 if (i == 4 and j % 3 == 1) or (i == 3 and j == 5) else 1.0)
	return finish("sn_boss_body")


func _sn_mesh_boss_arm() -> ArrayMesh:
	# правая рука с огромным мечом, по клинку бежит сине-зелёное пламя
	m("bone").cyl(Vector3(0, 0, 0), Vector3(0, -0.95, 0.15), 0.13, 0.11, 6)
	sphere("bone", Vector3(0, -0.95, 0.15), 0.14, 6, 4)
	m("bone").cyl(Vector3(0, -0.95, 0.15), Vector3(0, -1.75, 0.35), 0.11, 0.1, 6)
	m("iron").cyl(Vector3(0, -1.25, 0.25), Vector3(0, -1.6, 0.32), 0.18, 0.18, 8)
	m("leather").cyl(Vector3(0, -1.6, 0.35), Vector3(0, -2.2, 0.35), 0.07, 0.07, 6)
	m("gold").box(Vector3(0, -2.25, 0.35), Vector3(0.9, 0.14, 0.2))
	sphere("gem_green", Vector3(0, -2.25, 0.47), 0.08, 6, 4)
	m("steel").box(Vector3(0, -3.9, 0.35), Vector3(0.36, 3.2, 0.07))
	taper("steel", PackedVector3Array([Vector3(0, -5.5, 0.35), Vector3(0, -6.0, 0.35)]), 0.18, 0.01, 4)
	m("teal_glow").box(Vector3(0, -3.9, 0.39), Vector3(0.08, 3.0, 0.02))
	m("teal_glow").box(Vector3(0, -3.9, 0.31), Vector3(0.08, 3.0, 0.02))
	return finish("sn_boss_arm")


func _sn_mesh_boss_core() -> ArrayMesh:
	# огни в глазницах и сердце из сине-зелёного пламени в груди
	m("teal_glow").box(Vector3(-0.16, 4.63, 0.42), Vector3(0.09, 0.07, 0.02))
	m("teal_glow").box(Vector3(0.16, 4.63, 0.42), Vector3(0.09, 0.07, 0.02))
	sphere("teal_glow", Vector3(0, 3.05, 0.15), 0.22, 8, 5)
	for k in 5:
		var a := TAU * k / 5.0
		m("teal_glow").box(Vector3(cos(a) * 0.3, 3.05 + sin(a) * 0.3, 0.2), Vector3(0.05, 0.3, 0.02), Vector3(0, 0, a))
	return finish("sn_boss_core")


# ---------------------------------------------------------------- новые тексты, названия, свет

const LORE := {
	"Lore_Entrance": "«Гробница Древнего Короля. Пришедший пройдёт покои стражей, испытание рун, затопленное святилище, механизм предков и лабиринт. Лишь достойный увидит трон.»",
	"Lore_Explorer": "Дневник исследователя: «Мы спустились за легендой о спящем Короле. Двери внизу открываются лишь тем, кто читает знаки на стенах… Пишу при свете последнего факела.»",
	"Lore_Storage": "Опись покоев стражей: «Щиты — 40. Копья — 60. Масло для светильников — 12 бочек. Ключи от нижних залов переданы жрецам механизма.»",
	"Lore_Research": "Записки жреца: «Король слеп в ярости. Бросаясь вперёд, он сокрушает всё на пути — даже колонны тронного зала. Врезавшись, он оглушён и уязвим.»",
	"Lore_Prep": "«Последний привал. Испей из источника и возьми оружие павших. Дальше — тронный зал Короля-Скелета. Помни: колонны зала — твой щит.»",
	"Lore_End": "«Король пал, и гробница затихает. Но три великих стража островов ещё хранят свои сердца — Камень, Пламя и Лёд. Где-то у края острова ждут врата, что откроются лишь им.»",
}

const TITLES := {
	"Entrance": "1. Забытый зал — врата гробницы",
	"Awakening": "1. Забытый зал",
	"Storage": "2. Покои стражей",
	"Bridge": "4. Затопленное святилище",
	"BridgeWest": "4. Затопленное святилище — западный берег",
	"Trial": "3. Древнее испытание",
	"GuardianGate": "2. Покои стражей — зал каменных стражей",
	"Mechanism": "5. Механическое испытание",
	"Maze": "6. Лабиринт",
	"Courtyard": "6. Лабиринт — двор разбитого круга",
	"ChasmEast": "6. Лабиринт — над тёмной водой",
	"Fountain": "6. Лабиринт — источник",
	"Prep": "7. Коридор Короля — последний привал",
	"ArenaGate": "7. Коридор Короля — у тронного зала",
}

const SWAP := [["Страж Святилища", "Король-Скелет"], ["Стража Святилища", "Короля-Скелета"], ["Сердце Бездны", "Корона Древнего Короля"],
	["пока Страж жив", "пока Король жив"], ["Святилище", "Гробница"], ["Хранителя", "Короля"]]


func _swap(s: String) -> String:
	for p: Array in SWAP:
		s = s.replace(String(p[0]), String(p[1]))
	return s


func _retheme_nodes(root: Node) -> void:
	for n in root.find_children("*", "", true, false):
		var nm := String(n.name)
		if LORE.has(nm):
			n.set("text", LORE[nm])
		for prop: String in ["text", "start_text", "clear_text", "done_text", "locked_hint", "reward", "title"]:
			if prop in n and typeof(n.get(prop)) == TYPE_STRING:
				n.set(prop, _swap(String(n.get(prop))))
		if n.has_meta("title"):
			n.set_meta("title", TITLES.get(nm, _swap(str(n.get_meta("title")))))
		if n is OmniLight3D:
			var l := n as OmniLight3D
			var c := l.light_color
			# отсвет лавы → холодный сине-зелёный отсвет воды
			if c.is_equal_approx(Color(1.0, 0.36, 0.07)):
				l.light_color = Color(0.2, 0.85, 0.8)
				l.light_energy = 1.6
	var arena := root.get_node("Arena")
	arena.set("boss_title", "Король-Скелет")
	arena.set("intro_text", "Двери захлопнулись… Цепи на троне лопаются — Король-Скелет пробуждается!")
	arena.set("win_text", "Король-Скелет рассыпается в прах! Сокровищница гробницы открыта.")
	arena.set("intro_time", 6.0)
	var boss := arena.get_node("Boss")
	boss.set("title", "Король-Скелет")
	boss.set("max_hp", 850.0)
	boss.set("damage", 20.0)
	boss.set("speed", 4.0)
	boss.set("attack_range", 4.6)
	boss.set("hit_reach", 5.5)
	boss.set("rage_text", "Король-Скелет в ярости! Сине-зелёное пламя охватило его меч, удары стали быстрее.")
	boss.set("stun_text", "Король врезался в колонну и оглушён! Бей!")
	var bl := boss.get_node_or_null("Body/Core/Light") as OmniLight3D
	if bl != null:
		bl.light_color = Color(0.25, 1.0, 0.8)
		bl.position = Vector3(0, 3.6, 1.0)
	# награда: отметка победы (без артефакта) — арена запоминает победу после загрузки
	var reward := Node3D.new()
	reward.name = "Reward"
	reward.set_script(load(GSDIR + "boss_reward.gd"))
	reward.set("boss_id", "skeleton_king")
	reward.set("flag", "skeleton_king_defeated")
	reward.position = boss.position
	arena.add_child(reward)
	# свет тронного зала — холодный
	for l in root.get_node("Area8_Arena").get_children():
		if l is OmniLight3D and (l as OmniLight3D).light_color.is_equal_approx(Color(1.0, 0.6, 0.35)):
			(l as OmniLight3D).light_color = Color(0.45, 0.9, 0.85)


# ---------------------------------------------------------------- 4. Затопленное святилище

func _sunken_sanctuary() -> void:
	var g := _group(vd_root, "Area4_SunkenSanctuary")
	var y := _ly(15)
	var water := y - 2.45
	_wm(g, "Crystals", func() -> void:
		vd_rng.seed = 4404
		# кристаллы из воды и у стен затопленного зала
		for k in 26:
			var c := Vector2i(vd_rng.randi_range(8, 14), vd_rng.randi_range(11, 16))
			if c.y == 14:
				continue
			var base := _cc(c) + Vector3(vd_rng.randf_range(-2.5, 2.5), 0, vd_rng.randf_range(-2.5, 2.5))
			var in_water := _t(c) == "lava"
			var by := water - 0.3 if in_water else y
			_crystal_cluster(base + Vector3(0, by, 0), vd_rng.randf_range(0.7, 1.6) * (1.3 if in_water else 1.0), 4400 + k)
		# кристаллы на стенах
		for c in range(8, 15):
			for r: int in [11, 16]:
				if vd_rng.randf() < 0.6:
					var p := _cc(Vector2i(c, r)) + Vector3(vd_rng.randf_range(-2, 2), y + vd_rng.randf_range(4.0, 9.0), (2.7 if r == 11 else -2.7))
					_crystal_cluster(p, vd_rng.randf_range(0.5, 1.0), 4500 + c * 3 + r)
		# сталактиты и капли
		for k in 14:
			var c := Vector2i(vd_rng.randi_range(8, 14), vd_rng.randi_range(11, 16))
			var top := _ceil(c)
			var p := _cc(c) + Vector3(vd_rng.randf_range(-2.5, 2.5), top, vd_rng.randf_range(-2.5, 2.5))
			taper("rock_world", PackedVector3Array([p, p + Vector3(0, -vd_rng.randf_range(1.0, 3.2), 0)]), vd_rng.randf_range(0.25, 0.5), 0.02, 5)
		# затонувшие колонны и статуя
		for e: Array in [[Vector2i(10, 12), 0.4], [Vector2i(12, 15), 1.9], [Vector2i(11, 16), -0.7]]:
			var p := _cc(e[0]) + Vector3(0, water - 1.0, 0)
			push(Transform3D(Basis(Vector3.UP, float(e[1])) * Basis(Vector3(0, 0, 1), 1.2), p))
			m("marble").cyl(Vector3(0, -2.0, 0), Vector3(0, 3.0, 0), 0.8, 0.75, 8)
			m("moss").cyl(Vector3(0, 1.0, 0), Vector3(0, 1.8, 0), 0.82, 0.82, 8)
			pop()
		ring_tube("teal_glow", _cc(Vector2i(11, 13)) + Vector3(0, water + 0.03, 0), Vector3.RIGHT, Vector3(0, 0, 1), 4.5, 0.05, 40, 4)
		ring_tube("teal_glow", _cc(Vector2i(11, 13)) + Vector3(0, water + 0.03, 0), Vector3.RIGHT, Vector3(0, 0, 1), 3.2, 0.03, 32, 4)
	)
	for c: Vector2i in [Vector2i(9, 12), Vector2i(13, 12), Vector2i(9, 16), Vector2i(13, 15), Vector2i(11, 11)]:
		_light(g, _cc(c) + Vector3(0, water + 1.5, 0), Color(0.35, 0.6, 1.0), 1.8, 12.0, 0.0)
	_motes(g, "Drips", _cc(Vector2i(11, 13)) + Vector3(0, y + 6.0, 0), Vector3(14.0, 4.0, 14.0), Color(0.55, 0.8, 1.0, 0.8), 70, 0.05, -4.0, 2.0)
	_motes(g, "Glimmer", _cc(Vector2i(11, 13)) + Vector3(0, water + 0.8, 0), Vector3(14.0, 0.6, 14.0), Color(0.3, 0.9, 0.85, 0.6), 60, 0.12, 0.1, 5.0)
	_sn_lore_wall(vd_root.get_node("Lore") as Node3D, "Lore_Sunken", Vector2i(14, 12), Vector2i(1, 0), 0.0,
		"«Когда Король уснул, подземные воды поднялись и затопили его святилище. Кристаллы светятся там, где когда-то горели его огни. Держись моста — вода не отпускает.»")
	stats_d["sunken_sanctuary"] = true


func _crystal_cluster(p: Vector3, s: float, seed_value: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	for k in r.randi_range(4, 7):
		var a := r.randf() * TAU
		var tilt := r.randf_range(0.0, 0.55)
		var d := Vector3(cos(a) * sin(tilt), cos(tilt), sin(a) * sin(tilt))
		var ln := r.randf_range(0.6, 1.5) * s
		taper("crystal_blue", PackedVector3Array([p - d * 0.1, p + d * ln]), r.randf_range(0.12, 0.22) * s, 0.01, 6)


# ---------------------------------------------------------------- 8. Тронный зал

func _throne_room() -> void:
	var C := _cp(SN_ARENA)
	var arena := vd_root.get_node("Arena")
	var boss := arena.get_node("Boss") as Node3D
	var tp := C + Vector3(0, 0, -15.5)
	# Король сидит у трона, лицом к центру зала
	boss.position = C + Vector3(0, 0.05, -11.5)
	boss.rotation.y = 0.0
	(arena.get_node("Reward") as Node3D).position = C + Vector3(0, 0, -9.0)
	var g := _group(vd_root, "Area8_Throne")
	_wm(g, "Throne", func() -> void:
		# ступени к трону
		for k in 4:
			m("stone_dark").box(tp + Vector3(0, 0.25 + k * 0.5, 2.6 - k * 0.8), Vector3(9.0 - k * 1.0, 0.5, 1.6))
			m("teal_glow").box(tp + Vector3(0, 0.5 + k * 0.5, 3.41 - k * 0.8), Vector3(8.6 - k * 1.0, 0.04, 0.02))
		var s := tp + Vector3(0, 2.0, 0)
		m("obsidian").box(s + Vector3(0, 0.6, 0), Vector3(3.6, 1.2, 2.4))
		m("obsidian").box(s + Vector3(0, 4.0, -1.0), Vector3(3.6, 7.0, 0.6))
		for sx: float in [-1.0, 1.0]:
			m("obsidian").box(s + Vector3(sx * 1.9, 1.6, 0), Vector3(0.5, 1.0, 2.4))
			sphere("bone", s + Vector3(sx * 1.9, 2.3, 0.9), 0.32, 8, 5)
			taper("obsidian", PackedVector3Array([s + Vector3(sx * 1.5, 7.4, -1.0), s + Vector3(sx * 2.4, 9.8, -1.1)]), 0.35, 0.02, 5)
		m("gold").box(s + Vector3(0, 7.55, -1.0), Vector3(3.8, 0.25, 0.7))
		# черепа на спинке и знак короля
		for k in 5:
			sphere("bone", s + Vector3(-1.4 + k * 0.7, 6.9, -0.65), 0.24, 8, 5)
		ring_tube("teal_glow", s + Vector3(0, 4.3, -0.68), Vector3.RIGHT, Vector3.UP, 1.1, 0.07, 32, 4)
		glyph("teal_glow", s + Vector3(0, 4.3, -0.67), Vector3.RIGHT, Vector3.UP, 1.2)
		# печати вокруг трона (то, что держало Короля во сне)
		for k in 3:
			ring_tube("teal_glow", tp + Vector3(0, 0.08, 4.0), Vector3.RIGHT, Vector3(0, 0, 1), 3.0 + k * 1.6, 0.06, 48, 4)
		for k in 10:
			var a := TAU * k / 10.0
			glyph("teal_glow", tp + Vector3(cos(a) * 5.4, 0.09, 4.0 + sin(a) * 5.4), Vector3(-sin(a), 0, cos(a)), Vector3(cos(a), 0, sin(a)), 0.7)
		# порванные цепи от стен к трону
		for e: Array in [[Vector3(-14, 16, -6), Vector3(-1.9, 4.5, 0.6)], [Vector3(14, 16, -6), Vector3(1.9, 4.5, 0.6)], [Vector3(-9, 19, -9), Vector3(-1.0, 8.5, -0.8)], [Vector3(9, 19, -9), Vector3(1.0, 8.5, -0.8)]]:
			var a: Vector3 = tp + e[0]
			var b: Vector3 = tp + Vector3(0, 2.0, 0) + e[1]
			big_chain(a, a.lerp(b, 0.62), 0.9, 0.15, 1.6, "iron")
			big_chain(b, b + Vector3(0, -2.0, 1.0), 0.6, 0.1, 0.3, "iron")
			ring_tube("iron", b, Vector3.RIGHT, Vector3.UP, 0.45, 0.12, 16, 6)
		# знамёна Короля по бокам
		for sx: float in [-1.0, 1.0]:
			var bp := tp + Vector3(sx * 7.5, 0, -1.0)
			m("iron").cyl(bp, bp + Vector3(0, 13.0, 0), 0.1, 0.08, 6)
			var rows: Array = []
			for i in 7:
				var row := PackedVector3Array()
				for k in 3:
					row.append(bp + Vector3(-1.0 + k * 1.0, 12.5 - i * 1.6, 0.15 + 0.08 * sin(i + k)))
				rows.append(row)
			m("cloth_black").sheet(rows, func(i: int, j: int) -> float: return -1.0 if i == 5 and j == (1 if sx > 0 else 0) else 1.0)
			glyph("teal_glow", bp + Vector3(0, 9.0, 0.3), Vector3.RIGHT, Vector3.UP, 0.9)
	)
	_wc(tp + Vector3(0, 0.95, 0.2), Vector3(9.0, 1.9, 5.2))
	_wc(tp + Vector3(0, 2.6, 0), Vector3(3.6, 1.2, 2.4))
	_wc(tp + Vector3(0, 6.0, -1.0), Vector3(3.6, 7.0, 0.6))
	_light(g, tp + Vector3(0, 6.0, 4.0), Color(0.3, 1.0, 0.85), 3.0, 18.0, 0.0)
	_light(g, tp + Vector3(0, 1.5, 6.0), Color(0.3, 1.0, 0.85), 2.0, 10.0, 0.0)
	_motes(g, "ThroneEnergy", tp + Vector3(0, 3.0, 2.0), Vector3(4.5, 3.0, 3.5), Color(0.3, 1.0, 0.85, 0.8), 80, 0.12, 0.35, 4.0)
	_motes(g, "HallDust", C + Vector3(0, 8.0, 0), Vector3(18.0, 7.0, 18.0), Color(0.6, 0.85, 0.85, 0.35), 90, 0.08, 0.05, 9.0)
	stats_d["throne"] = true


# ---------------------------------------------------------------- вход/выход и игрок

func _antechamber() -> void:
	var y19 := _ly(19)
	var z0 := VD_Z0
	var g := _group(vd_root, "Exit")
	_wm(g, "Antechamber", func() -> void:
		m("stone_dark").box(Vector3(0, y19 - 0.5, z0 + 4.0), Vector3(20.0, 1.0, 8.0))
		for sx: float in [-1.0, 1.0]:
			m("stone_dark").box(Vector3(sx * 10.0, y19 + 10.0, z0 + 4.0), Vector3(1.0, 20.0, 8.0))
		m("stone_dark").box(Vector3(0, y19 + 20.5, z0 + 4.0), Vector3(21.0, 1.0, 8.0))
		m("black").box(Vector3(0, y19 + 10.0, z0 + 8.2), Vector3(20.0, 20.0, 0.4))
		m("veil").box(Vector3(0, y19 + 7.0, z0 + 6.6), Vector3(14.0, 14.0, 0.05))
		for k in 6:
			glyph("teal_glow", Vector3(-9.45, y19 + 3.0 + k * 2.5, z0 + 4.0), Vector3(0, 0, 1), Vector3.UP, 0.8)
			glyph("teal_glow", Vector3(9.45, y19 + 3.0 + k * 2.5, z0 + 4.0), Vector3(0, 0, -1), Vector3.UP, 0.8)
	)
	_wc(Vector3(0, y19 - 0.5, z0 + 4.0), Vector3(20.0, 1.0, 8.0))
	for sx: float in [-1.0, 1.0]:
		_wc(Vector3(sx * 10.0, y19 + 10.0, z0 + 4.0), Vector3(1.0, 20.0, 8.0))
	_wc(Vector3(0, y19 + 10.0, z0 + 8.2), Vector3(20.0, 20.0, 0.4))
	_motes(g, "PortalMist", Vector3(0, y19 + 4.0, z0 + 6.3), Vector3(6.5, 4.0, 0.3), Color(0.35, 0.95, 0.8, 0.7), 60, 0.2, 0.3, 4.0)
	_omni(g, Vector3(0, y19 + 4.0, z0 + 5.0), Color(0.3, 0.95, 0.8), 2.0, 14.0)
	var portal := Area3D.new()
	portal.name = "ExitPortal"
	portal.set_script(load(GSDIR + "scene_portal.gd"))
	portal.set("target_scene", ISLAND_WORLD)
	portal.set("target_spawn", "PlayerSpawn_Dungeon_Return")
	portal.set("travel_text", "Вы выходите из гробницы на свет…")
	portal.collision_layer = 0
	portal.collision_mask = 1
	portal.position = Vector3(0, y19 + 3.0, z0 + 6.0)
	_box_shape(portal, "Shape", Vector3.ZERO, Vector3(16.0, 6.0, 1.6))
	g.add_child(portal)
	_marker(g, "FromIsland", _cp(Vector2i(27, 0), 0.1), 0.0)


func _player_node() -> void:
	_hero_player(world, _cp(Vector2i(27, 0), 0.2))


# ---------------------------------------------------------------- мрачная гробница: материалы, кости, паутина, цепи

## Материалы гробницы поверх материалов святилища (вызывается после _sn_mats).
func _tomb_mats() -> void:
	# зеркала механизма — светлое полированное серебро (без отражений окружения они были чёрными)
	var mg := mats.get("mirror_glass") as StandardMaterial3D
	if mg != null:
		mg.albedo_color = Color(0.78, 0.84, 0.88)
		mg.metallic = 0.55
		mg.roughness = 0.16
		mg.emission_enabled = true
		mg.emission = Color(0.32, 0.5, 0.56)
		mg.emission_energy_multiplier = 0.45
	# лучи света сквозь свод — тоньше и холоднее, не «жёлтые столбы»
	var sh := mats.get("shaft") as StandardMaterial3D
	if sh != null:
		sh.albedo_color = Color(0.7, 0.82, 0.95, 0.016)
	var sb := mats.get("shaft_blue") as StandardMaterial3D
	if sb != null:
		sb.albedo_color = Color(0.45, 0.7, 0.95, 0.022)
	var web := StandardMaterial3D.new()
	web.resource_name = "cobweb"
	web.albedo_color = Color(0.82, 0.84, 0.82, 0.38)
	web.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	web.cull_mode = BaseMaterial3D.CULL_DISABLED
	web.roughness = 1.0
	mats["cobweb"] = web
	var veil := web.duplicate() as StandardMaterial3D
	veil.resource_name = "cobweb_veil"
	veil.albedo_color = Color(0.8, 0.82, 0.8, 0.07)
	mats["cobweb_veil"] = veil
	if not mats.has("bone"):
		mats["bone"] = Materials._m(Color(0.78, 0.74, 0.62), null, null, 0.8)


func _tomb_dressing() -> void:
	var zones := {}
	for c: Vector2i in vd_cells:
		zones[vd_cells[c]["z"]] = true
	stats_d["bones"] = 0
	stats_d["webs"] = 0
	stats_d["chains"] = 0
	for z: String in zones:
		_wm(vd_root, "TombDressing_" + z, func() -> void: _tomb_zone(z))
	# луч механизма — тонкий бирюзовый
	var beams := 0
	for n in vd_root.find_children("*", "Node3D", true, false):
		var sc := n.get_script() as Script
		if sc != null and sc.resource_path.ends_with("dungeon_beam.gd"):
			var mb: int = n.get("max_bounces")
			var ml: float = n.get("max_length")
			n.set_script(load(GSDIR + "tomb_beam.gd"))
			n.set("max_bounces", mb)
			n.set("max_length", ml)
			beams += 1
	stats_d["beams"] = beams
	# факелы чуть приглушить — гробница темнее, а холодный свет воды заметнее
	for l in vd_root.find_children("*", "OmniLight3D", true, false):
		var o := l as OmniLight3D
		if o.light_color.r > 0.9 and o.light_color.b < 0.45:
			o.light_energy *= 0.88


func _tomb_zone(zone: String) -> void:
	vd_rng.seed = ("tomb_" + zone).hash()
	var built := _sn_built(zone)
	var e := 2.05 if built else 2.42
	for c: Vector2i in vd_cells:
		var cell: Dictionary = vd_cells[c]
		if cell["z"] != zone or String(cell["t"]) != "f":
			continue
		var y := _ly(cell["l"])
		var ch: float = cell["ch"]
		var base := _cc(c)
		var top := _ceil(c)
		var walls: Array[Vector2i] = []
		for d in VD_DIRS:
			if not _open(c + d):
				walls.append(d)
		# кости и черепа у основания стен (не в парадном входе)
		if zone != "gate" and not walls.is_empty() and vd_rng.randf() < (0.3 if zone in ["maze", "secret", "halls", "guard"] else 0.16):
			var d: Vector2i = walls[vd_rng.randi() % walls.size()]
			var w := _wd(d)
			var side := Vector3(absf(w.z), 0, absf(w.x))
			var p := base + w * (e - 0.45) + side * vd_rng.randf_range(-1.8, 1.8) + Vector3(0, y, 0)
			_bone_pile(p, atan2(-w.x, -w.z) + vd_rng.randf_range(-0.6, 0.6))
			stats_d["bones"] = int(stats_d["bones"]) + 1
		# паутина в верхних углах
		for i in walls.size():
			for j in range(i + 1, walls.size()):
				var a: Vector2i = walls[i]
				var b: Vector2i = walls[j]
				if a + b == Vector2i.ZERO or vd_rng.randf() > 0.4:
					continue
				var corner := base + _wd(a) * e + _wd(b) * e + Vector3(0, top - (0.8 if built else 0.05), 0)
				_cobweb(corner, _wd(a), _wd(b), vd_rng.randf_range(0.9, 1.7))
				stats_d["webs"] = int(stats_d["webs"]) + 1
		# цепи под высокими сводами
		if ch > 8.5 and vd_rng.randf() < 0.1:
			var p := base + Vector3(vd_rng.randf_range(-1.8, 1.8), top - 0.05, vd_rng.randf_range(-1.8, 1.8))
			var length := vd_rng.randf_range(2.0, minf(5.0, ch - 3.5))
			_hang_chain(p, p - Vector3(0, length, 0))
			stats_d["chains"] = int(stats_d["chains"]) + 1


## Кучка костей с черепом; p — на полу, yaw — куда смотрит череп.
func _bone_pile(p: Vector3, yaw: float) -> void:
	push(T(p + Vector3(0, 0.12, 0), yaw))
	push(Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3.ZERO))
	skull("bone", "dark")
	pop()
	pop()
	for k in vd_rng.randi_range(3, 6):
		var a := vd_rng.randf() * TAU
		var r := vd_rng.randf_range(0.2, 0.6)
		var c := p + Vector3(cos(a) * r, 0.035, sin(a) * r)
		var dir := Vector3(cos(a + vd_rng.randf_range(-1.2, 1.2)), 0, sin(a + vd_rng.randf_range(-1.2, 1.2)))
		var half := vd_rng.randf_range(0.14, 0.24)
		m("bone").cyl(c - dir * half, c + dir * half, 0.028, 0.024, 5)
		sphere("bone", c - dir * half, 0.042, 5, 3)
		sphere("bone", c + dir * half, 0.038, 5, 3)
	# рёбра
	if vd_rng.randf() < 0.5:
		var rc := p + Vector3(vd_rng.randf_range(-0.4, 0.4), 0.0, vd_rng.randf_range(-0.4, 0.4))
		var ry := vd_rng.randf() * TAU
		var fw := Vector3(cos(ry), 0, sin(ry))
		var sd := Vector3(-fw.z, 0, fw.x)
		m("bone").cyl(rc - fw * 0.25 + Vector3(0, 0.03, 0), rc + fw * 0.25 + Vector3(0, 0.03, 0), 0.025, 0.022, 5)
		for k in 4:
			var o := rc + fw * (-0.18 + k * 0.12)
			var pts := PackedVector3Array()
			for s in 7:
				var t := PI * s / 6.0
				pts.append(o + sd * cos(t) * 0.17 + Vector3(0, 0.03 + sin(t) * 0.12, 0))
			m("bone").tube(pts, 0.012, 4)


## Паутина в углу: c — угол у свода, a и b — направления к двум стенам.
func _cobweb(c: Vector3, a: Vector3, b: Vector3, s: float) -> void:
	var pa := c - b * s
	var pb := c - a * s
	var pc := c - Vector3(0, s * 1.1, 0)
	m("cobweb_veil").tri(pa, pb, pc)
	m("cobweb_veil").tri(pa, pc, pb)
	var hub := c.lerp((pa + pb + pc) / 3.0, 0.7)
	var rim := [pa, pa.lerp(pb, 0.5), pb, pb.lerp(pc, 0.5), pc, pc.lerp(pa, 0.5)]
	for q: Vector3 in rim:
		m("cobweb").tube(PackedVector3Array([hub, q]), 0.006, 3)
	for f: float in [0.3, 0.55, 0.8]:
		var pts := PackedVector3Array()
		for q: Vector3 in rim:
			pts.append(hub.lerp(q, f) + Vector3(0, -0.04 * f, 0))
		m("cobweb").tube(pts, 0.005, 3, true)


## Тяжёлая ржавая цепь со свода с оковой на конце.
func _hang_chain(a: Vector3, b: Vector3) -> void:
	var link := 0.17
	var dist := a.distance_to(b)
	var count := maxi(2, int(dist / (link * 0.78)))
	for i in count:
		var c := a.lerp(b, (i + 0.5) / count)
		var other := Vector3.RIGHT if i % 2 == 0 else Vector3.FORWARD
		var pts := PackedVector3Array()
		for k in 8:
			var t := TAU * k / 8
			pts.append(c + Vector3.DOWN * cos(t) * link * 0.55 + other * sin(t) * link * 0.32)
		m("iron").tube(pts, 0.02, 4, true)
	ring_tube("iron", b + Vector3(0, -0.2, 0), Vector3.RIGHT, Vector3.UP, 0.16, 0.035, 12, 5)
	m("iron").cyl(a + Vector3(0, 0.02, 0), a + Vector3(0, -0.06, 0), 0.14, 0.12, 8)

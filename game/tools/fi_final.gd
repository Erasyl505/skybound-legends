extends "res://game/tools/fi_base.gd"
## Зал Последней Битвы — ОДНА огромная круглая комната за Великими вратами.
## Центральная платформа с вращающимися кольцами, парящие обломки, цепи, колонны (их рушит таран босса),
## кристаллы, светящиеся каналы в полу, свет, меняющийся во второй фазе. Владыка Бездны поднимается из
## платформы во время облёта камерой. После победы в центре открывается путь назад на остров.

const ISLAND_WORLD := "res://game/First_Island_World.scn"
const R := 55.0
const H := 48.0
const PLAT_R := 16.0
const PLAT_H := 1.2

var stats_f := {}


func build_final() -> Node3D:
	world = Node3D.new()
	world.name = "FinalChamber"
	world.set_script(load(GSDIR + "final_chamber.gd"))
	_env()
	_runtime()
	_hall()
	_platform()
	_arena()
	_floaters()
	_exit()
	_player_node()
	flush_collision(world, "ChamberCollision")
	print("  final chamber: ", stats_f)
	return world


func _env() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.008, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.38, 0.6)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 1.0
	env.glow_bloom = 0.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.1, 0.06, 0.16)
	env.fog_density = 0.008
	env.ssao_enabled = true
	we.environment = env
	world.add_child(we)


func _runtime() -> void:
	var rt := Node3D.new()
	rt.name = "Runtime"
	rt.set_script(load(SDIR + "volcano_dungeon.gd"))
	rt.set("everywhere", true)
	rt.set("keep_lighting", true)
	rt.set("player_max_hp", 140.0)
	rt.set("player_damage", 26.0)
	rt.set("die_text", "Бездна отбросила вас назад… Соберитесь и попробуйте снова.")
	world.add_child(rt)
	var cps := _node(rt, "Checkpoints")
	_marker(cps, "Entrance", Vector3(0, 0.2, R - 8.0), 0.0)


# ---------------------------------------------------------------- зал

func _hall() -> void:
	var g := _node(world, "Hall")
	_wm(g, "Shell", func() -> void:
		# пол: тёмный камень, кольца плит, швы
		m("void_floor").cyl(Vector3(0, -1.0, 0), Vector3(0, 0, 0), R + 1.0, R + 1.0, 64)
		for ring in 5:
			ring_tube("bronze" if ring % 2 == 0 else "void_dim", Vector3(0, 0.02, 0), Vector3.RIGHT, Vector3(0, 0, 1), 22.0 + ring * 6.5, 0.08, 72, 4)
		for k in 24:
			var a := TAU * k / 24.0
			m("black").box(Vector3(cos(a) * 36.0, 0.015, sin(a) * 36.0), Vector3(32.0, 0.02, 0.08), Vector3(0, -a, 0))
		# стены: ступенчатый цоколь, высокие арки-ниши, купол
		m("stone_dark").loft([rg(0.0, R + 0.6), rg(2.2, R + 0.6), rg(2.2, R + 0.2), rg(30.0, R + 0.2), rg(34.0, R - 2.0), rg(40.0, R - 8.0),
			rg(44.0, R - 18.0), rg(H - 1.0, R - 32.0), rg(H, 0.0)], 64, {"two_sided": true})
		m("obsidian").loft([rg(0.0, R - 0.2), rg(1.6, R - 0.2), rg(1.6, R - 0.6), rg(2.0, R - 0.6)], 64, {"two_sided": true})
		for k in 16:
			var a := TAU * (k + 0.5) / 16.0
			var d := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-d.z, 0, d.x)
			var p := d * (R - 0.5)
			# полуколонна
			m("obsidian").box(p + Vector3(0, 15.0, 0), side * 2.2 + d * 1.6 + Vector3(0, 30.0, 0))
			m("bronze").box(p - d * 0.82 + Vector3(0, 15.0, 0), side * 0.25 + d * 0.05 + Vector3(0, 28.0, 0))
			# глиф и канал энергии
			glyph("void_dim", p - d * 0.85 + Vector3(0, 8.0, 0), side, Vector3.UP, 1.4)
			glyph("void_dim", p - d * 0.85 + Vector3(0, 20.0, 0), side, Vector3.UP, 1.1)
			# ребро купола
			var top := Vector3(0, H - 1.0, 0)
			taper("obsidian", PackedVector3Array([p + Vector3(0, 30.0, 0), d * (R - 5.0) + Vector3(0, 37.0, 0), d * (R - 15.0) + Vector3(0, 43.0, 0), d * 22.0 + Vector3(0, 46.5, 0), top]), 0.9, 0.4, 6)
		# окулюс с фиолетовым светом
		ring_tube("gold", Vector3(0, H - 2.0, 0), Vector3.RIGHT, Vector3(0, 0, 1), 8.0, 0.4, 48, 6)
		ring_tube("void_glow", Vector3(0, H - 2.3, 0), Vector3.RIGHT, Vector3(0, 0, 1), 6.5, 0.15, 48, 4)
		call("_sn_shaft", Vector3(0, H - 2.0, 0), Vector3(0, PLAT_H, 0), 5.5, 9.0, "shaft_blue")
		# кристаллы у стен
		rng.seed = 7700
		for k in 28:
			var a := rng.randf() * TAU
			var r := R - rng.randf_range(2.0, 4.0)
			var p := Vector3(cos(a) * r, 0, sin(a) * r)
			if p.z > R - 12.0 and absf(p.x) < 12.0:
				continue
			_crystals(p, rng.randf_range(0.8, 2.2), 7800 + k)
		# висящие цепи с купола
		for k in 10:
			var a := TAU * k / 10.0 + 0.2
			var top := Vector3(cos(a) * 30.0, 40.0, sin(a) * 30.0)
			big_chain(top, top + Vector3(cos(a + 0.6) * 4.0, -14.0 - (k % 3) * 4.0, sin(a + 0.6) * 4.0), 1.1, 0.16, 1.0, "iron")
		# обломки и кости павших у стен
		for k in 14:
			var a := rng.randf() * TAU
			var r := rng.randf_range(38.0, 50.0)
			draw_rock("stone_dark", Vector3(cos(a) * r, 0.3, sin(a) * r), rng.randf_range(0.6, 1.6), 0.6, 7900 + k, 7, 4)
	)
	# коллизия: пол и кольцо стены
	_wc(Vector3(0, -0.5, 0), Vector3(R * 2.4, 1.0, R * 2.4))
	for k in 48:
		var a := TAU * k / 48.0
		var d := Vector3(cos(a), 0, sin(a))
		_wc(d * (R + 0.4) + Vector3(0, 15.0, 0), Vector3(1.0, 30.0, TAU * R / 48.0 + 0.6), Basis(Vector3.UP, -a))
	for k in 16:
		var a := TAU * (k + 0.5) / 16.0
		var d := Vector3(cos(a), 0, sin(a))
		_wc(d * (R - 0.5) + Vector3(0, 15.0, 0), Vector3(1.6, 30.0, 2.2), Basis(Vector3.UP, -a))
	_entry_gate(g)
	# свет: фазовые лампы (меняют цвет во второй фазе) и подсветка кристаллов
	var pl := _node(world, "PhaseLights")
	for k in 8:
		var a := TAU * k / 8.0
		var l := _omni(pl, Vector3(cos(a) * 40.0, 10.0, sin(a) * 40.0), Color(0.6, 0.45, 1.0), 2.2, 26.0, 400.0)
		l.name = "Phase%d" % k
	var c0 := _omni(pl, Vector3(0, 20.0, 0), Color(0.75, 0.6, 1.0), 2.5, 50.0, 400.0)
	c0.name = "PhaseCenter"
	_motes(g, "VoidDust", Vector3(0, 14.0, 0), Vector3(45.0, 12.0, 45.0), Color(0.7, 0.5, 1.0, 0.6), 220, 0.12, 0.08, 10.0)
	stats_f["hall"] = true


func _crystals(p: Vector3, s: float, seed_value: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	for k in r.randi_range(4, 7):
		var a := r.randf() * TAU
		var tilt := r.randf_range(0.0, 0.5)
		var d := Vector3(cos(a) * sin(tilt), cos(tilt), sin(a) * sin(tilt))
		taper("void_glow" if k % 3 == 0 else "crystal_blue", PackedVector3Array([p - d * 0.1, p + d * r.randf_range(1.0, 2.6) * s]), r.randf_range(0.15, 0.3) * s, 0.01, 6)


func _entry_gate(g: Node3D) -> void:
	# закрытые Великие врата изнутри (через них игрок пришёл), перед ними — опускающаяся решётка
	var z := R - 0.8
	_mesh_node(g, "InnerGate", func() -> void:
		for sx: float in [-1.0, 1.0]:
			m("stone_dark").box(Vector3(sx * 4.0, 11.0, z), Vector3(7.9, 22.0, 1.2))
			m("iron").box(Vector3(sx * 4.0, 11.0, z - 0.65), Vector3(7.6, 0.5, 0.1))
			ring_tube("void_dim", Vector3(sx * 0.0, 10.0, z - 0.66), Vector3.RIGHT, Vector3.UP, 2.6, 0.06, 40, 4)
		m("obsidian").box(Vector3(0, 23.5, z), Vector3(20.0, 3.0, 2.0))
		for sx: float in [-1.0, 1.0]:
			m("obsidian").box(Vector3(sx * 9.4, 11.0, z), Vector3(2.4, 22.0, 2.0))
	)
	var gate := StaticBody3D.new()
	gate.name = "EntryPortcullis"
	gate.set_script(load(SDIR + "dungeon_door.gd"))
	gate.set("drop", -12.5)
	gate.set("duration", 1.8)
	gate.set("is_open", true)
	gate.position = Vector3(0, 0, R - 4.0)
	_mesh_node(gate, "Mesh", func() -> void:
		for k in 15:
			var x := -8.4 + k * 1.2
			m("iron").box(Vector3(x, 6.5, 0), Vector3(0.18, 13.0, 0.18))
			taper("iron", PackedVector3Array([Vector3(x, 0.0, 0), Vector3(x, -0.6, 0)]), 0.12, 0.01, 4)
		for k in 7:
			m("iron").box(Vector3(0, 0.8 + k * 1.9, 0), Vector3(17.4, 0.16, 0.24))
		m("void_dim").box(Vector3(0, 12.8, 0.15), Vector3(17.0, 0.1, 0.02))
	)
	_box_shape(gate, "Shape", Vector3(0, 6.5, 0), Vector3(17.6, 13.0, 0.8))
	# пока решётка поднята — она над проёмом, внутри стены
	gate.position.y = 0.0
	stats_f["entry_gate"] = gate
	# позже переносим в арену (в _arena), чтобы арена закрывала её в начале боя


# ---------------------------------------------------------------- центральная платформа

func _platform() -> void:
	_wm(world, "Platform", func() -> void:
		m("obsidian").loft([rg(0.0, PLAT_R + 3.2), rg(0.15, PLAT_R + 3.0), rg(PLAT_H, PLAT_R + 0.2), rg(PLAT_H, PLAT_R)], 64, {"cap_top": false})
		m("void_floor").cyl(Vector3(0, PLAT_H - 0.05, 0), Vector3(0, PLAT_H, 0), PLAT_R, PLAT_R, 64)
		ring_tube("gold", Vector3(0, PLAT_H + 0.02, 0), Vector3.RIGHT, Vector3(0, 0, 1), PLAT_R - 0.3, 0.12, 64, 4)
		ring_tube("void_glow", Vector3(0, PLAT_H + 0.03, 0), Vector3.RIGHT, Vector3(0, 0, 1), 4.2, 0.08, 40, 4)
		for k in 12:
			var a := TAU * k / 12.0
			glyph("void_dim", Vector3(cos(a) * (PLAT_R - 2.2), PLAT_H + 0.04, sin(a) * (PLAT_R - 2.2)), Vector3(-sin(a), 0, cos(a)), Vector3(cos(a), 0, sin(a)), 1.1)
		# печать в центре, откуда поднимается Владыка
		for k in 6:
			var a := TAU * k / 6.0
			m("void_glow").box(Vector3(cos(a) * 2.4, PLAT_H + 0.04, sin(a) * 2.4), Vector3(3.2, 0.02, 0.1), Vector3(0, -a + PI * 0.5, 0))
	)
	# коллизия платформы — пологий усечённый конус (можно зайти с любой стороны)
	var pts := PackedVector3Array()
	for k in 32:
		var a := TAU * k / 32.0
		pts.append(Vector3(cos(a) * (PLAT_R + 3.2), 0.0, sin(a) * (PLAT_R + 3.2)))
		pts.append(Vector3(cos(a) * PLAT_R, PLAT_H, sin(a) * PLAT_R))
	var cs := ConvexPolygonShape3D.new()
	cs.points = pts
	wshapes.append([Transform3D.IDENTITY, cs])
	# вращающиеся кольца над краем платформы
	var rings := _node(world, "Rings")
	for i in 3:
		var rr := PLAT_R + 1.5 + i * 3.0
		var ring := _node(rings, "Ring%d" % i)
		_mesh_node(ring, "Mesh", func() -> void:
			var y := 3.5 + i * 2.2
			ring_tube("bronze" if i != 1 else "silver", Vector3(0, y, 0), Vector3.RIGHT, Vector3(0, 0, 1), rr, 0.18, 96, 5)
			for k in 8 + i * 4:
				var a := TAU * k / (8 + i * 4)
				glyph("void_glow", Vector3(cos(a) * rr, y + 0.45, sin(a) * rr), Vector3(-sin(a), 0, cos(a)), Vector3.UP, 0.5)
		)
	# светящиеся каналы от стен к платформе (мерцают до боя, горят в бою)
	var ch := _node(world, "Channels")
	for k in 8:
		var a := TAU * k / 8.0 + PI / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		_mesh_node(ch, "Channel%d" % k, func() -> void:
			m("void_glow").box(d * 34.0 + Vector3(0, 0.03, 0), Vector3(0.22, 0.03, 30.0), Vector3(0, atan2(d.x, d.z), 0))
		)
	stats_f["platform"] = true


# ---------------------------------------------------------------- арена и Владыка Бездны

func _arena() -> void:
	var arena := _node(world, "Arena", SDIR + "dungeon_arena.gd")
	arena.set("boss_title", "Владыка Бездны")
	arena.set("intro_text", "Решётка опустилась. Платформа пробуждается… Из Бездны поднимается её Владыка!")
	arena.set("win_text", "Владыка Бездны повержен!")
	arena.set("intro_time", 7.0)
	var tr := Area3D.new()
	tr.name = "Trigger"
	tr.collision_layer = 0
	tr.collision_mask = 1
	tr.monitorable = false
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var cyl := CylinderShape3D.new()
	cyl.radius = 38.0
	cyl.height = 14.0
	cs.shape = cyl
	cs.position = Vector3(0, 7.0, 0)
	tr.add_child(cs)
	arena.add_child(tr)
	var gate := stats_f["entry_gate"] as Node3D
	stats_f.erase("entry_gate")
	arena.add_child(gate)
	var boss := _boss(arena)
	boss.position = Vector3(0, PLAT_H + 0.05, 0)
	var ca := Marker3D.new()
	ca.name = "CamA"
	ca.position = Vector3(26.0, 18.0, 30.0)
	arena.add_child(ca)
	var cb := Marker3D.new()
	cb.name = "CamB"
	cb.position = Vector3(0.0, 6.0, 16.0)
	arena.add_child(cb)
	var pillars := Node3D.new()
	pillars.name = "Pillars"
	arena.add_child(pillars)
	var whole := _shared("sn_pillar_whole", func() -> ArrayMesh: return call("_sn_mesh_pillar", false))
	var broken := _shared("sn_pillar_broken", func() -> ArrayMesh: return call("_sn_mesh_pillar", true))
	for k in 6:
		var a := TAU * k / 6.0 + PI / 6.0
		var p := StaticBody3D.new()
		p.name = "Pillar%d" % (k + 1)
		p.set_script(load(SDIR + "dungeon_pillar.gd"))
		p.position = Vector3(cos(a) * 27.0, 0, sin(a) * 27.0)
		pillars.add_child(p)
		var s := 1.35
		var w := _inst(p, "Whole", whole, Transform3D(Basis().scaled(Vector3.ONE * s), Vector3.ZERO))
		w.visible = true
		var b := Node3D.new()
		b.name = "Broken"
		b.visible = false
		p.add_child(b)
		_inst(b, "Mesh", broken, Transform3D(Basis().scaled(Vector3.ONE * s), Vector3.ZERO))
		var pc := CollisionShape3D.new()
		pc.name = "Shape"
		var cy := CylinderShape3D.new()
		cy.radius = 1.25 * s
		cy.height = 11.0 * s
		pc.shape = cy
		pc.position = Vector3(0, 5.5 * s, 0)
		p.add_child(pc)
		var st := CollisionShape3D.new()
		st.name = "Stump"
		var sb := BoxShape3D.new()
		sb.size = Vector3(2.8, 1.6, 2.8) * s
		st.shape = sb
		st.position = Vector3(0, 0.8 * s, 0)
		p.add_child(st)
		var l := OmniLight3D.new()
		l.name = "Glow"
		l.light_color = Color(0.6, 0.4, 1.0)
		l.light_energy = 1.2
		l.omni_range = 8.0
		l.position = Vector3(0, 13.0, 0)
		p.add_child(l)
	arena.add_child(_nav())
	var reward := Node3D.new()
	reward.name = "Reward"
	reward.set_script(load(GSDIR + "boss_reward.gd"))
	reward.set("boss_id", "void_lord")
	reward.set("flag", "final_boss_defeated")
	reward.position = Vector3(0, PLAT_H, 0)
	arena.add_child(reward)
	stats_f["arena"] = true


func _nav() -> NavigationRegion3D:
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.5
	var verts := PackedVector3Array()
	var n := 32
	verts.append(Vector3(0, PLAT_H + 0.05, 0))
	for ring: Array in [[PLAT_R, PLAT_H + 0.05], [PLAT_R + 3.2, 0.05], [45.0, 0.05]]:
		for k in n:
			var a := -TAU * k / n
			verts.append(Vector3(cos(a) * float(ring[0]), float(ring[1]), sin(a) * float(ring[0])))
	nm.vertices = verts
	for k in n:
		nm.add_polygon(PackedInt32Array([0, 1 + k, 1 + (k + 1) % n]))
	for r in 2:
		var o0 := 1 + r * n
		var o1 := 1 + (r + 1) * n
		for k in n:
			var k2 := (k + 1) % n
			nm.add_polygon(PackedInt32Array([o0 + k, o1 + k, o1 + k2, o0 + k2]))
	var reg := NavigationRegion3D.new()
	reg.name = "Navigation"
	reg.navigation_mesh = nm
	return reg


func _boss(parent: Node3D) -> CharacterBody3D:
	var e := CharacterBody3D.new()
	e.name = "Boss"
	e.set_script(load(SDIR + "dungeon_enemy.gd"))
	e.add_to_group("dungeon_enemy", true)
	e.add_to_group("enemies", true)
	e.set("kind", "boss")
	e.set("dormant", true)
	e.set("title", "Владыка Бездны")
	e.set("max_hp", 1400.0)
	e.set("damage", 24.0)
	e.set("speed", 4.6)
	e.set("attack_range", 5.0)
	e.set("aggro_range", 120.0)
	e.set("hit_reach", 6.0)
	e.set("rage_text", "Вторая фаза! Зал наливается багровым светом — Владыка Бездны ускорился!")
	e.set("stun_text", "Владыка врезался в колонну и оглушён! Бей по его сердцу!")
	var body := Node3D.new()
	body.name = "Body"
	e.add_child(body)
	_mesh_node(body, "Mesh", _draw_lord_body)
	var arm := Node3D.new()
	arm.name = "Arm"
	arm.position = Vector3(1.75, 4.6, 0.1)
	body.add_child(arm)
	_mesh_node(arm, "Mesh", _draw_lord_arm)
	var core := Node3D.new()
	core.name = "Core"
	body.add_child(core)
	_mesh_node(core, "Mesh", func() -> void:
		sphere("void_glow", Vector3(0, 3.9, 0.55), 0.38, 10, 6)
		for k in 6:
			var a := TAU * k / 6.0
			m("void_glow").box(Vector3(cos(a) * 0.62, 3.9 + sin(a) * 0.62, 0.6), Vector3(0.06, 0.5, 0.03), Vector3(0, 0, a))
		m("void_glow").box(Vector3(-0.2, 6.05, 0.48), Vector3(0.16, 0.06, 0.03))
		m("void_glow").box(Vector3(0.2, 6.05, 0.48), Vector3(0.16, 0.06, 0.03))
		ring_tube("void_glow", Vector3(0, 6.0, -0.9), Vector3.RIGHT, Vector3.UP, 1.6, 0.06, 40, 4)
	)
	var l := OmniLight3D.new()
	l.name = "Light"
	l.light_color = Color(0.7, 0.35, 1.0)
	l.light_energy = 3.5
	l.omni_range = 14.0
	l.position = Vector3(0, 4.0, 1.8)
	core.add_child(l)
	_motes(body, "Aura", Vector3(0, 3.0, 0), Vector3(1.4, 2.5, 1.0), Color(0.65, 0.35, 1.0, 0.8), 50, 0.14, 0.6, 2.5)
	var tele := Node3D.new()
	tele.name = "Telegraph"
	e.add_child(tele)
	_inst(tele, "Mesh", _shared("sn_telegraph", Callable(self, "_sn_mesh_telegraph")), Transform3D.IDENTITY)
	var shape := CapsuleShape3D.new()
	shape.radius = 1.6
	shape.height = 6.5
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	cs.shape = shape
	cs.position = Vector3(0, 3.25, 0)
	e.add_child(cs)
	var agent := NavigationAgent3D.new()
	agent.name = "Agent"
	agent.radius = 1.6
	agent.path_desired_distance = 1.6
	agent.target_desired_distance = 1.5
	e.add_child(agent)
	parent.add_child(e)
	return e


func _draw_lord_body() -> void:
	# высокая фигура в тёмных доспехах и рваной мантии, рога, нимб из рун за спиной
	var A := "obsidian"
	var C := "cloth_black"
	m(C).loft([rg(0.0, 1.5, 1.2), rg(1.2, 1.25, 1.0), rg(2.6, 1.0, 0.75), rg(3.2, 1.05, 0.7)], 12, {"cap_bottom": true, "two_sided": true})
	m("void_dim").loft([rg(0.02, 1.52, 1.22), rg(0.18, 1.5, 1.2)], 12)
	m(A).loft([rg(3.0, 1.0, 0.7), rg(3.8, 1.25, 0.8), rg(4.6, 1.45, 0.85), rg(5.0, 1.2, 0.75), rg(5.2, 0.5, 0.4)], 10, {"cap_top": true})
	m("gold").loft([rg(3.3, 1.08, 0.74), rg(3.4, 1.1, 0.75)], 10)
	for sx: float in [-1.0, 1.0]:
		sphere(A, Vector3(sx * 1.55, 4.85, 0), 0.62, 8, 5, 0.8)
		for k in 3:
			taper(A, PackedVector3Array([Vector3(sx * (1.3 + k * 0.25), 5.25, -0.15 + k * 0.1), Vector3(sx * (1.45 + k * 0.35), 6.0 - k * 0.15, -0.3)]), 0.12, 0.01, 4)
	# левая рука — раскрытая ладонь с шаром бездны
	m(A).cyl(Vector3(-1.6, 4.7, 0), Vector3(-1.9, 3.3, 0.5), 0.3, 0.25, 8)
	m(A).cyl(Vector3(-1.9, 3.3, 0.5), Vector3(-1.95, 2.4, 1.2), 0.24, 0.2, 8)
	sphere("void_glow", Vector3(-2.0, 2.35, 1.55), 0.32, 8, 5)
	# голова: шлем с длинными рогами
	m(A).cyl(Vector3(0, 5.2, 0), Vector3(0, 5.5, 0), 0.28, 0.28, 8)
	m(A).loft([rg(5.5, 0.4, 0.45), rg(5.9, 0.48, 0.52), rg(6.35, 0.42, 0.46), rg(6.6, 0.2, 0.25)], 10, {"cap_bottom": true, "cap_top": true})
	m("black").box(Vector3(0, 6.03, 0.42), Vector3(0.65, 0.14, 0.12))
	for sx: float in [-1.0, 1.0]:
		taper(A, PackedVector3Array([Vector3(sx * 0.35, 6.3, 0), Vector3(sx * 0.9, 6.9, -0.2), Vector3(sx * 1.2, 7.7, -0.6), Vector3(sx * 1.05, 8.4, -1.1)]), 0.17, 0.02, 6)
	# мантия-плащ
	var rows: Array = []
	for i in 7:
		var yy := 5.0 - i * 0.75
		var row := PackedVector3Array()
		for k in 8:
			var tt := float(k) / 7.0 - 0.5
			row.append(Vector3(tt * (2.6 + i * 0.25), yy, -0.8 - i * 0.18 - 0.15 * sin(k * 1.3 + i)))
		rows.append(row)
	m(C).sheet(rows, func(i: int, j: int) -> float: return -1.0 if i == 6 and j % 2 == 1 else 1.0)
	# нимб из обломков за спиной
	for k in 9:
		var a := TAU * k / 9.0
		draw_rock("stone_dark", Vector3(cos(a) * 1.8, 6.0 + sin(a) * 1.8, -1.0), 0.22, 0.9, 6100 + k, 6, 3)


func _draw_lord_arm() -> void:
	m("obsidian").cyl(Vector3(0, 0, 0), Vector3(0, -1.3, 0.2), 0.32, 0.26, 8)
	m("obsidian").box(Vector3(0, -1.5, 0.25), Vector3(0.55, 0.45, 0.55))
	# длинная коса-клинок
	m("iron").cyl(Vector3(0, 1.0, 0.35), Vector3(0, -4.4, 0.35), 0.08, 0.08, 6)
	m("gold").box(Vector3(0, -1.5, 0.35), Vector3(0.25, 0.25, 0.25))
	taper("obsidian", PackedVector3Array([Vector3(0, 1.0, 0.35), Vector3(0, 1.4, 1.2), Vector3(0, 1.1, 2.3), Vector3(0, 0.3, 2.9)]), 0.22, 0.02, 4)
	taper("void_glow", PackedVector3Array([Vector3(0, 0.95, 0.5), Vector3(0, 1.3, 1.25), Vector3(0, 1.0, 2.25)]), 0.06, 0.01, 4)
	sphere("void_glow", Vector3(0, -4.5, 0.35), 0.2, 6, 4)


# ---------------------------------------------------------------- парящие обломки и выход

func _floaters() -> void:
	var g := _node(world, "Floaters")
	rng.seed = 5150
	for k in 14:
		var a := TAU * k / 14.0 + rng.randf_range(-0.1, 0.1)
		var r := rng.randf_range(30.0, 46.0)
		var p := Vector3(cos(a) * r, rng.randf_range(12.0, 34.0), sin(a) * r)
		var f := _node(g, "Floater%02d" % k, "", p, rng.randf() * TAU)
		var s := rng.randf_range(1.2, 3.2)
		var sd := 5300 + k
		_mesh_node(f, "Mesh", func() -> void:
			draw_rock("rock_world", Vector3.ZERO, s, 0.8, sd, 8, 5)
			taper("rock_world", PackedVector3Array([Vector3(0, -s * 0.5, 0), Vector3(0, -s * 1.8, 0)]), s * 0.6, 0.05, 6)
			m("void_dim").box(Vector3(0, -s * 0.2, s * 0.85), Vector3(s * 0.6, 0.05, 0.05))
		)
	stats_f["floaters"] = 14


func _exit() -> void:
	# путь назад: портал в центре (появляется после победы) и проход за спиной (через врата)
	var fx := _node(world, "ExitFX", "", Vector3(0, PLAT_H, 0))
	_mesh_node(fx, "Mesh", func() -> void:
		ring_tube("light_veil", Vector3(0, 2.6, 0), Vector3.RIGHT, Vector3.UP, 2.5, 0.12, 40, 5)
		m("light_veil").cyl(Vector3(0, 0.05, 0), Vector3(0, 0.1, 0), 3.0, 3.0, 32)
		call("_sn_shaft", Vector3(0, 30.0, 0), Vector3(0, 0.1, 0), 2.0, 3.0, "shaft")
	)
	_motes(fx, "Light", Vector3(0, 2.5, 0), Vector3(2.0, 2.5, 2.0), Color(1.0, 0.95, 0.8, 0.8), 50, 0.12, 0.5, 3.0)
	_omni(fx, Vector3(0, 3.0, 0), Color(1.0, 0.92, 0.75), 3.0, 14.0, 400.0)
	var p := Area3D.new()
	p.name = "ExitPortal"
	p.set_script(load(GSDIR + "scene_portal.gd"))
	p.set("target_scene", ISLAND_WORLD)
	p.set("target_spawn", "FinalGate_Return")
	p.set("travel_text", "Свет уносит вас обратно на Первый остров…")
	p.set("enabled", false)
	p.collision_layer = 0
	p.collision_mask = 1
	p.position = Vector3(0, PLAT_H + 1.5, 0)
	_box_shape(p, "Shape", Vector3.ZERO, Vector3(3.0, 3.0, 3.0))
	world.add_child(p)
	var back := Area3D.new()
	back.name = "BackPortal"
	back.set_script(load(GSDIR + "scene_portal.gd"))
	back.set("target_scene", ISLAND_WORLD)
	back.set("target_spawn", "FinalGate_Return")
	back.set("travel_text", "Вы возвращаетесь к Великим вратам…")
	back.collision_layer = 0
	back.collision_mask = 1
	back.position = Vector3(0, 3.0, R - 1.8)
	_box_shape(back, "Shape", Vector3.ZERO, Vector3(14.0, 6.0, 1.2))
	world.add_child(back)
	_marker(world, "FromGate", Vector3(0, 0.1, R - 8.0), 0.0)


func _player_node() -> void:
	_hero_player(world, Vector3(0, 0.2, R - 8.0))

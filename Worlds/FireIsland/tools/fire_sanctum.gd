extends "res://Worlds/FireIsland/tools/fire_dungeon.gd"
## Огненный остров: данж под вулканом полностью перестроен в Древнее Святилище.
## Остров, вулкан, врата и тоннель — как были; генератор оболочки (пол, стены, своды, лестницы, мосты, двери)
## и механики (рычаги, сундуки, потайные стены, контрольные точки, лава) взяты из fire_dungeon.gd.
## Путь игрока:
##  1. Древние врата: преддверие, парадная лестница, Зал Пробуждения (статуи, надписи, тишина).
##  2. Забытые залы: кладовая, караульная (первые скелеты), зал сломанного моста, комната исследователя (по желанию).
##  3. Испытание рун: четыре рунные колонны, подсказки на стенах, рычаг сброса.
##  4. Зал стражей: двери захлопываются, четыре каменных стража оживают; победа открывает путь.
##  5. Зал древнего механизма: нажимные плиты, зеркала с лучом света, спрятанный источник энергии.
##  6. Лабиринт Корней: двор разбитого круга, коридор корней, кристальный зал, источник, зал павшего стража,
##     пропасть с мостом, срезка, запертая с другой стороны, два тайника (сокровищница и святыня).
##  7. Последний коридор: статуи воинов, знамёна, оружие; комната подготовки.
##  8. Арена: круглый зал, колонны (часть рушится), облёт камерой, Страж Святилища.

const SN_ARENA := Vector2i(29, 33)

var sn_seen: Dictionary = {}


# ---------------------------------------------------------------- материалы святилища

func _sn_mats() -> void:
	var t := textures
	var add := {
		"marble": Materials._m(Color(0.84, 0.8, 0.74), t["stone"], t["stone_n"], 0.6),
		"moss": Materials._m(Color(0.2, 0.3, 0.13), null, null, 1.0),
		"ivy": Materials._m(Color(0.17, 0.29, 0.11), null, null, 0.9),
		"root": Materials._m(Color(0.3, 0.21, 0.14), t["grain"], t["grain_n"], 0.95),
		"magic_blue": Materials._m(Color(0.45, 0.72, 1.0), null, null, 0.3, 0.0, Color(0.3, 0.6, 1.0), 3.2),
		"crystal_blue": Materials._m(Color(0.32, 0.55, 1.0), null, null, 0.1, 0.0, Color(0.25, 0.5, 1.0), 2.2),
		"mirror_glass": Materials._m(Color(0.75, 0.82, 0.9), null, null, 0.05, 1.0),
	}
	(add["ivy"] as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	var shaft := StandardMaterial3D.new()
	shaft.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shaft.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shaft.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shaft.cull_mode = BaseMaterial3D.CULL_DISABLED
	shaft.albedo_color = Color(1.0, 0.86, 0.62, 0.035)
	shaft.disable_receive_shadows = true
	add["shaft"] = shaft
	var shaft_b := shaft.duplicate() as StandardMaterial3D
	shaft_b.albedo_color = Color(0.55, 0.75, 1.0, 0.04)
	add["shaft_blue"] = shaft_b
	for k: String in add:
		(add[k] as Material).resource_name = k
		mats[k] = add[k]


# ---------------------------------------------------------------- проём в склоне под тоннель врат

## Склон вулкана заходил прямо в тоннель за вратами и закрывал вход скалой.
## Вырезаем в рельефе проём (x −10…10, z −228…−250): его стены и свод — скальные блоки врат.
func w_terrain() -> void:
	for j in range(int((-230.0 + HALF) / CELL), int((-248.0 + HALF) / CELL) - 1, -1):
		for i in range(int((-8.0 + HALF) / CELL), int((8.0 + HALF) / CELL) + 1):
			inside[vi(i, j)] = 0
	super.w_terrain()


# ---------------------------------------------------------------- план святилища

func _vd_layout() -> void:
	_sn_mats()
	# 1. Древние врата: продолжение тоннеля, парадная лестница, Зал Пробуждения.
	for c in range(26, 29):
		_vc(Vector2i(c, -1), "void", 19, 20.8, "gate", true)
	_vroom(26, 0, 3, 3, 19, 20.8, "gate")
	for c in range(26, 29):
		_vstairs(Vector2i(c, 3), Vector2i(0, 1), 19, 15, 14.0, "gate")
	_vroom(24, 7, 7, 4, 15, 12.0, "gate")
	# 2. Забытые залы.
	_vline(Vector2i(23, 9), Vector2i(22, 9), 15, VD_CORR, "halls")
	_vroom(17, 7, 5, 4, 15, 7.5, "halls")
	_vc(Vector2i(19, 11), "f", 15, VD_CORR, "halls")
	_vroom(16, 12, 6, 4, 15, 9.0, "halls")
	_vc(Vector2i(15, 14), "f", 15, VD_CORR, "halls")
	_vroom(8, 11, 7, 6, 15, 14.0, "halls")
	for r in range(11, 17):
		for c in range(9, 14):
			_vt(Vector2i(c, r), "lava")
	for c in range(9, 14):
		_vt(Vector2i(c, 14), "br")
	_vline(Vector2i(31, 8), Vector2i(32, 8), 15, 6.0, "halls")
	_vroom(33, 7, 3, 3, 15, 6.5, "halls")
	# 3. Испытание рун.
	_vstairs(Vector2i(8, 17), Vector2i(0, 1), 15, 13, 9.0, "trial")
	_vroom(5, 19, 7, 5, 13, 10.0, "trial")
	# 4. Зал стражей.
	_vline(Vector2i(12, 21), Vector2i(13, 21), 13, VD_CORR, "guard")
	_vroom(14, 18, 7, 7, 13, 12.0, "guard")
	# 5. Зал древнего механизма и тайная комната источника.
	_vline(Vector2i(21, 21), Vector2i(22, 21), 13, VD_CORR, "mech")
	_vroom(23, 18, 9, 7, 13, 12.0, "mech")
	_vc(Vector2i(27, 25), "f", 13, 6.0, "secret")
	_vroom(26, 26, 3, 2, 13, 6.5, "secret")
	_vline(Vector2i(32, 22), Vector2i(33, 22), 13, VD_CORR, "mech")
	_vstairs(Vector2i(34, 22), Vector2i(1, 0), 13, 9, 9.0, "maze")
	# 6. Лабиринт Корней (уровень 9).
	var L := 9
	_vline(Vector2i(38, 22), Vector2i(40, 22), L, VD_CORR, "maze")
	_vroom(41, 21, 3, 3, L, 10.0, "maze")
	_vline(Vector2i(39, 21), Vector2i(39, 19), L, VD_CORR, "maze")
	_vc(Vector2i(38, 19), "f", L, 6.0, "secret")
	_vroom(36, 18, 2, 2, L, 6.5, "secret")
	_vline(Vector2i(42, 20), Vector2i(42, 17), L, VD_CORR, "maze")
	_vline(Vector2i(41, 17), Vector2i(39, 17), L, VD_CORR, "maze")
	_vline(Vector2i(43, 17), Vector2i(44, 17), L, VD_CORR, "maze")
	_vroom(45, 15, 3, 3, L, 10.0, "maze")
	_vc(Vector2i(48, 16), "f", L, 6.0, "secret")
	_vroom(49, 15, 2, 3, L, 7.0, "secret")
	_vc(Vector2i(44, 22), "f", L, VD_CORR, "maze")
	_vroom(45, 20, 5, 5, L, 12.0, "maze")
	for r in range(20, 25):
		for c in range(46, 49):
			_vt(Vector2i(c, r), "lava")
	for c in range(46, 49):
		_vt(Vector2i(c, 22), "br")
	_vline(Vector2i(49, 25), Vector2i(49, 27), L, VD_CORR, "maze")
	_vc(Vector2i(48, 27), "f", L, VD_CORR, "maze")
	_vroom(45, 26, 3, 3, L, 10.0, "maze")
	_vc(Vector2i(44, 27), "f", L, VD_CORR, "maze")
	_vline(Vector2i(43, 27), Vector2i(43, 24), L, VD_CORR, "maze")
	_vline(Vector2i(41, 24), Vector2i(41, 25), L, VD_CORR, "maze")
	_vroom(39, 26, 3, 3, L, 8.0, "maze")
	# 7. Последний коридор и комната подготовки.
	_vc(Vector2i(46, 29), "f", L, VD_CORR, "final")
	_vstairs(Vector2i(46, 30), Vector2i(0, 1), L, 6, 9.0, "final")
	_vroom(43, 33, 5, 2, 6, 8.0, "final")
	var nx := _vstairs(Vector2i(42, 34), Vector2i(-1, 0), 6, 3, 11.0, "final")
	_vline(nx, Vector2i(34, 34), 3, 11.0, "final")
	# 8. Арена и сокровищница.
	var ac := Vector2(SN_ARENA)
	for r in range(27, 40):
		for c in range(22, 37):
			if Vector2(c, r).distance_squared_to(ac) <= 24.5:
				_vc(Vector2i(c, r), "f", 3, 24.0, "arena", true)
	_vc(Vector2i(24, 33), "f", 3, 8.0, "treasury")
	_vroom(21, 32, 3, 3, 3, 8.0, "treasury")


func _vd_mats(z: String) -> Array:
	match z:
		"gate", "trial", "final":
			return ["marble", "stone", "rock_world"]
		"arena":
			return ["marble", "stone_dark", "rock_world"]
		"guard", "mech":
			return ["stone_dark", "slate", "rock_world"]
		"halls", "secret", "treasury":
			return ["stone_dark", "stone", "rock_world"]
		"maze":
			return ["stone", "stone", "rock_world"]
	return ["rock_world", "rock_world", "rock_world"]


# ---------------------------------------------------------------- проверка плана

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
	var walk := 0
	var lost: Array = []
	for c: Vector2i in vd_cells:
		var t := _t(c)
		if t == "lava" or t == "void":
			continue
		walk += 1
		if not sn_seen.has(c):
			lost.append(c)
	print("  sanctum: cells=", vd_cells.size(), " walkable=", walk, " unreachable=", lost, " arena_steps=", sn_seen.get(SN_ARENA, -1))
	var worst := 1e9
	var worst_c := Vector2i.ZERO
	var worst_r := 1e9
	var bad: Array = []
	for c: Vector2i in vd_cells:
		if _t(c) == "void":
			continue
		var top := _ceil(c) + 2.0
		var p := _cc(c)
		for o: Vector2 in [Vector2(-3, -3), Vector2(3, -3), Vector2(-3, 3), Vector2(3, 3), Vector2.ZERO]:
			var h := height_at(p.x + o.x, p.z + o.y)
			if h - top < worst:
				worst = h - top
				worst_c = c
		var rk := 1e9
		for o2: Vector2 in [Vector2(-3, -3), Vector2(3, -3), Vector2(-3, 3), Vector2(3, 3), Vector2.ZERO]:
			rk = minf(rk, height_at(p.x + o2.x, p.z + o2.y) - top)
		var mg := island_r(atan2(p.z, p.x)) * 0.95 - Vector2(p.x, p.z).length()
		if rk < 8.0 or mg < 8.0:
			bad.append("%s z=%s rock=%.1f edge=%.1f" % [c, vd_cells[c]["z"], rk, mg])
		var a := atan2(p.z, p.x)
		worst_r = minf(worst_r, island_r(a) * 0.95 - Vector2(p.x, p.z).length())
	print("  sanctum tight cells: ", bad)
	print("  sanctum rock above (min m): ", worst, " at ", worst_c, "  edge margin (m): ", worst_r)
	var img := Image.create(56 * 8, 44 * 8, false, Image.FORMAT_RGB8)
	img.fill(Color(0.08, 0.06, 0.06))
	for c: Vector2i in vd_cells:
		var col := Color(0.55, 0.5, 0.45)
		match _t(c):
			"lava":
				col = Color(1.0, 0.35, 0.05)
			"br":
				col = Color(0.75, 0.6, 0.4)
			"s":
				col = Color(0.35, 0.65, 0.9)
			"void":
				col = Color(0.3, 0.3, 0.3)
		if vd_cells[c]["z"] == "secret":
			col = Color(0.9, 0.8, 0.2)
		var lv := float(vd_cells[c]["l"]) / 19.0
		col = col.lerp(Color.WHITE, lv * 0.25) if _t(c) == "f" else col
		if _t(c) != "lava" and not sn_seen.has(c) and _t(c) != "void":
			col = Color(1, 0, 1)
		img.fill_rect(Rect2i(c.x * 8 + 1, (c.y + 1) * 8 + 1, 7, 7), col)
	img.save_png(OS.get_user_data_dir() + "/volcano_dungeon_map.png")


# ---------------------------------------------------------------- навигация (для врагов)

## Сетка навигации из проходимых клеток: пол — квадрат, лестница — наклонный квадрат.
func _sn_nav() -> void:
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.5
	nm.agent_height = 2.0
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	var verts := PackedVector3Array()
	var ids := {}
	var polys: Array[PackedInt32Array] = []
	for c: Vector2i in vd_cells:
		var t := _t(c)
		if t != "f" and t != "s":
			continue
		var x0 := VD_X0 + VD_CELL * c.x
		var x1 := x0 + VD_CELL
		var z0 := VD_Z0 - VD_CELL * (c.y + 1)
		var z1 := VD_Z0 - VD_CELL * c.y
		var y := _ly(vd_cells[c]["l"])
		var corners := [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]
		if t == "s":
			var u: Vector2i = vd_cells[c]["u"]
			var w := _wd(u)
			for i in 4:
				var p: Vector3 = corners[i]
				var rel := (p - Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5)).dot(w)
				if rel > 0.0:
					p.y += VD_STEP
				corners[i] = p
		var poly := PackedInt32Array()
		for p: Vector3 in corners:
			var key := "%.2f|%.2f|%.2f" % [p.x, p.y, p.z]
			if not ids.has(key):
				ids[key] = verts.size()
				verts.append(p)
			poly.append(ids[key])
		polys.append(poly)
	nm.vertices = verts
	for p in polys:
		nm.add_polygon(p)
	var region := NavigationRegion3D.new()
	region.name = "Navigation"
	region.navigation_mesh = nm
	vd_root.add_child(region)
	stats["nav_polys"] = polys.size()


# ---------------------------------------------------------------- общий декор зон

func _sn_built(zone: String) -> bool:
	return zone in ["gate", "trial", "final", "arena", "guard", "mech", "treasury"]


func _vd_draw_decor(zone: String) -> void:
	vd_rng.seed = zone.hash()
	var built := _sn_built(zone)
	var trim := "marble" if zone in ["gate", "trial", "final", "arena"] else "stone_dark"
	var glow := "magic_blue" if zone in ["trial", "mech", "arena"] else "rune_glow"
	for c: Vector2i in vd_cells:
		var cell: Dictionary = vd_cells[c]
		if cell["z"] != zone or cell["t"] == "void":
			continue
		var t: String = cell["t"]
		var y := _ly(cell["l"])
		var ch: float = cell["ch"]
		var base := _cc(c)
		var top := _ceil(c)
		var room := ch > 8.5
		# пол: мох и обломки в старых залах, сетка швов в парадных
		if t == "f":
			if zone == "maze" and vd_rng.randf() < 0.55:
				for k in vd_rng.randi_range(1, 3):
					var p := base + Vector3(vd_rng.randf_range(-2.4, 2.4), y + 0.02, vd_rng.randf_range(-2.4, 2.4))
					m("moss").box(p, Vector3(vd_rng.randf_range(0.6, 1.8), 0.04, vd_rng.randf_range(0.5, 1.4)), Vector3(0, vd_rng.randf() * PI, 0))
			if zone in ["halls", "maze", "secret"] and vd_rng.randf() < 0.3:
				for k in vd_rng.randi_range(1, 3):
					var p := base + Vector3(vd_rng.randf_range(-2.3, 2.3), y + 0.05, vd_rng.randf_range(-2.3, 2.3))
					draw_rock("stone", p, vd_rng.randf_range(0.15, 0.4), 0.6, c.x * 31 + c.y * 7 + k, 6, 3)
			if built:
				for s: float in [-1.0, 1.0]:
					m("dark").box(base + Vector3(s * 3.0, y + 0.012, 0), Vector3(0.06, 0.02, 6.0))
					m("dark").box(base + Vector3(0, y + 0.012, s * 3.0), Vector3(6.0, 0.02, 0.06))
				if vd_rng.randf() < 0.15:
					var p := base + Vector3(vd_rng.randf_range(-2.0, 2.0), y + 0.015, vd_rng.randf_range(-2.0, 2.0))
					m("dark").box(p, Vector3(0.04, 0.02, vd_rng.randf_range(0.8, 2.2)), Vector3(0, vd_rng.randf() * PI, 0))
			# рёбра свода в парадных залах
			if built and room and c.x % 2 == 0:
				m(trim).box(base + Vector3(0, top - 0.35, 0), Vector3(0.9, 0.7, 6.4))
		for d in VD_DIRS:
			if _open(c + d):
				continue
			var w := _wd(d)
			var side := Vector3(absf(w.z), 0, absf(w.x))
			var wy := y + (VD_STEP * 0.5 if t == "s" else 0.0)
			if t == "lava" or t == "br":
				if vd_rng.randf() < 0.6:
					var r := vd_rng.randf_range(1.1, 2.0)
					draw_rock("rock_world", base + w * (3.2 + r * 0.35) + side * vd_rng.randf_range(-2.0, 2.0) + Vector3(0, y + vd_rng.randf_range(-2.0, ch * 0.6), 0), r, vd_rng.randf_range(0.8, 1.5), c.x * 97 + c.y * 13 + d.x * 5 + d.y, 7, 4)
				continue
			if built:
				# плинтус и карниз
				m(trim).box(base + w * 2.3 + Vector3(0, wy + 0.3, 0), side * 6.0 + w.abs() * 0.4 + Vector3(0, 0.6, 0))
				m(trim).box(base + w * 2.3 + Vector3(0, top - 0.5, 0), side * 6.0 + w.abs() * 0.4 + Vector3(0, 0.5, 0))
				if room and t == "f" and (c.x + c.y) % 2 == 0:
					var pc := base + w * 2.2 + side * 3.0
					m(trim).box(pc + Vector3(0, wy + ch * 0.5, 0), side * 1.1 + w.abs() * 0.7 + Vector3(0, ch, 0), Vector3.ZERO, 0.92)
					m(trim).box(pc + Vector3(0, wy + 0.5, 0), side * 1.5 + w.abs() * 1.0 + Vector3(0, 1.0, 0))
					m(trim).box(pc + Vector3(0, top - 1.1, 0), side * 1.5 + w.abs() * 1.0 + Vector3(0, 0.7, 0))
				if vd_rng.randf() < 0.22 and t == "f":
					var g := base + w * 2.47 + side * vd_rng.randf_range(-1.6, 1.6) + Vector3(0, wy + vd_rng.randf_range(2.2, minf(4.5, ch - 1.5)), 0)
					glyph(glow, g, Vector3.UP.cross(-w).normalized(), Vector3.UP, 0.8)
			else:
				# трещины и наплывы старого камня
				if vd_rng.randf() < 0.3:
					var p := base + w * 2.48 + side * vd_rng.randf_range(-2.0, 2.0) + Vector3(0, wy + vd_rng.randf_range(0.5, ch - 1.0), 0)
					m("dark").box(p, side * 0.05 + w.abs() * 0.03 + Vector3(0, vd_rng.randf_range(0.6, 1.8), 0), w.abs() * vd_rng.randf_range(-0.6, 0.6))
				if zone == "maze":
					# плющ свисает со свода, мох у основания стен
					if vd_rng.randf() < 0.55:
						for k in vd_rng.randi_range(2, 5):
							var length := vd_rng.randf_range(1.0, minf(4.5, ch - 0.5))
							var p := base + w * 2.46 + side * vd_rng.randf_range(-2.6, 2.6) + Vector3(0, top - length * 0.5, 0)
							m("ivy").box(p, side * vd_rng.randf_range(0.25, 0.6) + w.abs() * 0.03 + Vector3(0, length, 0))
					m("moss").box(base + w * 2.42 + Vector3(0, wy + 0.18, 0), side * vd_rng.randf_range(2.0, 5.5) + w.abs() * 0.18 + Vector3(0, 0.36, 0))
				elif vd_rng.randf() < 0.25:
					draw_rock("rock_world", base + w * (3.0 + 0.4) + side * vd_rng.randf_range(-2.0, 2.0) + Vector3(0, wy + vd_rng.randf_range(0.4, ch * 0.6), 0), vd_rng.randf_range(0.9, 1.4), 1.0, c.x * 41 + c.y * 3 + d.y, 6, 4)


# ---------------------------------------------------------------- свет

func _vd_lights() -> void:
	var g := _group(vd_root, "Lights")
	var sconce := _shared("vd_sconce", _vd_mesh_sconce)
	var brazier := _shared("brazier", mesh_brazier)
	vd_rng.seed = 909
	var fires := 0
	var keys := vd_cells.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for c: Vector2i in keys:
		var cell: Dictionary = vd_cells[c]
		var t: String = cell["t"]
		var zone: String = cell["z"]
		if t == "void" or zone == "arena" or zone == "treasury":
			continue
		var y := _ly(cell["l"])
		var ch: float = cell["ch"]
		var base := _cc(c)
		if t == "lava" or t == "br":
			if (c.x + c.y * 2) % 3 == 0:
				_light(g, base + Vector3(0, y - 1.0, 0), Color(1.0, 0.36, 0.07), 3.0, 14.0, 0.12)
			continue
		if ch > 8.5 and t == "f" and c.x % 3 == 0 and c.y % 3 == 0:
			var cold := zone in ["trial", "mech", "maze"]
			_light(g, base + Vector3(0, y + minf(ch - 2.0, 9.0), 0), Color(0.55, 0.7, 1.0) if cold else Color(1.0, 0.62, 0.35), 1.6, 18.0, 0.0 if cold else 0.05)
		var walls: Array[Vector2i] = []
		for d in VD_DIRS:
			if not _open(c + d):
				walls.append(d)
		if walls.is_empty() or t == "s":
			continue
		var h := (c.x * 73856093) ^ (c.y * 19349663)
		var dw: Vector2i = walls[absi(h) % walls.size()]
		var w := _wd(dw)
		var inward := -w
		var yaw := atan2(inward.x, inward.z)
		if zone == "secret":
			if absi(h) % 2 == 0:
				_light(g, base + Vector3(0, y + 3.0, 0), Color(1.0, 0.7, 0.4), 1.0, 9.0, 0.08)
			continue
		if ch <= 10.5 and absi(h) % 3 == 0 and fires < 120:
			var p := base + w * 2.5 + Vector3(0, y + 3.4, 0)
			_place(g, sconce, p, yaw)
			_fire(g, p + inward * 0.62 + Vector3(0, 0.35, 0), 0.75, false, 3.4, 15.0)
			fires += 1
		elif ch > 10.5 and absi(h) % 4 == 0 and fires < 120:
			var p := base + w * 1.6 + Vector3(0, y, 0)
			_place(g, brazier, p, yaw, 1.3, Vector3(1.0, 1.6, 1.0), 0.8)
			_fire(g, p + Vector3(0, 1.75, 0), 1.3, true, 3.4, 18.0)
			fires += 1
	stats["dungeon_fires"] = fires


## Светящийся луч света из трещины в своде (полупрозрачный конус-призма).
func _sn_shaft(top: Vector3, bottom: Vector3, r0: float, r1: float, mat: String = "shaft") -> void:
	m(mat).cyl(bottom, top, r1, r0, 10, false)


# ---------------------------------------------------------------- модели: враги

func _sn_mesh_skel_body() -> ArrayMesh:
	var B := "bone"
	for sx: float in [-1.0, 1.0]:
		m(B).cyl(Vector3(sx * 0.14, 0.06, 0.0), Vector3(sx * 0.13, 0.5, 0.02), 0.06, 0.05, 6)
		sphere(B, Vector3(sx * 0.13, 0.5, 0.02), 0.07, 6, 4)
		m(B).cyl(Vector3(sx * 0.13, 0.5, 0.02), Vector3(sx * 0.12, 0.95, 0.0), 0.065, 0.06, 6)
		m(B).box(Vector3(sx * 0.14, 0.04, 0.07), Vector3(0.12, 0.06, 0.26))
	m(B).box(Vector3(0, 1.0, 0), Vector3(0.42, 0.16, 0.2))
	m(B).cyl(Vector3(0, 1.0, -0.03), Vector3(0, 1.58, -0.04), 0.045, 0.045, 6)
	for k in 5:
		ring_tube(B, Vector3(0, 1.22 + k * 0.075, 0.02), Vector3.RIGHT, Vector3(0, 0, 1), 0.19 - absf(k - 2) * 0.015, 0.022, 10, 4)
	m(B).box(Vector3(0, 1.6, 0), Vector3(0.52, 0.08, 0.14))
	m(B).cyl(Vector3(0, 1.62, 0), Vector3(0, 1.7, 0.01), 0.04, 0.04, 6)
	sphere(B, Vector3(0, 1.8, 0.02), 0.14, 8, 5)
	m(B).box(Vector3(0, 1.7, 0.08), Vector3(0.16, 0.06, 0.1))
	for sx: float in [-1.0, 1.0]:
		m("ember").box(Vector3(sx * 0.055, 1.81, 0.14), Vector3(0.05, 0.035, 0.02))
	m("iron").loft([rg(1.84, 0.17, 0.18, 0, 0.02), rg(1.93, 0.16, 0.17, 0, 0.02), rg(2.0, 0.0, 0.0, 0, 0.02)], 8, {"cap_bottom": false})
	# левая рука со щитом
	m(B).cyl(Vector3(-0.27, 1.58, 0), Vector3(-0.32, 1.25, 0.12), 0.04, 0.035, 6)
	m(B).cyl(Vector3(-0.32, 1.25, 0.12), Vector3(-0.3, 1.1, 0.3), 0.035, 0.03, 6)
	m("wood").cyl(Vector3(-0.32, 1.15, 0.33), Vector3(-0.32, 1.15, 0.38), 0.32, 0.32, 10)
	m("iron").cyl(Vector3(-0.32, 1.15, 0.38), Vector3(-0.32, 1.15, 0.41), 0.1, 0.06, 8)
	ring_tube("iron", Vector3(-0.32, 1.15, 0.36), Vector3.RIGHT, Vector3.UP, 0.32, 0.025, 14, 4)
	return finish("sn_skel_body")


func _sn_mesh_skel_arm() -> ArrayMesh:
	m("bone").cyl(Vector3(0, 0, 0), Vector3(0, -0.3, 0.04), 0.04, 0.035, 6)
	m("bone").cyl(Vector3(0, -0.3, 0.04), Vector3(0, -0.55, 0.08), 0.035, 0.03, 6)
	m("iron").box(Vector3(0, -0.6, 0.08), Vector3(0.24, 0.05, 0.06))
	m("steel").box(Vector3(0, -1.05, 0.08), Vector3(0.07, 0.85, 0.02))
	m("leather").cyl(Vector3(0, -0.5, 0.08), Vector3(0, -0.6, 0.08), 0.03, 0.03, 6)
	return finish("sn_skel_arm")


func _sn_mesh_guard_body() -> ArrayMesh:
	var S := "stone_dark"
	var A := "obsidian"
	for sx: float in [-1.0, 1.0]:
		m(S).box(Vector3(sx * 0.38, 0.55, 0), Vector3(0.48, 1.1, 0.55), Vector3(0, 0, sx * 0.04))
		m(A).box(Vector3(sx * 0.38, 0.15, 0.08), Vector3(0.6, 0.3, 0.8))
	m(S).box(Vector3(0, 1.25, 0), Vector3(1.1, 0.5, 0.7))
	m(S).box(Vector3(0, 1.85, 0), Vector3(1.35, 0.9, 0.85), Vector3.ZERO, 0.9)
	m(A).box(Vector3(0, 1.95, 0.42), Vector3(1.0, 0.7, 0.08))
	for sx: float in [-1.0, 1.0]:
		m(A).box(Vector3(sx * 0.8, 2.25, 0), Vector3(0.6, 0.35, 0.8))
	m(S).box(Vector3(-0.85, 1.6, 0.1), Vector3(0.35, 1.1, 0.4))
	m(A).box(Vector3(-0.85, 1.05, 0.2), Vector3(0.45, 0.3, 0.5))
	m(S).box(Vector3(0, 2.6, 0.02), Vector3(0.55, 0.55, 0.55))
	m(A).box(Vector3(0, 2.75, 0.02), Vector3(0.65, 0.2, 0.65))
	m("dark").box(Vector3(0, 2.6, 0.29), Vector3(0.42, 0.08, 0.02))
	return finish("sn_guard_body")


func _sn_mesh_guard_arm() -> ArrayMesh:
	m("stone_dark").box(Vector3(0, -0.45, 0.05), Vector3(0.38, 1.0, 0.4))
	m("obsidian").box(Vector3(0, -1.0, 0.1), Vector3(0.45, 0.3, 0.45))
	m("obsidian").box(Vector3(0, -1.75, 0.12), Vector3(0.2, 1.3, 0.08))
	m("rune_glow").box(Vector3(0, -1.75, 0.165), Vector3(0.06, 1.1, 0.02))
	m("stone_dark").box(Vector3(0, -1.08, 0.12), Vector3(0.7, 0.12, 0.16))
	return finish("sn_guard_arm")


func _sn_mesh_guard_core() -> ArrayMesh:
	m("rune_glow").box(Vector3(0, 1.95, 0.47), Vector3(0.32, 0.32, 0.05), Vector3(0, 0, PI * 0.25))
	for sx: float in [-1.0, 1.0]:
		m("rune_glow").box(Vector3(sx * 0.11, 2.62, 0.3), Vector3(0.1, 0.05, 0.02))
	return finish("sn_guard_core")


func _sn_mesh_boss_body() -> ArrayMesh:
	var M := "marble"
	var A := "obsidian"
	var G := "gold"
	for sx: float in [-1.0, 1.0]:
		m(A).cyl(Vector3(sx * 0.65, 0.1, 0), Vector3(sx * 0.6, 1.0, 0.05), 0.42, 0.36, 8)
		m(M).cyl(Vector3(sx * 0.6, 1.0, 0.05), Vector3(sx * 0.55, 2.0, 0.0), 0.4, 0.45, 8)
		m(A).box(Vector3(sx * 0.65, 0.12, 0.2), Vector3(0.8, 0.24, 1.1))
		m(G).box(Vector3(sx * 0.6, 1.0, 0.38), Vector3(0.42, 0.42, 0.12))
	m(A).box(Vector3(0, 2.15, 0), Vector3(1.8, 0.5, 1.0))
	m(M).loft([rg(2.3, 0.95, 0.6), rg(2.9, 1.15, 0.7), rg(3.5, 1.35, 0.8), rg(3.8, 1.2, 0.72)], 10, {"cap_top": true, "cap_bottom": true})
	m(G).loft([rg(3.0, 1.2, 0.74), rg(3.15, 1.22, 0.75)], 10)
	for sx: float in [-1.0, 1.0]:
		sphere(A, Vector3(sx * 1.45, 3.65, 0), 0.6, 8, 4, 0.8)
		m(G).box(Vector3(sx * 1.45, 4.05, 0), Vector3(0.9, 0.12, 0.9))
		taper(A, PackedVector3Array([Vector3(sx * 1.5, 4.0, 0), Vector3(sx * 1.8, 4.6, -0.1), Vector3(sx * 1.85, 5.1, -0.25)]), 0.2, 0.03, 6)
	m(M).cyl(Vector3(-1.45, 3.6, 0), Vector3(-1.5, 2.4, 0.3), 0.36, 0.3, 8)
	m(A).box(Vector3(-1.55, 2.1, 0.45), Vector3(0.55, 0.5, 0.55))
	m(A).cyl(Vector3(0, 3.8, 0.02), Vector3(0, 4.0, 0.02), 0.32, 0.32, 8)
	m(M).loft([rg(3.95, 0.48, 0.5), rg(4.4, 0.52, 0.55), rg(4.75, 0.42, 0.45), rg(4.95, 0.0, 0.0)], 10, {"cap_bottom": true})
	m(G).loft([rg(4.3, 0.55, 0.58), rg(4.42, 0.56, 0.59)], 10)
	for k in 5:
		var a := -0.8 + k * 0.4
		taper(G, PackedVector3Array([Vector3(sin(a) * 0.45, 4.7, cos(a) * 0.3), Vector3(sin(a) * 0.55, 5.2, cos(a) * 0.35)]), 0.06, 0.01, 4)
	m("dark").box(Vector3(0, 4.4, 0.52), Vector3(0.6, 0.12, 0.05))
	# плащ
	var rows: Array = []
	for i in 5:
		var yy := 3.7 - i * 0.8
		var row := PackedVector3Array()
		for k in 7:
			var tt := float(k) / 6.0 - 0.5
			row.append(Vector3(tt * (2.2 + i * 0.15), yy, -0.8 - i * 0.12 - 0.12 * sin(k * 1.4 + i)))
		rows.append(row)
	m("cloth_red").sheet(rows)
	return finish("sn_boss_body")


func _sn_mesh_boss_arm() -> ArrayMesh:
	m("marble").cyl(Vector3(0, 0, 0), Vector3(0, -1.1, 0.15), 0.4, 0.34, 8)
	m("obsidian").box(Vector3(0, -1.3, 0.2), Vector3(0.6, 0.5, 0.6))
	m("wood").cyl(Vector3(0, -1.1, 0.3), Vector3(0, -3.4, 0.3), 0.09, 0.09, 8)
	m("obsidian").box(Vector3(0, -3.6, 0.3), Vector3(1.4, 0.8, 0.8))
	m("gold").box(Vector3(0, -3.6, 0.3), Vector3(1.45, 0.15, 0.85))
	for sx: float in [-1.0, 1.0]:
		m("magic_blue").box(Vector3(sx * 0.71, -3.6, 0.3), Vector3(0.02, 0.4, 0.4))
	return finish("sn_boss_arm")


func _sn_mesh_boss_core() -> ArrayMesh:
	m("magic_blue").box(Vector3(0, 3.1, 0.72), Vector3(0.5, 0.5, 0.08), Vector3(0, 0, PI * 0.25))
	for sx: float in [-1.0, 1.0]:
		m("magic_blue").box(Vector3(sx * 0.16, 4.42, 0.53), Vector3(0.14, 0.06, 0.02))
	m("magic_blue").box(Vector3(0, 2.7, 0.6), Vector3(0.08, 0.6, 0.04))
	return finish("sn_boss_core")


func _sn_mesh_telegraph() -> ArrayMesh:
	ring_tube("rune_glow", Vector3(0, 0.06, 0), Vector3.RIGHT, Vector3(0, 0, 1), 1.0, 0.025, 40, 4)
	ring_tube("rune_glow", Vector3(0, 0.06, 0), Vector3.RIGHT, Vector3(0, 0, 1), 0.66, 0.015, 32, 4)
	for k in 12:
		var a := TAU * k / 12.0
		m("rune_glow").box(Vector3(cos(a) * 0.83, 0.06, sin(a) * 0.83), Vector3(0.2, 0.02, 0.03), Vector3(0, -a, 0))
	return finish("sn_telegraph")


# ---------------------------------------------------------------- модели: механизмы

func _sn_mesh_rune_base() -> ArrayMesh:
	m("marble").box(Vector3(0, 0.25, 0), Vector3(1.8, 0.5, 1.8))
	m("marble").box(Vector3(0, 0.56, 0), Vector3(1.5, 0.12, 1.5), Vector3.ZERO, 0.85)
	return finish("sn_rune_base")


func _sn_mesh_rune_face() -> ArrayMesh:
	m("stone_dark").box(Vector3(0, 1.4, 0), Vector3(1.15, 2.6, 1.15))
	m("marble").box(Vector3(0, 2.8, 0), Vector3(1.4, 0.2, 1.4))
	m("marble").box(Vector3(0, 0.1, 0), Vector3(1.35, 0.2, 1.35))
	for k in 4:
		var nrm := Basis(Vector3.UP, -k * PI * 0.5) * Vector3(0, 0, 1)
		_vd_symbol("magic_blue", k, Vector3(0, 1.5, 0) + nrm * 0.575, nrm, 1.0)
	return finish("sn_rune_face")


## Метки I–IV на постаменте колонны (столько же светящихся засечек).
func _sn_mesh_numeral(n: int) -> ArrayMesh:
	for k in n:
		m("rune_glow").box(Vector3((k - (n - 1) * 0.5) * 0.22, 0.3, 0.91), Vector3(0.08, 0.32, 0.03))
	return finish("sn_numeral_%d" % n)


func _sn_mesh_plate_base() -> ArrayMesh:
	m("stone_dark").box(Vector3(0, -0.05, 0), Vector3(2.2, 0.14, 2.2))
	for s: float in [-1.0, 1.0]:
		m("iron").box(Vector3(s * 1.05, 0.02, 0), Vector3(0.08, 0.06, 2.1))
		m("iron").box(Vector3(0, 0.02, s * 1.05), Vector3(2.1, 0.06, 0.08))
	return finish("sn_plate_base")


func _sn_mesh_plate_top(sym: int) -> ArrayMesh:
	m("stone").box(Vector3(0, 0.06, 0), Vector3(1.8, 0.12, 1.8))
	push(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.125, 0)))
	_vd_symbol("rune_glow", sym, Vector3.ZERO, Vector3(0, 0, 1), 1.4)
	pop()
	return finish("sn_plate_top_%d" % sym)


func _sn_mesh_plate_glow() -> ArrayMesh:
	for s: float in [-1.0, 1.0]:
		m("magic_blue").box(Vector3(s * 0.95, 0.1, 0), Vector3(0.1, 0.06, 2.0))
		m("magic_blue").box(Vector3(0, 0.1, s * 0.95), Vector3(2.0, 0.06, 0.1))
	return finish("sn_plate_glow")


func _sn_mesh_mirror_base() -> ArrayMesh:
	m("stone_dark").cyl(Vector3(0, 0, 0), Vector3(0, 0.5, 0), 0.9, 0.8, 8)
	m("iron").cyl(Vector3(0, 0.5, 0), Vector3(0, 0.62, 0), 0.6, 0.6, 12)
	return finish("sn_mirror_base")


func _sn_mesh_mirror_face() -> ArrayMesh:
	m("iron").box(Vector3(0, 0.62, 0), Vector3(0.25, 0.4, 0.25))
	m("mirror_glass").box(Vector3(0, 1.75, 0), Vector3(1.9, 2.0, 0.08))
	for s: float in [-1.0, 1.0]:
		m("gold").box(Vector3(s * 1.0, 1.75, 0), Vector3(0.12, 2.2, 0.16))
		m("gold").box(Vector3(0, 1.75 + s * 1.05, 0), Vector3(2.1, 0.12, 0.16))
	m("magic_blue").box(Vector3(0, 2.95, 0), Vector3(0.18, 0.18, 0.18), Vector3(0, PI * 0.25, PI * 0.25))
	return finish("sn_mirror_face")


func _sn_mesh_emitter() -> ArrayMesh:
	m("marble").box(Vector3(0, 0, 0.35), Vector3(2.2, 2.6, 0.7))
	ring_tube("gold", Vector3(0, 0, 0.72), Vector3.RIGHT, Vector3.UP, 0.75, 0.08, 20, 4)
	for k in 8:
		var a := TAU * k / 8.0
		m("gold").box(Vector3(cos(a) * 1.0, sin(a) * 1.0, 0.72), Vector3(0.36, 0.08, 0.06), Vector3(0, 0, a))
	m("crystal_blue").cyl(Vector3(0, 0, 0.7), Vector3(0, 0, 1.1), 0.35, 0.05, 6)
	return finish("sn_emitter")


func _sn_mesh_machine_base() -> ArrayMesh:
	m("stone_dark").cyl(Vector3(0, 0, 0), Vector3(0, 0.5, 0), 2.6, 2.4, 16)
	m("marble").cyl(Vector3(0, 0.5, 0), Vector3(0, 0.9, 0), 2.0, 1.8, 16)
	ring_tube("gold", Vector3(0, 0.52, 0), Vector3.RIGHT, Vector3(0, 0, 1), 2.42, 0.06, 32, 4)
	m("iron").cyl(Vector3(0, 0.9, 0), Vector3(0, 1.1, 0), 0.5, 0.45, 10)
	return finish("sn_machine_base")


func _sn_mesh_machine_ring(r: float, k: int) -> ArrayMesh:
	ring_tube("gold" if k % 2 == 0 else "iron", Vector3.ZERO, Vector3.RIGHT, Vector3(0, 0, 1), r, 0.09, 32, 5)
	for i in 6:
		var a := TAU * i / 6.0
		m("magic_blue" if k % 2 == 0 else "gold").box(Vector3(cos(a) * r, 0, sin(a) * r), Vector3(0.22, 0.22, 0.22), Vector3(0, -a, 0))
	return finish("sn_machine_ring_%d" % k)


func _sn_mesh_receiver() -> ArrayMesh:
	m("crystal_blue").loft([rg(-0.7, 0.0), rg(0.0, 0.5), rg(0.7, 0.0)], 6, {"phase": 0.3})
	return finish("sn_receiver")


func _sn_mesh_core() -> ArrayMesh:
	m("marble").cyl(Vector3(0, 0, 0), Vector3(0, 1.0, 0), 0.9, 0.7, 8)
	m("gold").cyl(Vector3(0, 1.0, 0), Vector3(0, 1.1, 0), 0.75, 0.75, 8)
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		m("iron").cyl(Vector3(cos(a) * 0.6, 1.0, sin(a) * 0.6), Vector3(cos(a) * 0.3, 2.6, sin(a) * 0.3), 0.06, 0.04, 5)
	m("stone_dark").loft([rg(1.15, 0.0), rg(1.8, 0.35), rg(2.5, 0.0)], 6)
	return finish("sn_core")


func _sn_mesh_core_glow() -> ArrayMesh:
	m("crystal_blue").loft([rg(1.15, 0.0), rg(1.8, 0.42), rg(2.6, 0.0)], 6)
	for k in 3:
		ring_tube("magic_blue", Vector3(0, 1.4 + k * 0.4, 0), Vector3.RIGHT, Vector3(0, 0, 1), 0.7 - k * 0.12, 0.03, 20, 4)
	return finish("sn_core_glow")


func _sn_mesh_fountain() -> ArrayMesh:
	m("marble").loft([rg(0.0, 2.2), rg(0.6, 2.2), rg(0.6, 1.95), rg(0.25, 1.95)], 12, {"cap_bottom": true})
	m("crystal_blue").cyl(Vector3(0, 0.25, 0), Vector3(0, 0.45, 0), 1.95, 1.95, 12)
	m("marble").cyl(Vector3(0, 0.4, 0), Vector3(0, 1.6, 0), 0.35, 0.28, 8)
	m("marble").loft([rg(1.5, 0.3), rg(1.75, 0.9), rg(1.85, 0.95), rg(1.85, 0.0)], 10, {"cap_top": true})
	m("crystal_blue").cyl(Vector3(0, 1.75, 0), Vector3(0, 1.8, 0), 0.85, 0.85, 10)
	for k in 4:
		var a := TAU * k / 4.0
		m("crystal_blue").box(Vector3(cos(a) * 1.1, 1.1, sin(a) * 1.1), Vector3(0.08, 1.3, 0.08))
	return finish("sn_fountain")


func _sn_mesh_plaque() -> ArrayMesh:
	m("stone_dark").box(Vector3(0, 0.9, 0), Vector3(1.2, 1.8, 0.3), Vector3.ZERO, 0.9)
	m("marble").box(Vector3(0, 1.85, 0), Vector3(1.4, 0.15, 0.4))
	for k in 5:
		m("rune_glow").box(Vector3(-0.05 * (k % 2), 1.5 - k * 0.22, 0.16), Vector3(0.8 - 0.1 * (k % 3), 0.05, 0.02))
	return finish("sn_plaque")


func _sn_mesh_rack() -> ArrayMesh:
	m("wood").box(Vector3(0, 0.08, 0), Vector3(2.2, 0.16, 0.5))
	for s: float in [-1.0, 1.0]:
		m("wood").box(Vector3(s * 1.0, 1.0, 0), Vector3(0.12, 2.0, 0.12))
	m("wood").box(Vector3(0, 1.85, 0), Vector3(2.2, 0.12, 0.14))
	m("wood").box(Vector3(0, 0.9, 0.05), Vector3(2.0, 0.08, 0.2))
	for k in 3:
		var x := -0.6 + k * 0.6
		m("steel").box(Vector3(x, 1.0, 0.12), Vector3(0.07, 1.6, 0.02), Vector3(0, 0, 0.08))
		m("iron").box(Vector3(x, 1.75, 0.12), Vector3(0.3, 0.06, 0.06))
	return finish("sn_rack")


func _sn_mesh_boon_glow() -> ArrayMesh:
	m("steel").box(Vector3(0, 1.1, 0.25), Vector3(0.1, 1.5, 0.03))
	m("gold").box(Vector3(0, 1.85, 0.25), Vector3(0.45, 0.08, 0.08))
	m("magic_blue").box(Vector3(0, 1.1, 0.27), Vector3(0.03, 1.3, 0.02))
	return finish("sn_boon_glow")


func _sn_mesh_warrior() -> ArrayMesh:
	var M := "marble"
	m(M).box(Vector3(0, 0.5, 0), Vector3(1.8, 1.0, 1.6))
	m("gold").box(Vector3(0, 1.02, 0), Vector3(1.85, 0.06, 1.65))
	for sx: float in [-1.0, 1.0]:
		m(M).cyl(Vector3(sx * 0.25, 1.05, 0), Vector3(sx * 0.24, 2.4, 0.02), 0.2, 0.22, 8)
	m(M).loft([rg(2.3, 0.45, 0.3), rg(2.9, 0.55, 0.35), rg(3.4, 0.62, 0.38), rg(3.6, 0.5, 0.3)], 8, {"cap_top": true, "cap_bottom": true})
	for sx: float in [-1.0, 1.0]:
		sphere(M, Vector3(sx * 0.68, 3.45, 0), 0.25, 7, 4)
	m(M).cyl(Vector3(0.68, 3.4, 0), Vector3(0.7, 2.7, 0.25), 0.15, 0.13, 7)
	m(M).cyl(Vector3(-0.68, 3.4, 0), Vector3(-0.3, 2.9, 0.4), 0.15, 0.13, 7)
	m(M).cyl(Vector3(0.3, 2.9, 0.4), Vector3(0.7, 2.7, 0.25), 0.13, 0.13, 7)
	# меч остриём вниз в сложенных руках
	m("steel").box(Vector3(0, 1.85, 0.45), Vector3(0.16, 1.8, 0.05))
	m("gold").box(Vector3(0, 2.8, 0.45), Vector3(0.7, 0.1, 0.12))
	m(M).cyl(Vector3(0, 3.6, 0), Vector3(0, 3.75, 0), 0.15, 0.15, 6)
	m(M).loft([rg(3.72, 0.26, 0.28), rg(4.05, 0.28, 0.3), rg(4.3, 0.2, 0.22), rg(4.45, 0.0, 0.0)], 8, {"cap_bottom": true})
	m("gold").box(Vector3(0, 4.35, 0), Vector3(0.06, 0.4, 0.5))
	return finish("sn_warrior")


func _sn_mesh_banner(h: float) -> ArrayMesh:
	m("iron").cyl(Vector3(-0.85, h, 0.2), Vector3(0.85, h, 0.2), 0.04, 0.04, 6)
	var rows: Array = []
	for i in 6:
		var yy := h - 0.05 - i * (h - 0.6) / 5.0
		var row := PackedVector3Array()
		for k in 4:
			row.append(Vector3(-0.75 + k * 0.5, yy, 0.22 + 0.04 * sin(i * 1.3 + k)))
		rows.append(row)
	m("cloth_red").sheet(rows)
	m("gold").box(Vector3(0, h - 0.25, 0.25), Vector3(1.5, 0.08, 0.02))
	m("gold").box(Vector3(0, 0.75, 0.27), Vector3(1.5, 0.06, 0.02))
	m("gold").tri(Vector3(-0.3, h * 0.55, 0.28), Vector3(0.3, h * 0.55, 0.28), Vector3(0, h * 0.55 + 0.7, 0.28))
	m("gold").tri(Vector3(-0.3, h * 0.55, 0.28), Vector3(0, h * 0.55 - 0.5, 0.28), Vector3(0.3, h * 0.55, 0.28))
	return finish("sn_banner_%d" % int(h * 10.0))


func _sn_mesh_pillar(broken: bool) -> ArrayMesh:
	var M := "marble"
	if not broken:
		m(M).box(Vector3(0, 0.4, 0), Vector3(2.8, 0.8, 2.8))
		m(M).cyl(Vector3(0, 0.8, 0), Vector3(0, 10.5, 0), 1.15, 1.0, 8)
		m("gold").cyl(Vector3(0, 3.0, 0), Vector3(0, 3.2, 0), 1.13, 1.13, 8)
		m("gold").cyl(Vector3(0, 7.5, 0), Vector3(0, 7.7, 0), 1.06, 1.06, 8)
		m(M).box(Vector3(0, 10.8, 0), Vector3(2.6, 0.6, 2.6))
		m("iron").cyl(Vector3(0, 11.1, 0), Vector3(0, 11.6, 0), 0.9, 1.1, 8)
		for k in 4:
			var a := TAU * k / 4.0 + PI * 0.125
			m("dark").box(Vector3(cos(a) * 1.08, 5.0 + k * 0.7, sin(a) * 1.08), Vector3(0.04, 1.4, 0.3), Vector3(0, -a, 0.3))
	else:
		m(M).box(Vector3(0, 0.4, 0), Vector3(2.8, 0.8, 2.8))
		m(M).loft([rg(0.8, 1.15), rg(1.6, 1.12), rg(2.1, 0.8, 0.9), rg(2.4, 0.3, 0.5)], 8, {"cap_top": true})
		for k in 4:
			var a := k * 1.7 + 0.4
			var p := Vector3(cos(a) * (2.6 + k * 0.6), 0.6, sin(a) * (2.6 + k * 0.6))
			push(Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, PI * 0.5), p))
			m(M).cyl(Vector3(0, -0.9 - k * 0.2, 0), Vector3(0, 0.9 + k * 0.2, 0), 0.95, 0.9, 8)
			pop()
		for k in 6:
			draw_rock("marble", Vector3(cos(k * 2.3) * 3.2, 0.2, sin(k * 2.3) * 3.2), 0.4 + 0.1 * (k % 3), 0.7, 5300 + k, 6, 3)
	return finish("sn_pillar_%s" % ("broken" if broken else "whole"))


## Колонна-гигант от пола до свода.
func _sn_mesh_column_big(h: float) -> ArrayMesh:
	var M := "marble"
	m(M).box(Vector3(0, 0.6, 0), Vector3(4.2, 1.2, 4.2))
	m(M).box(Vector3(0, 1.4, 0), Vector3(3.6, 0.4, 3.6))
	m(M).cyl(Vector3(0, 1.6, 0), Vector3(0, h - 2.0, 0), 1.6, 1.45, 8)
	for f: float in [0.3, 0.62]:
		m("gold").cyl(Vector3(0, h * f, 0), Vector3(0, h * f + 0.3, 0), 1.58, 1.58, 8)
	m(M).box(Vector3(0, h - 1.4, 0), Vector3(3.6, 0.8, 3.6))
	m(M).box(Vector3(0, h - 0.5, 0), Vector3(4.2, 1.0, 4.2))
	return finish("sn_column_big_%d" % int(h))


# ---------------------------------------------------------------- узлы: враги и предметы

func _sn_enemy(parent: Node3D, name: String, kind: String, pos: Vector3, yaw: float, dormant: bool) -> CharacterBody3D:
	var e := CharacterBody3D.new()
	e.name = name
	e.set_script(load(SDIR + "dungeon_enemy.gd"))
	e.add_to_group("dungeon_enemy", true)
	e.add_to_group("enemies", true)
	e.position = pos + Vector3(0, 0.05, 0)
	e.rotation.y = yaw
	e.set("kind", kind)
	e.set("dormant", dormant)
	var body := Node3D.new()
	body.name = "Body"
	e.add_child(body)
	var arm := Node3D.new()
	arm.name = "Arm"
	body.add_child(arm)
	var shape := CapsuleShape3D.new()
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var agent := NavigationAgent3D.new()
	agent.name = "Agent"
	agent.path_desired_distance = 1.2
	agent.target_desired_distance = 1.0
	agent.path_max_distance = 6.0
	match kind:
		"skeleton":
			e.set("title", "Скелет-воин")
			e.set("max_hp", 55.0)
			e.set("damage", 9.0)
			e.set("speed", 3.4)
			e.set("attack_range", 2.0)
			e.set("aggro_range", 13.0)
			_inst(body, "Mesh", _shared("sn_skel_body", _sn_mesh_skel_body), Transform3D.IDENTITY)
			arm.position = Vector3(0.28, 1.58, 0.0)
			_inst(arm, "Mesh", _shared("sn_skel_arm", _sn_mesh_skel_arm), Transform3D.IDENTITY)
			shape.radius = 0.4
			shape.height = 1.9
			agent.radius = 0.4
		"guardian":
			e.set("title", "Каменный страж")
			e.set("max_hp", 110.0)
			e.set("damage", 14.0)
			e.set("speed", 3.0)
			e.set("attack_range", 2.7)
			e.set("aggro_range", 30.0)
			_inst(body, "Mesh", _shared("sn_guard_body", _sn_mesh_guard_body), Transform3D.IDENTITY)
			arm.position = Vector3(0.85, 2.2, 0.05)
			_inst(arm, "Mesh", _shared("sn_guard_arm", _sn_mesh_guard_arm), Transform3D.IDENTITY)
			var core := Node3D.new()
			core.name = "Core"
			body.add_child(core)
			_inst(core, "Mesh", _shared("sn_guard_core", _sn_mesh_guard_core), Transform3D.IDENTITY)
			var l := OmniLight3D.new()
			l.name = "Light"
			l.light_color = Color(1.0, 0.55, 0.2)
			l.light_energy = 1.5
			l.omni_range = 4.0
			l.position = Vector3(0, 2.0, 0.8)
			core.add_child(l)
			shape.radius = 0.75
			shape.height = 2.9
			agent.radius = 0.75
		"boss":
			e.set("title", "Страж Святилища")
			e.set("max_hp", 700.0)
			e.set("damage", 18.0)
			e.set("speed", 4.2)
			e.set("attack_range", 4.2)
			e.set("aggro_range", 80.0)
			_inst(body, "Mesh", _shared("sn_boss_body", _sn_mesh_boss_body), Transform3D.IDENTITY)
			arm.position = Vector3(1.45, 3.6, 0.0)
			_inst(arm, "Mesh", _shared("sn_boss_arm", _sn_mesh_boss_arm), Transform3D.IDENTITY)
			var core := Node3D.new()
			core.name = "Core"
			body.add_child(core)
			_inst(core, "Mesh", _shared("sn_boss_core", _sn_mesh_boss_core), Transform3D.IDENTITY)
			var l := OmniLight3D.new()
			l.name = "Light"
			l.light_color = Color(0.4, 0.65, 1.0)
			l.light_energy = 3.0
			l.omni_range = 9.0
			l.position = Vector3(0, 3.2, 1.4)
			core.add_child(l)
			var tele := Node3D.new()
			tele.name = "Telegraph"
			e.add_child(tele)
			_inst(tele, "Mesh", _shared("sn_telegraph", _sn_mesh_telegraph), Transform3D.IDENTITY)
			shape.radius = 1.3
			shape.height = 4.8
			agent.radius = 1.3
	cs.shape = shape
	cs.position = Vector3(0, shape.height * 0.5, 0)
	e.add_child(cs)
	e.add_child(agent)
	parent.add_child(e)
	return e


func _sn_interact(parent: Node3D, name: String, kind: String, pos: Vector3, yaw: float) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.set_script(load(SDIR + "dungeon_interact.gd"))
	n.set("kind", kind)
	n.position = pos
	n.rotation.y = yaw
	parent.add_child(n)
	return n


## Надпись/записка: каменная стела у стены (yaw — куда смотрит лицевая сторона).
func _sn_lore(parent: Node3D, name: String, pos: Vector3, yaw: float, text: String) -> Node3D:
	var n := _sn_interact(parent, name, "lore", pos, yaw)
	n.set("text", text)
	_inst(n, "Mesh", _shared("sn_plaque", _sn_mesh_plaque), Transform3D.IDENTITY)
	var cs := BoxShape3D.new()
	cs.size = Vector3(1.4, 2.0, 0.45)
	wshapes.append([Transform3D(Basis(Vector3.UP, yaw), pos + Vector3(0, 1.0, 0)), cs])
	return n


## Стела у стены клетки c со стороны wall.
func _sn_lore_wall(parent: Node3D, name: String, c: Vector2i, wall: Vector2i, along: float, text: String) -> Node3D:
	var w := _wd(wall)
	var side := Vector3(absf(w.z), 0, absf(w.x))
	return _sn_lore(parent, name, _cp(c) + w * 1.9 + side * along, atan2(-w.x, -w.z), text)


func _sn_fountain(parent: Node3D, name: String, pos: Vector3) -> Node3D:
	var n := _sn_interact(parent, name, "fountain", pos, 0.0)
	n.set("reach", 3.6)
	n.set("text", "Прохладная вода источника лечит раны. Здоровье восстановлено.")
	_inst(n, "Mesh", _shared("sn_fountain", _sn_mesh_fountain), Transform3D.IDENTITY)
	var l := OmniLight3D.new()
	l.name = "Light"
	l.light_color = Color(0.45, 0.7, 1.0)
	l.light_energy = 2.0
	l.omni_range = 9.0
	l.position = Vector3(0, 2.4, 0)
	n.add_child(l)
	_wcyl(pos, 0.6, 2.2)
	return n


func _sn_boon(parent: Node3D, name: String, pos: Vector3, yaw: float, reward: String, boon: String) -> Node3D:
	var n := _sn_interact(parent, name, "boon", pos, yaw)
	n.set("reward", reward)
	n.set("boon", boon)
	_inst(n, "Mesh", _shared("sn_rack", _sn_mesh_rack), Transform3D.IDENTITY)
	var g := Node3D.new()
	g.name = "Glow"
	n.add_child(g)
	_inst(g, "Sword", _shared("sn_boon_glow", _sn_mesh_boon_glow), Transform3D.IDENTITY)
	var cs := BoxShape3D.new()
	cs.size = Vector3(2.2, 2.0, 0.6)
	wshapes.append([Transform3D(Basis(Vector3.UP, yaw), pos + Vector3(0, 1.0, 0)), cs])
	return n


func _sn_chest(parent: Node3D, name: String, pos: Vector3, yaw: float, reward: String, boon: String, grand: bool = false) -> Node3D:
	var n := _sn_interact(parent, name, "chest", pos, yaw)
	n.set("reward", reward)
	n.set("boon", boon)
	var key := "grand" if grand else "small"
	var closed := _shared("sn_chest_closed_" + key, func() -> ArrayMesh: return mesh_chest(false, grand, false, "sn_chest_closed_" + key))
	var opened := _shared("sn_chest_open_" + key, func() -> ArrayMesh: return mesh_chest(true, grand, true, "sn_chest_open_" + key))
	_inst(n, "Closed", closed, T(Vector3.ZERO, 0.0, 1.6))
	var o := _inst(n, "Open", opened, T(Vector3.ZERO, 0.0, 1.6))
	o.visible = false
	_light(parent, pos + Vector3(0, 1.6, 0) + Vector3(sin(yaw), 0, cos(yaw)) * 0.8, Color(1.0, 0.72, 0.35), 1.2, 6.0, 0.05)
	var cs := BoxShape3D.new()
	cs.size = Vector3(1.5, 0.9, 1.0)
	wshapes.append([Transform3D(Basis(Vector3.UP, yaw), pos + Vector3(0, 0.45, 0)), cs])
	return n


## Сундук у стены клетки c (лицом в комнату).
func _sn_chest_wall(parent: Node3D, name: String, c: Vector2i, wall: Vector2i, reward: String, boon: String, grand: bool = false) -> Node3D:
	var w := _wd(wall)
	return _sn_chest(parent, name, _cp(c) + w * 1.6, atan2(-w.x, -w.z), reward, boon, grand)


func _sn_rune_pillar(parent: Node3D, name: String, pos: Vector3, value: int, numeral: int) -> Node3D:
	var n := _sn_interact(parent, name, "tablet", pos, 0.0)
	n.set("value", value)
	n.set("reach", 3.0)
	_inst(n, "Base", _shared("sn_rune_base", _sn_mesh_rune_base), Transform3D.IDENTITY)
	_inst(n, "Numeral", _shared("sn_numeral_%d" % numeral, func() -> ArrayMesh: return _sn_mesh_numeral(numeral)), Transform3D.IDENTITY)
	var face := Node3D.new()
	face.name = "Face"
	face.position = Vector3(0, 0.62, 0)
	face.rotation.y = value * PI * 0.5
	n.add_child(face)
	_inst(face, "Column", _shared("sn_rune_face", _sn_mesh_rune_face), Transform3D.IDENTITY)
	var cs := BoxShape3D.new()
	cs.size = Vector3(1.8, 3.6, 1.8)
	wshapes.append([Transform3D(Basis.IDENTITY, pos + Vector3(0, 1.8, 0)), cs])
	return n


func _sn_plate(parent: Node3D, name: String, pos: Vector3, sym: int, order: int) -> Node3D:
	var n := _sn_interact(parent, name, "plate", pos + Vector3(0, 0.07, 0), 0.0)
	n.set("number", order)
	n.set("value", sym)
	_inst(n, "Base", _shared("sn_plate_base", _sn_mesh_plate_base), Transform3D.IDENTITY)
	var top := Node3D.new()
	top.name = "Top"
	n.add_child(top)
	_inst(top, "Slab", _shared("sn_plate_top_%d" % sym, func() -> ArrayMesh: return _sn_mesh_plate_top(sym)), Transform3D.IDENTITY)
	var g := Node3D.new()
	g.name = "Glow"
	n.add_child(g)
	_inst(g, "Frame", _shared("sn_plate_glow", _sn_mesh_plate_glow), Transform3D.IDENTITY)
	var l := OmniLight3D.new()
	l.light_color = Color(0.4, 0.65, 1.0)
	l.light_energy = 1.4
	l.omni_range = 4.0
	l.position = Vector3(0, 0.8, 0)
	g.add_child(l)
	return n


func _sn_mirror(parent: Node3D, name: String, pos: Vector3, value: int) -> Node3D:
	var n := _sn_interact(parent, name, "mirror", pos, 0.0)
	n.set("value", value)
	n.set("reach", 3.0)
	_inst(n, "Base", _shared("sn_mirror_base", _sn_mesh_mirror_base), Transform3D.IDENTITY)
	var face := Node3D.new()
	face.name = "Face"
	face.rotation.y = value * PI * 0.25
	n.add_child(face)
	_inst(face, "Frame", _shared("sn_mirror_face", _sn_mesh_mirror_face), Transform3D.IDENTITY)
	var glass := StaticBody3D.new()
	glass.name = "Glass"
	glass.collision_layer = 4
	glass.collision_mask = 0
	glass.set_meta("mirror", true)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.9, 2.0, 0.12)
	cs.shape = bs
	cs.position = Vector3(0, 1.75, 0)
	glass.add_child(cs)
	face.add_child(glass)
	var col := BoxShape3D.new()
	col.size = Vector3(1.6, 1.0, 1.6)
	wshapes.append([Transform3D(Basis.IDENTITY, pos + Vector3(0, 0.5, 0)), col])
	return n


func _sn_door(parent: Node3D, name: String, c: Vector2i, d: Vector2i, open_now: bool, hint: String = "") -> StaticBody3D:
	var door := _vd_door(parent, name, c, d, false)
	door.set("is_open", open_now)
	door.set("locked_hint", hint)
	return door


func _sn_checkpoint(parent: Node3D, name: String, c: Vector2i, title: String, offset: Vector3 = Vector3.ZERO) -> void:
	var a := Area3D.new()
	a.name = name
	a.collision_layer = 0
	a.collision_mask = 1
	a.monitorable = false
	a.add_to_group("dungeon_checkpoint", true)
	a.set_meta("title", title)
	a.position = _cp(c, 0.3) + offset
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = Vector3(4.5, 3.0, 4.5)
	cs.shape = bs
	cs.position = Vector3(0, 1.5, 0)
	a.add_child(cs)
	parent.add_child(a)


func _sn_area(parent: Node3D, name: String, center: Vector3, size: Vector3) -> Area3D:
	var a := Area3D.new()
	a.name = name
	a.collision_layer = 0
	a.collision_mask = 1
	a.monitorable = false
	a.position = center
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	a.add_child(cs)
	parent.add_child(a)
	return a


func _sn_blue(parent: Node3D, pos: Vector3, energy: float = 2.0, range_m: float = 10.0) -> OmniLight3D:
	return _light(parent, pos, Color(0.4, 0.62, 1.0), energy, range_m, 0.0)


## Фреска на стене: рамка, фигуры и знаки. kind: 0 — Страж, 1 — шествие, 2 — лик Хранителя (уникальная).
func _sn_mural(c: Vector3, w: Vector3, width: float, height: float, kind: int, glow: String = "rune_glow") -> void:
	var bx := Vector3.UP.cross(-w).normalized()
	var face := c - w * 0.02
	push(Transform3D(Basis(bx, Vector3.UP, -w), face))
	m("stone_dark").box(Vector3(0, 0, -0.1), Vector3(width, height, 0.2), Vector3.ZERO, 0.8)
	for s: float in [-1.0, 1.0]:
		m("marble").box(Vector3(s * width * 0.5, 0, 0), Vector3(0.3, height + 0.3, 0.3))
		m("marble").box(Vector3(0, s * height * 0.5, 0), Vector3(width + 0.3, 0.3, 0.3))
	match kind:
		0:
			# Страж с молотом над склонёнными фигурами
			m("marble").box(Vector3(0, -0.2, 0.05), Vector3(0.9, 1.8, 0.12))
			m("marble").box(Vector3(0, 0.95, 0.05), Vector3(0.5, 0.5, 0.12))
			m("marble").box(Vector3(0.65, 0.4, 0.05), Vector3(0.18, 1.2, 0.1), Vector3(0, 0, -0.5))
			m("gold").box(Vector3(1.05, 1.0, 0.07), Vector3(0.6, 0.35, 0.1))
			m(glow).box(Vector3(0, 0.1, 0.12), Vector3(0.22, 0.22, 0.04), Vector3(0, 0, PI * 0.25))
			for k in 4:
				var x := -width * 0.42 + k * 0.5
				if absf(x) < 0.8:
					x -= 1.0
				m("marble").box(Vector3(x, -height * 0.32, 0.05), Vector3(0.3, 0.55, 0.1), Vector3(0, 0, 0.35))
				m("marble").box(Vector3(x + 0.12, -height * 0.32 + 0.38, 0.05), Vector3(0.2, 0.2, 0.1))
		1:
			for k in 6:
				var x := -width * 0.4 + k * width * 0.16
				m("marble").box(Vector3(x, -0.3, 0.05), Vector3(0.28, 1.0, 0.1))
				m("marble").box(Vector3(x, 0.32, 0.05), Vector3(0.2, 0.2, 0.1))
				m("gold").box(Vector3(x + 0.18, 0.1, 0.07), Vector3(0.05, 1.2, 0.05))
		2:
			# огромный лик: глаза смотрят влево (на запад от зрителя)
			m("marble").loft([rg(-1.6, 0.0), rg(-1.2, 1.0), rg(0.2, 1.3), rg(1.4, 1.0), rg(1.8, 0.0)], 10, {"phase": 0.0})
			for s: float in [-1.0, 1.0]:
				m("dark").box(Vector3(s * 0.55, 0.45, 1.05), Vector3(0.55, 0.28, 0.1))
				m(glow).box(Vector3(s * 0.55 - 0.16, 0.45, 1.12), Vector3(0.16, 0.16, 0.06))
			m("dark").box(Vector3(0, -0.65, 1.0), Vector3(0.7, 0.1, 0.1))
			m("gold").box(Vector3(0, 1.45, 0.8), Vector3(1.8, 0.15, 0.2))
	for k in int(width / 0.8):
		glyph(glow, Vector3(-width * 0.5 + 0.5 + k * 0.8, height * 0.5 - 0.45, 0.06), Vector3.RIGHT, Vector3.UP, 0.4)
	pop()


## Знак (0..3) на стене с номером колонны (засечки над ним) — подсказка испытания рун.
func _sn_clue(c: Vector3, w: Vector3, sym: int, numeral: int) -> void:
	var bx := Vector3.UP.cross(-w).normalized()
	push(Transform3D(Basis(bx, Vector3.UP, -w), c - w * 0.02))
	m("marble").box(Vector3(0, 0, -0.1), Vector3(2.4, 3.2, 0.2))
	m("stone_dark").box(Vector3(0, -0.3, 0), Vector3(1.9, 1.9, 0.1))
	for k in numeral:
		m("rune_glow").box(Vector3((k - (numeral - 1) * 0.5) * 0.3, 1.15, 0.02), Vector3(0.1, 0.45, 0.04))
	pop()
	_vd_symbol("magic_blue", sym, c - w * 0.08 + Vector3(0, -0.3, 0), -w, 1.6)


# ---------------------------------------------------------------- расстановка

func _vd_objects() -> void:
	_sn_nav()
	var lore := _group(vd_root, "Lore")
	var pz := _group(vd_root, "Puzzles")
	var en := _group(vd_root, "Enemies")
	var it := _group(vd_root, "Items")
	var enc := _group(vd_root, "Encounters")
	_sn_area1(lore)
	_sn_area2(lore, en, it)
	_sn_area3(lore, pz)
	_sn_area4(lore, enc, it)
	_sn_area5(lore, pz)
	_sn_area6(lore, pz, en, it)
	_sn_area7(lore, it)
	_sn_area8(lore, it)
	var cp := _group(vd_root, "Checkpoints")
	for e: Array in [["Entrance", Vector2i(27, 1), "Древние врата Святилища"], ["Awakening", Vector2i(27, 8), "Зал Пробуждения"],
			["Storage", Vector2i(20, 9), "Забытые залы: кладовая"], ["Bridge", Vector2i(14, 13), "Зал сломанного моста"],
			["BridgeWest", Vector2i(8, 15), "Западный берег"], ["Trial", Vector2i(8, 19), "Испытание рун"],
			["GuardianGate", Vector2i(12, 21), "Зал стражей"], ["Mechanism", Vector2i(22, 21), "Зал древнего механизма"],
			["Maze", Vector2i(38, 22), "Лабиринт Корней"], ["Courtyard", Vector2i(42, 22), "Двор разбитого круга"],
			["ChasmEast", Vector2i(49, 25), "Над пропастью"], ["Fountain", Vector2i(41, 25), "Источник лабиринта"],
			["Prep", Vector2i(46, 34), "Комната подготовки"], ["ArenaGate", Vector2i(37, 34), "Врата арены"]]:
		_sn_checkpoint(cp, e[0], e[1], e[2])


func _wpos(c: Vector2i, d: Vector2i, inset: float, dy: float = 0.0, along: float = 0.0) -> Vector3:
	var w := _wd(d)
	return _cp(c) + w * inset + Vector3(absf(w.z), 0, absf(w.x)) * along + Vector3(0, dy, 0)


func _face_in(d: Vector2i) -> float:
	var w := _wd(d)
	return atan2(-w.x, -w.z)


# ---- 1. Древние врата и Зал Пробуждения

func _sn_area1(lore: Node3D) -> void:
	var g := _group(vd_root, "Area1_Entrance")
	_wm(g, "EntranceDecor", _sn_draw_entrance)
	var y19 := _ly(19)
	for e: Array in [[-9.0, 80.0], [9.0, 100.0]]:
		var hinge := Vector3(e[0], y19, VD_Z0 - 0.6)
		var yaw := deg_to_rad(e[1])
		var dir := Vector3(cos(yaw), 0, -sin(yaw))
		_wc(hinge + dir * 4.25 + Vector3(0, 8.5, 0), Vector3(8.5, 17.0, 0.8), Basis(Vector3.UP, yaw))
	_sn_lore_wall(lore, "Lore_Entrance", Vector2i(26, 2), Vector2i(-1, 0), 0.0,
		"«Святилище Бездны. Входящий пройдёт три испытания — разума, силы и духа. Лишь достойный предстанет перед Стражем.»")
	_sn_lore_wall(lore, "Lore_Explorer", Vector2i(25, 10), Vector2i(0, 1), 0.0,
		"Дневник исследователя: «Мы спустились за легендой о Сердце Бездны. Двери внизу открываются лишь тем, кто читает знаки на стенах… Пишу при свете последнего факела.»")
	var statue := _shared("broken_statue", mesh_statue_ruin)
	_place(g, statue, _cp(Vector2i(25, 8)), 0.6, 1.5, Vector3(2.4, 2.0, 2.4), 0.6)
	_place(g, statue, _cp(Vector2i(29, 10)), 2.8, 1.5, Vector3(2.4, 2.0, 2.4), 0.6)
	var guard := _shared("guardian_statue", mesh_guardian)
	_place(g, guard, _cp(Vector2i(24, 7)) + Vector3(-0.5, 0, 0), PI * 0.5, 0.75, Vector3(6.0, 2.0, 6.0), 1.0)
	_place(g, guard, _cp(Vector2i(30, 7)) + Vector3(0.5, 0, 0), -PI * 0.5, 0.75, Vector3(6.0, 2.0, 6.0), 1.0)
	var bones := _shared("bones_0", func() -> ArrayMesh: return mesh_bones(0))
	_place(g, bones, _cp(Vector2i(25, 10)) + Vector3(1.2, 0, 0.8), 0.4, 1.0)
	var rib := _shared("ribcage_0", func() -> ArrayMesh: return mesh_ribcage(0))
	_place(g, rib, _cp(Vector2i(25, 10)) + Vector3(0.2, 0, 0.6), 1.2, 0.5)
	_fx(g, "ash", _cp(Vector2i(27, 8), 6.0), 1.0, 16, 9.0, 120.0)
	_fx(g, "ash", _cp(Vector2i(27, 1), 9.0), 1.0, 12, 9.0, 120.0)
	_light(g, _cp(Vector2i(27, 9), 9.0), Color(1.0, 0.85, 0.6), 2.0, 22.0, 0.0)
	_sn_blue(g, _cp(Vector2i(27, 10), 6.0) + Vector3(0, 0, -1.5), 2.0, 12.0)


func _sn_draw_entrance() -> void:
	var y19 := _ly(19)
	big_door(Vector3(-9.0, y19, VD_Z0 - 0.6), deg_to_rad(80.0), 8.5, 17.0, "stone_dark", "gold", 0.8)
	big_door(Vector3(9.0, y19, VD_Z0 - 0.6), deg_to_rad(100.0), 8.5, 17.0, "stone_dark", "gold", 0.8)
	m("marble").box(Vector3(0, y19 + 18.0, VD_Z0 - 0.4), Vector3(19.0, 1.2, 1.2))
	rng.seed = 4711
	for c: Vector2i in [Vector2i(26, 0), Vector2i(26, 1), Vector2i(26, 2), Vector2i(28, 0), Vector2i(28, 1), Vector2i(28, 2)]:
		var d := Vector2i(-1, 0) if c.x == 26 else Vector2i(1, 0)
		var w := _wd(d)
		for k in 2:
			glyph("rune_glow", _wpos(c, d, 2.47, 4.5 + k * 2.2, -1.2 + k * 2.4), Vector3.UP.cross(-w).normalized(), Vector3.UP, 0.7)
	# Зал Пробуждения: фреска со Стражем, лучи света из трещин свода, упавшая колонна
	_sn_mural(_wpos(Vector2i(27, 10), Vector2i(0, 1), 2.48, 5.5), _wd(Vector2i(0, 1)), 9.0, 6.0, 0, "magic_blue")
	_sn_mural(_wpos(Vector2i(24, 9), Vector2i(-1, 0), 2.48, 5.0), _wd(Vector2i(-1, 0)), 7.0, 4.5, 1)
	var top := _ly(15) + 12.0
	_sn_shaft(_cc(Vector2i(26, 8)) + Vector3(-1.0, top, 0), _cc(Vector2i(26, 8)) + Vector3(1.5, _ly(15), -1.0), 1.0, 2.2)
	_sn_shaft(_cc(Vector2i(28, 9)) + Vector3(0.5, top, 0.5), _cc(Vector2i(28, 9)) + Vector3(2.0, _ly(15), -0.5), 0.8, 1.8)
	var fc := _cp(Vector2i(29, 8))
	push(Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3(0, 0, 1), PI * 0.5), fc + Vector3(0, 0.9, 0)))
	m("marble").cyl(Vector3(0, -2.5, 0), Vector3(0, 2.5, 0), 0.9, 0.85, 8)
	pop()
	_wc(fc + Vector3(0, 0.9, 0), Vector3(5.0, 1.8, 1.8), Basis(Vector3.UP, 0.7 + PI * 0.5))
	draw_rock("marble", fc + Vector3(2.8, 0.3, 1.2), 0.6, 0.7, 4801, 6, 3)
	draw_rock("marble", fc + Vector3(-2.4, 0.3, -1.4), 0.5, 0.7, 4802, 6, 3)


# ---- 2. Забытые залы

func _sn_area2(lore: Node3D, en: Node3D, it: Node3D) -> void:
	var g := _group(vd_root, "Area2_ForgottenHalls")
	_wm(g, "HallsDecor", _sn_draw_halls)
	var rack := _shared("sn_rack", _sn_mesh_rack)
	_place(g, rack, _wpos(Vector2i(16, 13), Vector2i(-1, 0), 2.0), PI * 0.5, 1.0, Vector3(2.2, 2.0, 0.6), 0.5)
	_place(g, rack, _wpos(Vector2i(21, 15), Vector2i(1, 0), 2.0), -PI * 0.5, 1.0, Vector3(2.2, 2.0, 0.6), 0.5)
	var equip := _shared("equipment_0", func() -> ArrayMesh: return mesh_equipment(0))
	_place(g, equip, _wpos(Vector2i(18, 15), Vector2i(0, 1), 1.5), PI, 1.0)
	_sn_enemy(en, "Skeleton_Guard1", "skeleton", _cp(Vector2i(17, 13)), PI * 0.5, false)
	_sn_enemy(en, "Skeleton_Guard2", "skeleton", _cp(Vector2i(20, 14)), -PI * 0.5, false)
	_sn_enemy(en, "Skeleton_Guard3", "skeleton", _cp(Vector2i(18, 15)), PI, false)
	_sn_enemy(en, "Skeleton_Bridge", "skeleton", _cp(Vector2i(8, 12)), 0.0, false)
	_sn_lore_wall(lore, "Lore_Storage", Vector2i(19, 7), Vector2i(0, -1), 0.0,
		"Опись кладовой: «Масло для светильников — 40 бочек. Зерно — 12 мешков. Ключи от нижних залов переданы жрецам механизма.»")
	_sn_lore_wall(lore, "Lore_Research", Vector2i(34, 9), Vector2i(0, 1), 0.0,
		"Записки жреца: «Страж Святилища слеп в ярости. Бросаясь вперёд, он сокрушает всё на пути — даже колонны арены. Врезавшись, он оглушён и уязвим.»")
	_sn_chest_wall(it, "Chest_Research", Vector2i(35, 8), Vector2i(1, 0), "амулет исследователя", "maxhp")
	_light(g, _cp(Vector2i(34, 8), 2.2), Color(1.0, 0.75, 0.45), 1.6, 9.0, 0.1)
	var statue := _shared("guardian_statue", mesh_guardian)
	var lay := Basis(Vector3.UP, 0.25) * Basis(Vector3.RIGHT, -PI * 0.5 + 0.12)
	_inst(g, "FallenGiant", statue, Transform3D(lay.scaled(Vector3(0.6, 0.6, 0.6)), _cc(Vector2i(11, 15)) + Vector3(0, _ly(15) - 3.6, 1.0)))


func _sn_draw_halls() -> void:
	rng.seed = 5150
	var y := _ly(15)
	# кладовая: ящики, бочки, мешки и полки вдоль стен
	for c: Vector2i in [Vector2i(17, 7), Vector2i(17, 8), Vector2i(17, 10), Vector2i(21, 7), Vector2i(21, 10), Vector2i(18, 10)]:
		for d in VD_DIRS:
			if _open(c + d):
				continue
			var w := _wd(d)
			var side := Vector3(absf(w.z), 0, absf(w.x))
			var p := _cc(c) + w * 1.9 + Vector3(0, y, 0)
			match (c.x + c.y + d.x) % 3:
				0:
					_crate(p + side * -1.2 + Vector3(0, 0.45, 0), 0.9, rng.randf() * 0.4)
					_crate(p + side * -0.1 + Vector3(0, 0.4, 0), 0.8, rng.randf() * 0.4)
					_crate(p + side * -0.7 + Vector3(0, 1.25, 0), 0.75, rng.randf() * 0.4)
				1:
					for k in 3:
						_barrel(p + side * (-1.4 + k * 0.95))
					_sack(p + side * 1.6 - w * 0.6)
				2:
					m("planks").box(p + Vector3(0, 1.2, 0) + w * 0.2, side * 3.6 + w.abs() * 0.7 + Vector3(0, 0.08, 0))
					m("planks").box(p + Vector3(0, 2.2, 0) + w * 0.2, side * 3.6 + w.abs() * 0.7 + Vector3(0, 0.08, 0))
					for s: float in [-1.0, 1.0]:
						m("beam").box(p + side * s * 1.75 + Vector3(0, 1.25, 0) + w * 0.2, Vector3(0.1, 2.5, 0.1))
					for k in 4:
						m("parchment").box(p + side * (-1.2 + k * 0.7) + Vector3(0, 1.32, 0) + w * 0.1, Vector3(0.35, 0.12, 0.45), Vector3(0, rng.randf(), 0))
						if k % 2 == 0:
							_barrel(p + side * (-1.2 + k * 0.9) + Vector3(0, 2.25, 0) + w * 0.2)
			_wc(p + Vector3(0, 1.0, 0), side * 3.6 + w.abs() * 1.0 + Vector3(0, 2.0, 0))
	# караульная: стол и скамьи
	var t := _cp(Vector2i(19, 13))
	m("planks").box(t + Vector3(0, 0.9, 0), Vector3(3.0, 0.1, 1.3))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			m("beam").box(t + Vector3(sx * 1.3, 0.45, sz * 0.5), Vector3(0.1, 0.9, 0.1))
		m("planks").box(t + Vector3(0, 0.5, sx * 1.2), Vector3(3.0, 0.08, 0.4))
	m("parchment").box(t + Vector3(0.4, 0.96, 0.1), Vector3(0.5, 0.02, 0.4), Vector3(0, 0.3, 0))
	_wc(t + Vector3(0, 0.5, 0), Vector3(3.0, 1.0, 1.4))
	# зал моста: остатки старого обрушенного моста на ряду 12
	for e: Array in [[Vector2i(14, 12), -1.0], [Vector2i(8, 12), 1.0]]:
		var c: Vector2i = e[0]
		var s: float = e[1]
		var edge := _cc(c) + Vector3(s * 3.0, y, 0)
		for k in 3:
			var sl := 1.4
			var p := edge + Vector3(s * (k * sl + sl * 0.5), -0.6 - k * 0.12, 0)
			m("stone_dark").box(p, Vector3(sl - 0.05, 1.1, 3.2), Vector3(0, 0, -s * k * 0.08))
			_wc(p, Vector3(sl - 0.05, 1.1, 3.2))
		draw_rock("stone_dark", edge + Vector3(s * 4.6, -1.4, 0.4), 0.7, 0.8, c.x * 3, 6, 3)
		draw_rock("stone_dark", edge + Vector3(s * 5.4, -2.3, -0.8), 0.6, 0.8, c.x * 5, 6, 3)
	# каменные столбы у нового моста
	for x: int in [8, 14]:
		for sz: float in [-1.0, 1.0]:
			var p := _cc(Vector2i(x, 14)) + Vector3(0, y, sz * 2.4)
			m("stone_dark").box(p + Vector3(0, 1.0, 0), Vector3(0.7, 2.0, 0.7))
			m("rune_glow").box(p + Vector3(0, 1.7, 0), Vector3(0.75, 0.12, 0.75))
			_wc(p + Vector3(0, 1.0, 0), Vector3(0.7, 2.0, 0.7))
	# комната исследователя: стол с картами и книгами
	var r := _cp(Vector2i(34, 8))
	m("planks").box(r + Vector3(0, 0.9, -1.4), Vector3(2.6, 0.1, 1.2))
	for sx: float in [-1.0, 1.0]:
		m("beam").box(r + Vector3(sx * 1.15, 0.45, -1.4), Vector3(0.12, 0.9, 1.0))
	m("parchment").box(r + Vector3(-0.4, 0.96, -1.4), Vector3(1.0, 0.02, 0.7), Vector3(0, 0.15, 0))
	for k in 5:
		m("leather").box(r + Vector3(0.6 + k * 0.12, 1.1, -1.7), Vector3(0.1, 0.32, 0.25))
	_wc(r + Vector3(0, 0.5, -1.4), Vector3(2.6, 1.0, 1.2))
	m("parchment").box(_wpos(Vector2i(33, 8), Vector2i(-1, 0), 2.46, 2.6), Vector3(0.03, 1.6, 2.2))
	m("dark").box(_wpos(Vector2i(33, 8), Vector2i(-1, 0), 2.44, 2.6), Vector3(0.03, 1.2, 0.05))


# ---- 3. Испытание рун

func _sn_area3(lore: Node3D, pz: Node3D) -> void:
	var y := _ly(13)
	var target := PackedInt32Array([1, 3, 0, 2])
	var start := [3, 1, 2, 0]
	var trial := _vd_puzzle(pz, "RuneTrial", "match", "Руны сошлись! Пол дрожит, по стенам бежит энергия — дверь медленно открывается.")
	trial.set("target", target)
	trial.set("shake", 0.55)
	trial.set("door_time", 5.5)
	var cx := _cc(Vector2i(8, 22)).x
	var z := _cc(Vector2i(8, 22)).z
	for i in 4:
		_sn_rune_pillar(trial, "Pillar%d" % (i + 1), Vector3(cx - 10.5 + 7.0 * i, y, z), start[i], i + 1)
	_vd_lever(trial, "ResetLever", Vector2i(5, 23), Vector2i(-1, 0), 0)
	_vd_sign(trial, Vector2i(5, 23), Vector2i(-1, 0), "Рычаг сброса")
	_vd_door(trial, "Door", Vector2i(11, 21), Vector2i(1, 0), false)
	var fx := Node3D.new()
	fx.name = "OnSolved"
	trial.add_child(fx)
	_wm(fx, "EnergyLines", _sn_draw_trial_energy)
	for i in 4:
		_sn_blue(fx, Vector3(cx - 10.5 + 7.0 * i, y + 4.2, z), 2.5, 9.0)
	_wm(trial, "Clues", _sn_draw_trial_clues)
	_sn_lore_wall(lore, "Lore_Trial", Vector2i(6, 19), Vector2i(0, -1), 0.0,
		"«Четыре колонны — четыре стены. Каждая стена хранит знак своей колонны: засечки над знаком — её номер. Ошибся — потяни рычаг сброса.»")


func _sn_draw_trial_clues() -> void:
	var y := _ly(13)
	_sn_clue(_wpos(Vector2i(5, 21), Vector2i(-1, 0), 2.48, 4.6), _wd(Vector2i(-1, 0)), 1, 1)
	_sn_clue(_wpos(Vector2i(11, 23), Vector2i(1, 0), 2.48, 4.6), _wd(Vector2i(1, 0)), 3, 2)
	_sn_clue(_wpos(Vector2i(6, 23), Vector2i(0, 1), 2.48, 4.6), _wd(Vector2i(0, 1)), 0, 3)
	_sn_clue(_wpos(Vector2i(10, 19), Vector2i(0, -1), 2.48, 4.6), _wd(Vector2i(0, -1)), 2, 4)
	# узор на полу между колоннами
	var c := _cc(Vector2i(8, 22)) + Vector3(0, y + 0.03, 0)
	m("marble").box(c, Vector3(26.0, 0.04, 3.2))
	ring_tube("rune_glow", c + Vector3(0, 0.02, 0), Vector3.RIGHT, Vector3(0, 0, 1), 1.4, 0.05, 24, 4)


func _sn_draw_trial_energy() -> void:
	for c: Vector2i in vd_cells:
		if vd_cells[c]["z"] != "trial" or _t(c) != "f":
			continue
		var y := _ly(13)
		for d in VD_DIRS:
			if _open(c + d):
				continue
			var w := _wd(d)
			var side := Vector3(absf(w.z), 0, absf(w.x))
			for h: float in [1.4, 7.0]:
				m("magic_blue").box(_cc(c) + w * 2.47 + Vector3(0, y + h, 0), side * 6.0 + w.abs() * 0.06 + Vector3(0, 0.12, 0))
			m("magic_blue").box(_cc(c) + w * 2.47 + Vector3(0, y + 4.2, 0) + side * 2.9, side * 0.12 + w.abs() * 0.06 + Vector3(0, 5.6, 0))
	var a := _cc(Vector2i(8, 22)) + Vector3(0, _ly(13) + 0.06, 0)
	m("magic_blue").box(a + Vector3(9.0, 0, 3.0), Vector3(12.0, 0.04, 0.16))


# ---- 4. Зал стражей

func _sn_area4(lore: Node3D, encs: Node3D, it: Node3D) -> void:
	var enc := Node3D.new()
	enc.name = "GuardianHall"
	enc.set_script(load(SDIR + "dungeon_encounter.gd"))
	enc.set("start_text", "Двери захлопнулись! Каменные стражи пробуждаются!")
	enc.set("clear_text", "Стражи повержены. Путь к залу механизма открыт.")
	encs.add_child(enc)
	var y := _ly(13)
	var x0 := VD_X0 + VD_CELL * 15
	var x1 := VD_X0 + VD_CELL * 21
	var z0 := VD_Z0 - VD_CELL * 18
	var z1 := VD_Z0 - VD_CELL * 25
	_sn_area(enc, "Trigger", Vector3((x0 + x1) * 0.5, y + 2.5, (z0 + z1) * 0.5), Vector3(x1 - x0, 5.0, z0 - z1))
	var es := Node3D.new()
	es.name = "Enemies"
	enc.add_child(es)
	var center := _cp(Vector2i(17, 21))
	var k := 0
	for c: Vector2i in [Vector2i(15, 19), Vector2i(19, 19), Vector2i(15, 23), Vector2i(19, 23)]:
		var p := _cp(c)
		var dir := center - p
		k += 1
		_sn_enemy(es, "Guardian%d" % k, "guardian", p, atan2(dir.x, dir.z), true)
	_sn_door(enc, "EntryDoor", Vector2i(13, 21), Vector2i(1, 0), true)
	_sn_door(enc, "ExitDoor", Vector2i(20, 21), Vector2i(1, 0), false, "Дверь не поддаётся. Её держит сила стражей.")
	var g := _group(vd_root, "Area4_Guardians")
	_wm(g, "GuardianDecor", _sn_draw_guardians)
	var statue := _shared("guardian_statue", mesh_guardian)
	for c: Vector2i in [Vector2i(14, 18), Vector2i(20, 18), Vector2i(14, 24), Vector2i(20, 24)]:
		var p := _cp(c) + Vector3(signf(c.x - 17) * 0.6, 0, -signf(c.y - 21) * 0.6)
		var dir := center - p
		_place(g, statue, p, atan2(dir.x, dir.z), 0.55, Vector3(6.0, 2.0, 6.0), 1.0)
	_sn_chest_wall(it, "Chest_Guardians", Vector2i(17, 24), Vector2i(0, 1), "сердце стража", "maxhp")
	_sn_lore_wall(lore, "Lore_Guardians", Vector2i(12, 21), Vector2i(0, -1), 0.0,
		"«Здесь стоят поклявшиеся охранять путь. Они проснутся, едва чужак ступит в их круг. Двери не откроются, пока стражи не падут.»")
	_light(g, center + Vector3(0, 10.0, 0), Color(1.0, 0.55, 0.3), 2.5, 26.0, 0.05)


func _sn_draw_guardians() -> void:
	var c := _cp(Vector2i(17, 21))
	var top := _ly(13) + 12.0
	m("marble").cyl(c, c + Vector3(0, 0.08, 0), 7.0, 7.0, 24)
	ring_tube("rune_glow", c + Vector3(0, 0.1, 0), Vector3.RIGHT, Vector3(0, 0, 1), 7.0, 0.08, 40, 4)
	ring_tube("rune_glow", c + Vector3(0, 0.1, 0), Vector3.RIGHT, Vector3(0, 0, 1), 3.0, 0.06, 28, 4)
	for k in 8:
		var a := TAU * k / 8.0
		glyph("rune_glow", c + Vector3(cos(a) * 5.0, 0.1, sin(a) * 5.0), Vector3(-sin(a), 0, cos(a)), Vector3(cos(a), 0, sin(a)), 1.0)
	for k in 4:
		var a := TAU * k / 4.0 + PI * 0.25
		var low := c + Vector3(cos(a) * 6.5, 0.2, sin(a) * 6.5)
		m("iron").box(low, Vector3(0.6, 0.4, 0.6))
		big_chain(Vector3(low.x, top, low.z) + Vector3(cos(a), 0, sin(a)) * 2.0, low + Vector3(0, 0.3, 0), 0.8, 0.1, 0.5)
	for cc: Vector2i in [Vector2i(15, 19), Vector2i(19, 19), Vector2i(15, 23), Vector2i(19, 23)]:
		m("stone_dark").box(_cp(cc) + Vector3(0, 0.05, 0), Vector3(2.4, 0.1, 2.4))


# ---- 5. Зал древнего механизма

func _sn_area5(lore: Node3D, pz: Node3D) -> void:
	var y := _ly(13)
	var M := _cp(Vector2i(27, 21))
	var mech := Node3D.new()
	mech.name = "Mechanism"
	mech.set_script(load(SDIR + "dungeon_mechanism.gd"))
	mech.set("done_text", "Все три источника пробуждены! Механизм вращается, руны вспыхивают — врата медленно открываются.")
	pz.add_child(mech)
	var machine := Node3D.new()
	machine.name = "Machine"
	machine.position = M + Vector3(0, 1.4, 0)
	mech.add_child(machine)
	for k in 3:
		var r := 2.3 - k * 0.45
		var ring := Node3D.new()
		ring.name = "Ring%d" % k
		ring.position = Vector3(0, k * 0.55, 0)
		ring.rotation = Vector3(0.25 * (k - 1), 0, 0.18 * k)
		machine.add_child(ring)
		_inst(ring, "Mesh", _shared("sn_machine_ring_%d" % k, func() -> ArrayMesh: return _sn_mesh_machine_ring(r, k)), Transform3D.IDENTITY)
	var names := ["PlateTrial", "MirrorTrial", "CoreTrial"]
	for i in 3:
		var a := PI * 0.5 + TAU * i / 3.0
		var slot := Node3D.new()
		slot.name = "Slot_" + names[i]
		slot.position = M + Vector3(cos(a) * 4.2, 0, sin(a) * 4.2)
		mech.add_child(slot)
		_inst(slot, "Crystal", _shared("crystals_blue_s", func() -> ArrayMesh: return mesh_crystals(2, "crystal_blue")), T(Vector3(0, 1.7, 0), 0.0, 0.8))
		var l := OmniLight3D.new()
		l.light_color = Color(0.4, 0.65, 1.0)
		l.light_energy = 2.2
		l.omni_range = 8.0
		l.position = Vector3(0, 2.4, 0)
		slot.add_child(l)
	var runes := Node3D.new()
	runes.name = "Runes"
	mech.add_child(runes)
	_wm(runes, "RuneGlow", _sn_draw_mech_runes)
	_sn_blue(runes, M + Vector3(0, 7.0, 0), 4.0, 30.0)
	_vd_door(mech, "Door", Vector2i(31, 22), Vector2i(1, 0), false)
	var g := _group(vd_root, "Area5_Mechanism")
	_wm(g, "MechanismDecor", _sn_draw_mech)
	_wcyl(M, 1.1, 2.5)
	for i in 3:
		var a := PI * 0.5 + TAU * i / 3.0
		_wcyl(M + Vector3(cos(a) * 4.2, 0, sin(a) * 4.2), 1.2, 0.8)
	# а) нажимные плиты: порядок знаков — на южной стене, бороздки в полу ведут от плиты к плите
	var plates := _vd_puzzle(pz, "PlateTrial", "sequence", "Плиты легли по пути знаков — первый источник энергии пробуждён!")
	plates.set("feeds", NodePath("../Mechanism"))
	plates.set("shake", 0.3)
	var order := [2, 0, 3, 1]
	var spots := [Vector2i(24, 20), Vector2i(26, 20), Vector2i(24, 22), Vector2i(26, 22)]
	for i in 4:
		_sn_plate(plates, "Plate%d" % (i + 1), _cp(spots[i]), i, order.find(i) + 1)
	# б) зеркала: луч из излучателя у восточной стены нужно довести до кристалла на механизме
	var mirrors := _vd_puzzle(pz, "MirrorTrial", "beam", "Луч коснулся сердца механизма — второй источник энергии пробуждён!")
	mirrors.set("feeds", NodePath("../Mechanism"))
	mirrors.set("shake", 0.3)
	_sn_mirror(mirrors, "Mirror1", _cp(Vector2i(29, 19)), 0)
	_sn_mirror(mirrors, "Mirror2", _cp(Vector2i(29, 23)), 1)
	_sn_mirror(mirrors, "Mirror3", _cp(Vector2i(27, 23)), 2)
	var wall_x := VD_X0 + VD_CELL * 32 - 0.5
	var ez := _cc(Vector2i(31, 19)).z
	_place(g, _shared("sn_emitter", _sn_mesh_emitter), Vector3(wall_x, y + 1.75, ez), -PI * 0.5)
	var beam := Node3D.new()
	beam.name = "Emitter"
	beam.set_script(load(SDIR + "dungeon_beam.gd"))
	beam.position = Vector3(wall_x - 1.3, y + 1.75, ez)
	beam.rotation.y = PI * 0.5
	mirrors.add_child(beam)
	var rec := StaticBody3D.new()
	rec.name = "Receiver"
	rec.collision_layer = 4
	rec.collision_mask = 0
	rec.set_meta("receiver", true)
	rec.position = M + Vector3(0, 1.75, 0)
	var rs := CollisionShape3D.new()
	rs.name = "Shape"
	var sp := SphereShape3D.new()
	sp.radius = 0.7
	rs.shape = sp
	rec.add_child(rs)
	_inst(rec, "Crystal", _shared("sn_receiver", _sn_mesh_receiver), Transform3D.IDENTITY)
	mirrors.add_child(rec)
	# в) спрятанный источник: жила энергии в полу уходит в северную стену к треснувшему камню
	var se := _vd_puzzle(pz, "SecretEnergy", "secret", "Стена отъехала — за ней древний источник энергии!")
	_vd_stone(se, "Stone", _vd_wall_pos(Vector2i(26, 24), Vector2i(0, 1), 1.7))
	_vd_door(se, "SecretWall", Vector2i(27, 24), Vector2i(0, 1), true)
	var core := _vd_puzzle(pz, "CoreTrial", "all", "Источник пробуждён — третий поток энергии течёт к механизму!")
	core.set("feeds", NodePath("../Mechanism"))
	core.set("shake", 0.3)
	var cn := _sn_interact(core, "Core", "core", _cp(Vector2i(27, 27)), PI)
	_inst(cn, "Base", _shared("sn_core", _sn_mesh_core), Transform3D.IDENTITY)
	var cg := Node3D.new()
	cg.name = "Glow"
	cn.add_child(cg)
	_inst(cg, "Crystal", _shared("sn_core_glow", _sn_mesh_core_glow), Transform3D.IDENTITY)
	_sn_blue(cg, Vector3(0, 2.0, 0), 3.0, 10.0)
	_wcyl(_cp(Vector2i(27, 27)), 1.0, 0.9)
	_light(g, _cp(Vector2i(27, 26), 4.0), Color(0.6, 0.7, 1.0), 1.2, 8.0, 0.0)
	_sn_lore_wall(lore, "Lore_Mechanism", Vector2i(23, 19), Vector2i(-1, 0), 0.0,
		"«Механизм оживёт от трёх источников: шагов по пути знаков, света, отражённого к его сердцу, и энергии, что течёт под полом.»")
	_sn_lore_wall(lore, "Lore_Plates", Vector2i(23, 18), Vector2i(0, -1), 0.0,
		"«Путь знаков начертан на южной стене — слева направо. Ступай по плитам в том же порядке: бороздки в полу ведут от плиты к плите.»")
	_sn_lore_wall(lore, "Lore_Mirrors", Vector2i(31, 20), Vector2i(1, 0), 0.0,
		"«Поверни зеркала (клавиша E), чтобы свет излучателя коснулся кристалла на сердце механизма.»")
	_sn_lore_wall(lore, "Lore_Energy", Vector2i(28, 24), Vector2i(0, 1), 0.0,
		"«Жила энергии уходит в северную стену и обрывается у треснувшего камня.»")
	_sn_blue(g, _cp(Vector2i(29, 21), 6.0), 1.4, 16.0)
	_sn_blue(g, _cp(Vector2i(24, 21), 6.0), 1.4, 16.0)


func _sn_draw_mech() -> void:
	var M := _cp(Vector2i(27, 21))
	m("stone_dark").cyl(M, M + Vector3(0, 0.5, 0), 2.6, 2.4, 16)
	m("marble").cyl(M + Vector3(0, 0.5, 0), M + Vector3(0, 0.9, 0), 2.0, 1.8, 16)
	ring_tube("gold", M + Vector3(0, 0.52, 0), Vector3.RIGHT, Vector3(0, 0, 1), 2.42, 0.06, 32, 4)
	m("iron").cyl(M + Vector3(0, 0.9, 0), M + Vector3(0, 1.1, 0), 0.5, 0.45, 10)
	for i in 3:
		var a := PI * 0.5 + TAU * i / 3.0
		var p := M + Vector3(cos(a) * 4.2, 0, sin(a) * 4.2)
		m("stone_dark").cyl(p, p + Vector3(0, 1.2, 0), 0.8, 0.6, 8)
		m("gold").cyl(p + Vector3(0, 1.2, 0), p + Vector3(0, 1.3, 0), 0.65, 0.65, 8)
		m("crystal_blue").box((p + M) * 0.5 + Vector3(0, 0.02, 0), Vector3(0.12, 0.03, 4.0), Vector3(0, atan2((M - p).x, (M - p).z), 0))
	# путь знаков на южной стене: знаки слева направо и засечки-номера
	var order := [2, 0, 3, 1]
	var wc := _wpos(Vector2i(24, 18), Vector2i(0, -1), 2.48, 4.5, 3.0)
	var w := _wd(Vector2i(0, -1))
	var bx := Vector3.UP.cross(-w).normalized()
	push(Transform3D(Basis(bx, Vector3.UP, -w), wc))
	m("marble").box(Vector3(0, 0, -0.1), Vector3(10.0, 3.6, 0.2))
	for i in 4:
		for k in i + 1:
			m("rune_glow").box(Vector3(-3.6 + i * 2.4 + (k - i * 0.5) * 0.26, 1.35, 0.02), Vector3(0.09, 0.4, 0.04))
	pop()
	for i in 4:
		_vd_symbol("rune_glow", order[i], wc + bx * (-3.6 + i * 2.4) - w * 0.08 + Vector3(0, -0.2, 0), -w, 1.5)
	# бороздки в полу: от плиты к плите в верном порядке
	var spots := {2: Vector2i(24, 22), 0: Vector2i(24, 20), 3: Vector2i(26, 22), 1: Vector2i(26, 20)}
	for i in 3:
		var a: Vector3 = _cp(spots[order[i]]) + Vector3(0, 0.02, 0)
		var b: Vector3 = _cp(spots[order[i + 1]]) + Vector3(0, 0.02, 0)
		var mid := (a + b) * 0.5
		var dv := b - a
		m("gold").box(mid, Vector3(0.1, 0.03, dv.length() - 2.4), Vector3(0, atan2(dv.x, dv.z), 0))
		m("gold").box(mid + (b - a).normalized() * 0.6, Vector3(0.5, 0.03, 0.1), Vector3(0, atan2(dv.x, dv.z) + 0.6, 0))
		m("gold").box(mid + (b - a).normalized() * 0.6, Vector3(0.5, 0.03, 0.1), Vector3(0, atan2(dv.x, dv.z) - 0.6, 0))
	# жила энергии в полу к северной стене
	var top := _cp(Vector2i(27, 24))
	m("crystal_blue").box((M + top) * 0.5 + Vector3(0.6, 0.02, -1.5), Vector3(0.16, 0.03, 15.0))
	for k in 5:
		m("dark").box(M + Vector3(0.6 + (k % 2) * 0.3, 0.025, -3.5 - k * 2.4), Vector3(0.5, 0.02, 0.05), Vector3(0, 0.5 * (k % 2 * 2 - 1), 0))


func _sn_draw_mech_runes() -> void:
	var M := _cp(Vector2i(27, 21))
	ring_tube("magic_blue", M + Vector3(0, 0.05, 0), Vector3.RIGHT, Vector3(0, 0, 1), 6.0, 0.08, 40, 4)
	ring_tube("magic_blue", M + Vector3(0, 0.05, 0), Vector3.RIGHT, Vector3(0, 0, 1), 7.2, 0.05, 44, 4)
	rng.seed = 2626
	for k in 12:
		var a := TAU * k / 12.0
		glyph("magic_blue", M + Vector3(cos(a) * 6.6, 0.06, sin(a) * 6.6), Vector3(-sin(a), 0, cos(a)), Vector3(cos(a), 0, sin(a)), 0.9)
	for c: Vector2i in vd_cells:
		if vd_cells[c]["z"] != "mech" or _t(c) != "f":
			continue
		for d in VD_DIRS:
			if _open(c + d):
				continue
			var w := _wd(d)
			var side := Vector3(absf(w.z), 0, absf(w.x))
			m("magic_blue").box(_cc(c) + w * 2.47 + Vector3(0, _ly(13) + 9.5, 0), side * 6.0 + w.abs() * 0.06 + Vector3(0, 0.14, 0))
			glyph("magic_blue", _wpos(c, d, 2.46, 6.0), Vector3.UP.cross(-w).normalized(), Vector3.UP, 1.1)


# ---- 6. Лабиринт Корней

func _sn_area6(lore: Node3D, pz: Node3D, en: Node3D, it: Node3D) -> void:
	var g := _group(vd_root, "Area6_Labyrinth")
	_wm(g, "LabyrinthDecor", _sn_draw_maze)
	# срезка: дверь открывается рычагом только со стороны зала павшего стража
	var sc := _vd_puzzle(pz, "Shortcut", "all", "Засов отодвинут — короткий путь ко двору открыт.")
	_vd_lever(sc, "Lever", Vector2i(43, 25), Vector2i(-1, 0), 0)
	_sn_door(sc, "Door", Vector2i(43, 24), Vector2i(0, -1), false, "Заперто. Засов — с другой стороны.")
	# тайник 1: сокровищница Хранителя за ликом на фреске
	var sv := _vd_puzzle(pz, "SecretVault", "secret", "Камень ушёл в стену — тайная сокровищница Хранителя!")
	_vd_stone(sv, "Stone", _vd_wall_pos(Vector2i(39, 20), Vector2i(-1, 0), 1.7))
	_vd_door(sv, "SecretWall", Vector2i(39, 19), Vector2i(-1, 0), true)
	_sn_chest_wall(it, "Chest_Vault", Vector2i(36, 18), Vector2i(-1, 0), "клинок Хранителя", "damage", true)
	# тайник 2: святыня с артефактом за кристальным залом
	var ss := _vd_puzzle(pz, "SecretShrine", "secret", "Кристаллы вспыхнули, стена раскрылась — древняя святыня!")
	_vd_stone(ss, "Stone", _vd_wall_pos(Vector2i(47, 17), Vector2i(1, 0), 1.7))
	_vd_door(ss, "SecretWall", Vector2i(47, 16), Vector2i(1, 0), true)
	_sn_chest_wall(it, "Chest_Shrine", Vector2i(50, 16), Vector2i(1, 0), "амулет Бездны", "maxhp", true)
	_sn_blue(g, _cp(Vector2i(50, 16), 3.5), 2.5, 12.0)
	_sn_blue(g, _cp(Vector2i(36, 18), 3.0) + Vector3(2.0, 0, -2.0), 1.6, 10.0)
	# тупик с сундуком и останками
	_sn_chest_wall(it, "Chest_DeadEnd", Vector2i(39, 17), Vector2i(-1, 0), "кошель с золотом", "")
	_place(g, _shared("bones_1", func() -> ArrayMesh: return mesh_bones(1)), _cp(Vector2i(39, 17)) + Vector3(0.5, 0, 1.6), 1.0, 1.0)
	# источник
	_sn_fountain(it, "Fountain_Maze", _cp(Vector2i(40, 27)))
	# павший страж
	_place(g, _shared("broken_statue", mesh_statue_ruin), _cp(Vector2i(46, 27)), 0.9, 1.8, Vector3(2.4, 2.0, 2.4), 0.6)
	# кристальный зал: кристаллы тянутся к восточной стене (к святыне)
	var cr: Array[ArrayMesh] = []
	for v in 3:
		cr.append(_shared("crystals_blue_%d" % v, func() -> ArrayMesh: return mesh_crystals(v + 4, "crystal_blue")))
	var k := 0
	for c: Vector2i in [Vector2i(45, 15), Vector2i(45, 17), Vector2i(46, 15), Vector2i(46, 17), Vector2i(47, 15), Vector2i(47, 17)]:
		for d in VD_DIRS:
			if _open(c + d):
				continue
			var p := _wpos(c, d, 1.9, 0.0, -1.0 + (k % 3))
			_place(g, cr[k % 3], p, 0.0, 1.0 + 0.25 * (k % 2))
			k += 1
	_place(g, cr[0], _wpos(Vector2i(47, 16), Vector2i(1, 0), 1.2, 0.0, 1.8), 0.0, 1.6)
	_sn_blue(g, _cp(Vector2i(46, 16), 3.0), 3.0, 16.0)
	_sn_blue(g, _cp(Vector2i(47, 16), 2.0) + Vector3(2.0, 0, 0), 2.0, 7.0)
	# враги
	_sn_enemy(en, "Skeleton_Roots", "skeleton", _cp(Vector2i(42, 18)), PI, false)
	_sn_enemy(en, "Skeleton_Crystal", "skeleton", _cp(Vector2i(46, 16)), PI, false)
	_sn_enemy(en, "Skeleton_Chasm", "skeleton", _cp(Vector2i(49, 23)), PI, false)
	_sn_enemy(en, "Skeleton_Statue", "skeleton", _cp(Vector2i(45, 28)), 0.0, false)
	_sn_lore_wall(lore, "Lore_Maze", Vector2i(40, 22), Vector2i(0, -1), 0.0,
		"«Лабиринт Корней. Помни ориентиры: разбитый круг, коридор корней, кристальный зал, источник и павший страж.»")
	_sn_lore_wall(lore, "Lore_Face", Vector2i(39, 20), Vector2i(1, 0), 0.0,
		"«Лик Хранителя смотрит на запад. Его сокровища там, куда устремлён его взгляд.»")
	_sn_lore_wall(lore, "Lore_Crystals", Vector2i(45, 15), Vector2i(0, -1), 0.0,
		"«Кристаллы тянутся к святыне, как цветы к солнцу. Ищи треснувший камень там, куда они указывают.»")
	_fx(g, "ash", _cp(Vector2i(42, 22), 6.0), 1.0, 14, 9.0, 100.0)
	_light(g, _cp(Vector2i(42, 22), 8.0), Color(1.0, 0.85, 0.6), 1.6, 16.0, 0.0)


func _sn_draw_maze() -> void:
	var y := _ly(9)
	rng.seed = 8181
	# двор разбитого круга
	var C := _cp(Vector2i(42, 22))
	m("marble").cyl(C, C + Vector3(0, 0.06, 0), 7.5, 7.5, 28)
	for r: float in [7.3, 5.0, 2.6]:
		for k in 24:
			if rng.randf() < 0.3:
				continue
			var a0 := TAU * k / 24.0
			var p := C + Vector3(cos(a0 + 0.13) * r, 0.08, sin(a0 + 0.13) * r)
			m("gold" if r < 3.0 else "stone_dark").box(p, Vector3(0.2, 0.05, r * 0.24), Vector3(0, -a0, 0))
	for k in 7:
		var a := rng.randf() * TAU
		var p := C + Vector3(cos(a) * rng.randf_range(1.0, 6.5), 0.08, sin(a) * rng.randf_range(1.0, 6.5))
		m("dark").box(p, Vector3(0.06, 0.03, rng.randf_range(1.0, 2.8)), Vector3(0, rng.randf() * PI, 0))
		draw_rock("marble", p + Vector3(0.6, 0.0, 0.3), rng.randf_range(0.2, 0.45), 0.6, 9100 + k, 6, 3)
	m("marble").box(C + Vector3(0, 0.5, 0), Vector3(1.6, 1.0, 1.6), Vector3(0, 0.3, 0.06))
	m("marble").box(C + Vector3(0.9, 0.2, 0.5), Vector3(0.8, 0.4, 0.6), Vector3(0.2, 0.8, 0.3))
	_wc(C + Vector3(0, 0.5, 0), Vector3(1.6, 1.0, 1.6), Basis(Vector3.UP, 0.3))
	_sn_shaft(C + Vector3(-1.0, 10.0, 0.5), C + Vector3(1.0, 0.0, -0.8), 0.9, 2.4)
	# коридор корней: корни по стенам и своду
	for c: Vector2i in [Vector2i(42, 17), Vector2i(42, 18), Vector2i(42, 19), Vector2i(42, 20), Vector2i(41, 17), Vector2i(40, 17), Vector2i(43, 17)]:
		var b := _cc(c) + Vector3(0, y, 0)
		for k in 4:
			var a := rng.randf_range(-2.5, 2.5)
			var s := 1.0 if rng.randf() < 0.5 else -1.0
			var horiz := c.x == 42 and c.y >= 18
			var wall := Vector3(s * 2.4, 0, a) if horiz else Vector3(a, 0, s * 2.4)
			var pts := PackedVector3Array([b + wall + Vector3(0, VD_CORR, 0), b + wall * 0.95 + Vector3(rng.randf_range(-0.5, 0.5), VD_CORR * 0.6, rng.randf_range(-0.5, 0.5)),
				b + wall * 0.9 + Vector3(rng.randf_range(-0.6, 0.6), 1.2, rng.randf_range(-0.6, 0.6)), b + wall * 0.7 + Vector3(0, 0.05, 0)])
			taper("root", pts, rng.randf_range(0.18, 0.32), 0.05, 6)
		for k in 2:
			var p0 := b + Vector3(rng.randf_range(-2.0, 2.0), VD_CORR - 0.1, rng.randf_range(-2.0, 2.0))
			taper("root", PackedVector3Array([p0, p0 + Vector3(rng.randf_range(-1, 1), -1.2, rng.randf_range(-1, 1)), p0 + Vector3(rng.randf_range(-1, 1), -2.2, rng.randf_range(-1, 1))]), 0.14, 0.02, 5)
	# уникальная фреска: лик Хранителя (глаза смотрят на запад, к тайнику)
	_sn_mural(_wpos(Vector2i(39, 19), Vector2i(0, 1), 2.48, 3.6), _wd(Vector2i(0, 1)), 5.0, 5.4, 2, "magic_blue")
	# царапины на западной стене у тупика и рука скелета, тянущаяся к камню
	for k in 4:
		m("dark").box(_wpos(Vector2i(39, 20), Vector2i(-1, 0), 2.47, 1.0 + k * 0.25, 0.8), Vector3(0.03, 0.05, 0.7), Vector3(0.3, 0, 0))
	m("bone").cyl(_cp(Vector2i(39, 20)) + Vector3(-1.2, 0.1, 0.3), _cp(Vector2i(39, 20)) + Vector3(-2.2, 0.3, 0.1), 0.04, 0.03, 5)
	# сокровищница Хранителя: груды золота
	coin_pile(_cp(Vector2i(37, 19)) + Vector3(0, 0, 0), 1.2, 0.5)
	coin_pile(_cp(Vector2i(36, 19)) + Vector3(0.5, 0, 0.5), 0.9, 0.4)
	# святыня: алтарь, свечи из кристаллов
	var S := _cp(Vector2i(50, 16))
	m("marble").box(S + Vector3(-0.5, 0.5, 0), Vector3(1.4, 1.0, 2.6))
	m("gold").box(S + Vector3(-0.5, 1.02, 0), Vector3(1.5, 0.06, 2.7))
	m("crystal_blue").loft([rg(1.05, 0.0, -1, -0.5, 0.0), rg(1.6, 0.25, -1, -0.5, 0.0), rg(2.4, 0.0, -1, -0.5, 0.0)], 6)
	_wc(S + Vector3(-0.5, 0.5, 0), Vector3(1.4, 1.0, 2.6))
	# пропасть: каменные столбы у концов моста
	for x: int in [45, 49]:
		for sz: float in [-1.0, 1.0]:
			var p := _cc(Vector2i(x, 22)) + Vector3(0, y, sz * 2.4)
			m("stone").box(p + Vector3(0, 1.2, 0), Vector3(0.8, 2.4, 0.8))
			m("moss").box(p + Vector3(0, 2.45, 0), Vector3(0.9, 0.12, 0.9))
			_wc(p + Vector3(0, 1.2, 0), Vector3(0.8, 2.4, 0.8))
	# зал павшего стража: обломки
	for k in 6:
		var a := k * 1.1
		draw_rock("stone", _cp(Vector2i(46, 27)) + Vector3(cos(a) * 4.0, 0.2, sin(a) * 4.0), 0.4 + 0.15 * (k % 3), 0.7, 9300 + k, 6, 3)
	# комната источника: плитка и мох
	var F := _cp(Vector2i(40, 27))
	m("marble").cyl(F, F + Vector3(0, 0.04, 0), 4.0, 4.0, 20)
	ring_tube("crystal_blue", F + Vector3(0, 0.06, 0), Vector3.RIGHT, Vector3(0, 0, 1), 3.6, 0.05, 28, 4)


# ---- 7. Последний коридор и комната подготовки

func _sn_area7(lore: Node3D, it: Node3D) -> void:
	var g := _group(vd_root, "Area7_FinalCorridor")
	_wm(g, "FinalDecor", _sn_draw_final)
	_sn_fountain(it, "Fountain_Prep", _cp(Vector2i(47, 34)) + Vector3(0.3, 0, -0.3))
	_sn_boon(it, "Boon_Prep", _wpos(Vector2i(44, 34), Vector2i(0, 1), 2.0), _face_in(Vector2i(0, 1)), "оружие павших героев", "damage")
	_sn_chest_wall(it, "Chest_Prep", Vector2i(47, 33), Vector2i(1, 0), "зелья и бинты", "heal")
	_sn_lore_wall(lore, "Lore_Prep", Vector2i(44, 33), Vector2i(0, -1), 0.0,
		"«Последний привал. Испей из источника и возьми оружие павших. Дальше — Страж Святилища. Помни: колонны арены — твой щит.»")
	var warrior := _shared("sn_warrior", _sn_mesh_warrior)
	var banner := _shared("sn_banner_70", func() -> ArrayMesh: return _sn_mesh_banner(7.0))
	var equip := _shared("equipment_1", func() -> ArrayMesh: return mesh_equipment(1))
	var bowl := _shared("fire_bowl", mesh_fire_bowl)
	for x in range(35, 40):
		var c := Vector2i(x, 34)
		var sd := Vector2i(0, 1) if x % 2 == 0 else Vector2i(0, -1)
		var od := -sd
		_place(g, warrior, _wpos(c, sd, 1.5), _face_in(sd), 1.15, Vector3(1.8, 1.0, 1.6), 0.5)
		_place(g, banner, _wpos(c, od, 2.45, 2.5), _face_in(od))
		if x % 3 == 0:
			_place(g, equip, _wpos(c, od, 1.7, 0.0, 1.8), _face_in(od), 1.0)
	for x: int in [35, 38]:
		for sd: Vector2i in [Vector2i(0, 1), Vector2i(0, -1)]:
			var p := _wpos(Vector2i(x, 34), sd, 1.5, 0.0, 2.3 if sd.y > 0 else -2.3)
			_place(g, bowl, p, 0.0, 1.0, Vector3(1.6, 2.0, 1.6), 1.0)
			_fire(g, p + Vector3(0, 1.5, 0), 1.2 + (0.6 if x == 35 else 0.0), true, 3.5 + (1.5 if x == 35 else 0.0), 16.0)
	for x in range(35, 40):
		_sn_blue(g, _cp(Vector2i(x, 34), 0.6), 0.6 + 0.25 * (40 - x), 7.0)


func _sn_draw_final() -> void:
	rng.seed = 7272
	var y3 := _ly(3)
	# светящаяся дорожка рун ведёт к арене
	for x in range(34, 40):
		var p := _cp(Vector2i(x, 34)) + Vector3(0, 0.03, 0)
		for k in 2:
			m("magic_blue").box(p + Vector3(-1.5 + k * 3.0, 0, 0), Vector3(0.32, 0.03, 0.32), Vector3(0, PI * 0.25, 0))
		for k in 2:
			m("dark").box(p + Vector3(rng.randf_range(-2.5, 2.5), 0.0, rng.randf_range(-2.2, 2.2)), Vector3(0.05, 0.03, rng.randf_range(0.8, 2.0)), Vector3(0, rng.randf() * PI, 0))
	# трещины на стенах
	for x in range(35, 40):
		for sd: Vector2i in [Vector2i(0, 1), Vector2i(0, -1)]:
			if rng.randf() < 0.5:
				m("dark").box(_wpos(Vector2i(x, 34), sd, 2.47, rng.randf_range(2.0, 8.0), rng.randf_range(-2.0, 2.0)), Vector3(0.05, rng.randf_range(1.0, 3.0), 0.03), Vector3(0, 0, rng.randf_range(-0.4, 0.4)))
	# над входом в арену — арка с огненным знаком
	var door := Vector3(VD_X0 + VD_CELL * 34 + 0.6, y3, _cc(Vector2i(34, 34)).z)
	for s: float in [-1.0, 1.0]:
		m("marble").box(door + Vector3(0.6, 5.5, s * 3.0), Vector3(1.4, 11.0, 1.0))
	m("marble").box(door + Vector3(0.6, 11.5, 0), Vector3(1.4, 1.0, 7.0))
	ring_tube("rune_glow", door + Vector3(1.32, 9.0, 0), Vector3(0, 0, 1), Vector3.UP, 1.2, 0.08, 24, 4)
	# комната подготовки: оружейные стойки и ковёр
	var P := (_cp(Vector2i(45, 33)) + _cp(Vector2i(45, 34))) * 0.5
	m("cloth_red").box(P + Vector3(0, 0.02, 0), Vector3(14.0, 0.03, 3.6))
	m("gold").box(P + Vector3(0, 0.025, 0), Vector3(0.1, 0.02, 3.8))
	_sn_shaft(P + Vector3(0, 8.0, 0), P + Vector3(0.6, 0, 0.4), 0.7, 1.8, "shaft_blue")


# ---- 8. Арена Стража и сокровищница

func _sn_area8(lore: Node3D, it: Node3D) -> void:
	var C := _cp(SN_ARENA)
	var arena := Node3D.new()
	arena.name = "Arena"
	arena.set_script(load(SDIR + "dungeon_arena.gd"))
	vd_root.add_child(arena)
	_sn_area(arena, "Trigger", C + Vector3(-2.0, 2.5, 0), Vector3(44.0, 5.0, 52.0))
	var door_dir := Vector3(27.0, 0, -6.0).normalized()
	_sn_enemy(arena, "Boss", "boss", C, atan2(door_dir.x, door_dir.z), true)
	_sn_door(arena, "EntryDoor", Vector2i(34, 34), Vector2i(-1, 0), true)
	_sn_door(arena, "TreasuryDoor", Vector2i(24, 33), Vector2i(1, 0), false, "Сокровищница запечатана, пока Страж жив.")
	var ca := Marker3D.new()
	ca.name = "CamA"
	ca.position = C + door_dir * 21.0 + Vector3(0, 15.0, 0)
	arena.add_child(ca)
	var cb := Marker3D.new()
	cb.name = "CamB"
	cb.position = C + door_dir * 12.0 + Vector3(0, 4.5, 0)
	arena.add_child(cb)
	var pillars := Node3D.new()
	pillars.name = "Pillars"
	arena.add_child(pillars)
	var whole := _shared("sn_pillar_whole", func() -> ArrayMesh: return _sn_mesh_pillar(false))
	var broken := _shared("sn_pillar_broken", func() -> ArrayMesh: return _sn_mesh_pillar(true))
	for k in 4:
		var a := PI * 0.25 + PI * 0.5 * k
		var p := StaticBody3D.new()
		p.name = "Pillar%d" % (k + 1)
		p.set_script(load(SDIR + "dungeon_pillar.gd"))
		p.position = C + Vector3(cos(a) * 11.0, 0, sin(a) * 11.0)
		pillars.add_child(p)
		var w := _inst(p, "Whole", whole, Transform3D.IDENTITY)
		w.visible = true
		var b := Node3D.new()
		b.name = "Broken"
		b.visible = false
		p.add_child(b)
		_inst(b, "Mesh", broken, Transform3D.IDENTITY)
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		var cyl := CylinderShape3D.new()
		cyl.radius = 1.25
		cyl.height = 11.0
		cs.shape = cyl
		cs.position = Vector3(0, 5.5, 0)
		p.add_child(cs)
		var st := CollisionShape3D.new()
		st.name = "Stump"
		var sb := BoxShape3D.new()
		sb.size = Vector3(2.8, 1.6, 2.8)
		st.shape = sb
		st.position = Vector3(0, 0.8, 0)
		p.add_child(st)
	var g := _group(vd_root, "Area8_Arena")
	_wm(g, "ArenaDecor", _sn_draw_arena)
	var col := _shared("sn_column_big_24", func() -> ArrayMesh: return _sn_mesh_column_big(24.0))
	var ent_a := atan2(door_dir.z, door_dir.x)
	for k in 12:
		var a := TAU * k / 12.0 + PI / 12.0
		if absf(wrapf(a - ent_a, -PI, PI)) < 0.4 or absf(wrapf(a - PI, -PI, PI)) < 0.4:
			continue
		_place(g, col, C + Vector3(cos(a) * 22.5, 0, sin(a) * 22.5), -a, 1.0, Vector3(4.2, 24.0, 4.2), 12.0)
	var statue := _shared("guardian_statue", mesh_guardian)
	for a: float in [PI * 0.5, -PI * 0.5, PI * 0.78, -PI * 0.78]:
		var p := C + Vector3(cos(a) * 24.5, 0, sin(a) * 24.5)
		var dir := C - p
		_place(g, statue, p, atan2(dir.x, dir.z), 0.8, Vector3(6.0, 2.0, 6.0), 1.0)
	var bowl := _shared("fire_bowl", mesh_fire_bowl)
	for k in 8:
		var a := TAU * k / 8.0 + PI / 8.0
		var p := C + Vector3(cos(a) * 18.0, 0, sin(a) * 18.0)
		_place(g, bowl, p, a, 1.6, Vector3(2.2, 3.0, 2.2), 1.5)
		_fire(g, p + Vector3(0, 2.4, 0), 2.2, true, 4.0, 22.0)
	_light(g, C + Vector3(0, 18.0, 0), Color(1.0, 0.6, 0.35), 3.0, 45.0, 0.05)
	_sn_blue(g, C + Vector3(0, 3.0, 0), 2.0, 14.0)
	_fx(g, "ash", C + Vector3(0, 12.0, 0), 2.0, 30, 10.0, 160.0)
	# сокровищница
	var tg := _group(vd_root, "Treasury")
	_wm(tg, "TreasuryDecor", _sn_draw_treasury)
	_sn_chest(it, "Chest_Treasury", _cp(Vector2i(22, 33)) + Vector3(-5.2, 0, 0), PI * 0.5, "Сердце Бездны", "maxhp", true)
	_sn_lore_wall(lore, "Lore_End", Vector2i(22, 34), Vector2i(0, 1), 0.0,
		"«Страж пал, и Святилище затихает. Сердце Бездны — твоё. Пусть его свет хранит острова.»")
	_light(tg, _cp(Vector2i(22, 33), 5.0), Color(1.0, 0.8, 0.45), 2.6, 16.0, 0.05)
	_sn_blue(tg, _cp(Vector2i(21, 33), 2.0), 2.0, 8.0)


func _sn_draw_arena() -> void:
	var C := _cp(SN_ARENA)
	rng.seed = 3333
	m("stone_dark").cyl(C, C + Vector3(0, 0.05, 0), 21.0, 21.0, 48)
	m("marble").cyl(C, C + Vector3(0, 0.07, 0), 19.5, 19.5, 48)
	ring_tube("rune_glow", C + Vector3(0, 0.1, 0), Vector3.RIGHT, Vector3(0, 0, 1), 20.2, 0.14, 64, 4)
	ring_tube("rune_glow", C + Vector3(0, 0.1, 0), Vector3.RIGHT, Vector3(0, 0, 1), 20.7, 0.06, 64, 4)
	m("cloth_red").cyl(C + Vector3(0, 0.07, 0), C + Vector3(0, 0.09, 0), 16.5, 16.5, 48, false)
	m("marble").cyl(C + Vector3(0, 0.07, 0), C + Vector3(0, 0.1, 0), 14.5, 14.5, 48)
	ring_tube("magic_blue", C + Vector3(0, 0.12, 0), Vector3.RIGHT, Vector3(0, 0, 1), 5.5, 0.1, 40, 4)
	ring_tube("magic_blue", C + Vector3(0, 0.12, 0), Vector3.RIGHT, Vector3(0, 0, 1), 3.0, 0.07, 32, 4)
	for k in 16:
		var a := TAU * k / 16.0
		m("gold").box(C + Vector3(cos(a) * 10.0, 0.11, sin(a) * 10.0), Vector3(9.0, 0.03, 0.12), Vector3(0, -a, 0))
		glyph("rune_glow", C + Vector3(cos(a) * 17.6, 0.12, sin(a) * 17.6), Vector3(-sin(a), 0, cos(a)), Vector3(cos(a), 0, sin(a)), 1.2)
	# низкий парапет-граница с проходами к входу и сокровищнице
	var door_dir := Vector3(27.0, 0, -6.0).normalized()
	var ent_a := atan2(door_dir.z, door_dir.x)
	for k in 40:
		var a := TAU * (k + 0.5) / 40.0
		if absf(wrapf(a - ent_a, -PI, PI)) < 0.2 or absf(wrapf(a - PI, -PI, PI)) < 0.2:
			continue
		var p := C + Vector3(cos(a) * 21.0, 0.45, sin(a) * 21.0)
		m("marble").box(p, Vector3(0.6, 0.9, 3.2), Vector3(0, -a, 0))
		_wc(p, Vector3(0.6, 0.9, 3.2), Basis(Vector3.UP, -a))
	# цепи под сводом и луч света из окулюса
	for k in 6:
		var a := TAU * k / 6.0
		big_chain(C + Vector3(cos(a) * 8.0, 24.0, sin(a) * 8.0), C + Vector3(cos(a + 0.5) * 12.0, 13.0, sin(a + 0.5) * 12.0), 0.9, 0.12, 2.0)
	ring_tube("gold", C + Vector3(0, 23.5, 0), Vector3.RIGHT, Vector3(0, 0, 1), 4.0, 0.25, 32, 5)
	_sn_shaft(C + Vector3(0, 23.5, 0), C + Vector3(1.5, 0.1, -1.0), 3.0, 5.5, "shaft_blue")
	_sn_shaft(C + Vector3(-6.0, 23.5, 3.0), C + Vector3(-4.0, 0.1, 1.0), 1.0, 2.6)


func _sn_draw_treasury() -> void:
	var T0 := _cp(Vector2i(22, 33))
	for p: Vector3 in [Vector3(-3.0, 0, 3.5), Vector3(2.0, 0, 4.2), Vector3(-2.5, 0, -4.0), Vector3(3.0, 0, -3.5), Vector3(0.0, 0, -5.0)]:
		coin_pile(T0 + p, 1.0, 0.5)
	for k in 4:
		gem("gem_blue" if k % 2 == 0 else "gem_red", T0 + Vector3(-3.0 + k * 1.8, 0.35, 4.6), 0.18)
	m("marble").box(T0 + Vector3(-7.5, 0.4, 0), Vector3(2.0, 0.8, 4.0))
	m("gold").box(T0 + Vector3(-7.5, 0.82, 0), Vector3(2.1, 0.05, 4.1))
	_wc(T0 + Vector3(-7.5, 0.4, 0), Vector3(2.0, 0.8, 4.0))

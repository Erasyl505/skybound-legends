extends "res://Worlds/FireIsland/tools/fire_world.gd"
## Огненный остров, версия с вулканическим данжем. Всё, что строит fire_world.gd, остаётся как было; здесь:
##  • за существующими вратами вулкана тоннель продолжается внутрь — большой подземный данж
##    (входной коридор → первые пещеры → лабиринт → лавовые залы → древние руины → арена босса);
##  • деревья на поверхности расставлены реже и естественнее, без одинаковых моделей рядом.
## Данж собран на сетке: клетка 6 × 6 м, ряды уходят на север (−Z) под вулкан, уровни пола через 3 м.

const VD_CELL := 6.0
const VD_X0 := -165.0
const VD_Z0 := -244.6
const VD_Y0 := -19.5
const VD_STEP := 3.0
const VD_CORR := 7.0
const VD_DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
## Лабиринт: колонки 21..37, ряды 12..20 ('.' — проход).
const VD_MAZE := [
	"##...#....#.....#",
	"..#.##.##.#.###..",
	"#.#....#..#...#.#",
	"#.####.#.####.#.#",
	"#......#......#.#",
	"###.####.####.#.#",
	"#...#....#..#...#",
	"#.###.##.#.##.###",
	"#.....#.....#...#",
]

var vd_cells: Dictionary = {}
var vd_links: Array = []
var vd_root: Node3D
var vd_maze_ends: Array[Vector2i] = []
var vd_rng := RandomNumberGenerator.new()


# ---------------------------------------------------------------- шаги сборки

func w_dungeon() -> void:
	super.w_dungeon()
	var t0 := Time.get_ticks_msec()
	vd_cells = {}
	vd_links = []
	_vd_layout()
	vd_root = Node3D.new()
	vd_root.name = "VolcanoDungeon"
	vd_root.set_script(load(SDIR + "volcano_dungeon.gd"))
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
	stats["dungeon_cells"] = vd_cells.size()
	print("  volcano dungeon: ", Time.get_ticks_msec() - t0, " ms")


# ---------------------------------------------------------------- сетка

func _ly(l: int) -> float:
	return VD_Y0 + VD_STEP * l


func _cc(c: Vector2i) -> Vector3:
	return Vector3(VD_X0 + VD_CELL * c.x + 3.0, 0.0, VD_Z0 - VD_CELL * c.y - 3.0)


func _cp(c: Vector2i, dy: float = 0.0) -> Vector3:
	var p := _cc(c)
	p.y = _ly(int(vd_cells[c]["l"])) + dy
	return p


static func _wd(d: Vector2i) -> Vector3:
	return Vector3(d.x, 0, -d.y)


func _vc(c: Vector2i, t: String, l: int, ch: float, z: String, force: bool = false, u: Vector2i = Vector2i.ZERO) -> void:
	if vd_cells.has(c) and not force:
		return
	vd_cells[c] = {"t": t, "l": l, "ch": ch, "z": z, "u": u}


func _vroom(c0: int, r0: int, w: int, h: int, l: int, ch: float, z: String) -> void:
	for r in range(r0, r0 + h):
		for c in range(c0, c0 + w):
			_vc(Vector2i(c, r), "f", l, ch, z, true)


func _vline(a: Vector2i, b: Vector2i, l: int, ch: float, z: String) -> void:
	var d := Vector2i(signi(b.x - a.x), signi(b.y - a.y))
	var p := a
	while true:
		_vc(p, "f", l, ch, z)
		if p == b:
			break
		p += d


func _vstairs(start: Vector2i, d: Vector2i, l_from: int, l_to: int, ch: float, z: String) -> Vector2i:
	var n := absi(l_to - l_from)
	for k in n:
		var c := start + d * k
		if l_to < l_from:
			_vc(c, "s", l_from - k - 1, ch, z, true, -d)
		else:
			_vc(c, "s", l_from + k, ch, z, true, d)
	return start + d * n


func _vt(c: Vector2i, t: String) -> void:
	vd_cells[c]["t"] = t


func _open(c: Vector2i) -> bool:
	return vd_cells.has(c)


func _t(c: Vector2i) -> String:
	return vd_cells[c]["t"] if vd_cells.has(c) else ""


## Открытый промежуток клетки по высоте у её края в сторону d: (низ, верх).
func _iv(c: Vector2i, d: Vector2i) -> Vector2:
	var cell: Dictionary = vd_cells[c]
	var y := _ly(cell["l"])
	var ch: float = cell["ch"]
	match String(cell["t"]):
		"s":
			return Vector2(y + (VD_STEP if d == cell["u"] else 0.0), y + VD_STEP + ch)
		"lava", "br":
			return Vector2(y - 3.0, y + ch)
	return Vector2(y, y + ch)


## Высота пола у края клетки (NAN — по этому краю не пройти).
func _floor_at(c: Vector2i, d: Vector2i) -> float:
	var cell: Dictionary = vd_cells[c]
	var y := _ly(cell["l"])
	match String(cell["t"]):
		"lava":
			return NAN
		"s":
			if d == cell["u"]:
				return y + VD_STEP
			if d == -(cell["u"] as Vector2i):
				return y
			return NAN
	return y


func _ceil(c: Vector2i) -> float:
	var cell: Dictionary = vd_cells[c]
	return _ly(cell["l"]) + float(cell["ch"]) + (VD_STEP if cell["t"] == "s" else 0.0)


static func _spans(a: Vector2, b: Vector2) -> Array:
	if a.y <= b.x or b.y <= a.x:
		return [a, b]
	var out := []
	if absf(a.x - b.x) > 0.01:
		out.append(Vector2(minf(a.x, b.x), maxf(a.x, b.x)))
	if absf(a.y - b.y) > 0.01:
		out.append(Vector2(minf(a.y, b.y), maxf(a.y, b.y)))
	return out


# ---------------------------------------------------------------- план данжа

func _vd_layout() -> void:
	# 1. Входной коридор: продолжение тоннеля врат (пол 37.5 м, свод 58.5 м), парадная лестница вниз.
	for c in range(26, 29):
		_vc(Vector2i(c, -1), "void", 19, 20.8, "gate", true)
	_vroom(26, 0, 3, 3, 19, 20.8, "gate")
	for c in range(26, 29):
		_vstairs(Vector2i(c, 3), Vector2i(0, 1), 19, 15, 12.0, "gate")
	_vroom(24, 7, 7, 3, 15, 10.0, "gate")
	# 2. Первые пещеры: западный путь (через лавовую трещину) и восточный (пещера с тайником).
	_vline(Vector2i(23, 8), Vector2i(15, 8), 15, VD_CORR, "cave")
	_vc(Vector2i(14, 8), "f", 15, VD_CORR, "cave")
	_vstairs(Vector2i(14, 9), Vector2i(0, 1), 15, 13, VD_CORR, "cave")
	_vroom(11, 11, 9, 5, 13, 10.0, "cave")
	for c: Vector2i in [Vector2i(11, 11), Vector2i(11, 15), Vector2i(19, 15), Vector2i(19, 11), Vector2i(12, 15)]:
		vd_cells.erase(c)
	for r in range(11, 16):
		_vt(Vector2i(17, r), "lava")
	_vt(Vector2i(17, 14), "br")
	_vc(Vector2i(20, 13), "f", 13, VD_CORR, "cave")
	# тайник S2 за потайной стеной к западу от пещеры
	_vline(Vector2i(10, 13), Vector2i(8, 13), 13, 6.0, "cave")
	_vroom(5, 12, 3, 3, 13, 6.0, "cave")
	# восточный путь
	_vline(Vector2i(31, 8), Vector2i(34, 8), 15, VD_CORR, "cave")
	_vroom(35, 5, 6, 6, 15, 9.0, "cave")
	for c: Vector2i in [Vector2i(35, 5), Vector2i(40, 5), Vector2i(40, 10), Vector2i(35, 10)]:
		vd_cells.erase(c)
	_vline(Vector2i(41, 7), Vector2i(42, 7), 15, 6.0, "cave")
	_vroom(43, 6, 3, 3, 15, 6.0, "cave")
	_vstairs(Vector2i(38, 11), Vector2i(0, 1), 15, 13, VD_CORR, "cave")
	_vc(Vector2i(38, 13), "f", 13, VD_CORR, "maze")
	# 3. Лабиринт.
	for r in VD_MAZE.size():
		var row: String = VD_MAZE[r]
		for i in row.length():
			if row[i] == ".":
				_vc(Vector2i(21 + i, 12 + r), "f", 13, VD_CORR, "maze", true)
	# зал четырёх рычагов
	_vc(Vector2i(29, 21), "f", 13, VD_CORR, "maze")
	_vroom(25, 22, 9, 5, 13, 9.0, "ruin")
	# спуск к лавовым залам
	_vc(Vector2i(24, 24), "f", 13, VD_CORR, "lava")
	var nx := _vstairs(Vector2i(23, 24), Vector2i(-1, 0), 13, 9, 8.0, "lava")
	_vline(nx, Vector2i(18, 24), 9, 8.0, "lava")
	# 4. Лавовый зал H1: озеро, каменный мост, остров и движущаяся платформа.
	_vroom(5, 17, 13, 12, 9, 16.0, "lava")
	for r in range(17, 29):
		for c in range(5, 18):
			_vt(Vector2i(c, r), "lava")
	for r in range(21, 26):
		for c in range(16, 18):
			_vt(Vector2i(c, r), "f")
	for c in range(12, 16):
		_vt(Vector2i(c, 23), "br")
	for r in range(22, 25):
		for c in range(10, 12):
			_vt(Vector2i(c, r), "f")
	for r in range(20, 27):
		for c in range(5, 7):
			_vt(Vector2i(c, r), "f")
	vd_links.append([Vector2i(10, 23), Vector2i(6, 23)])
	_vt(Vector2i(5, 27), "f")
	nx = _vstairs(Vector2i(5, 28), Vector2i(0, 1), 9, 6, 9.0, "lava")
	_vc(nx, "f", 6, VD_CORR, "lava")
	_vline(nx + Vector2i(1, 0), Vector2i(11, 31), 6, VD_CORR, "lava")
	# зал платформ H2: извилистый природный мост, остров и платформа к выходу
	_vroom(12, 30, 10, 7, 6, 14.0, "lava")
	for r in range(30, 37):
		for c in range(12, 22):
			_vt(Vector2i(c, r), "lava")
	for r in range(30, 33):
		for c in range(12, 14):
			_vt(Vector2i(c, r), "f")
	for c: Vector2i in [Vector2i(14, 31), Vector2i(15, 31), Vector2i(15, 32), Vector2i(15, 33), Vector2i(16, 33)]:
		_vt(c, "br")
	for r in range(33, 35):
		for c in range(17, 19):
			_vt(Vector2i(c, r), "f")
	_vt(Vector2i(19, 30), "f")
	_vt(Vector2i(20, 30), "f")
	vd_links.append([Vector2i(18, 33), Vector2i(19, 30)])
	_vline(Vector2i(20, 29), Vector2i(20, 27), 6, VD_CORR, "lava")
	_vline(Vector2i(21, 27), Vector2i(37, 27), 6, VD_CORR, "ruin")
	# 5. Древние руины: галерея, зал символов, тайник, зал трёх проходов.
	_vroom(38, 24, 4, 5, 6, 11.0, "ruin")
	_vline(Vector2i(39, 23), Vector2i(39, 22), 6, 6.0, "ruin")
	_vroom(38, 20, 3, 2, 6, 6.0, "ruin")
	_vc(Vector2i(42, 26), "f", 6, VD_CORR, "ruin")
	_vroom(43, 21, 6, 6, 6, 12.0, "ruin")
	_vc(Vector2i(46, 27), "f", 6, VD_CORR, "ruin")
	_vroom(44, 28, 5, 2, 6, 9.0, "ruin")
	_vline(Vector2i(44, 30), Vector2i(44, 31), 6, VD_CORR, "ruin")
	_vline(Vector2i(46, 30), Vector2i(46, 31), 6, VD_CORR, "ruin")
	_vline(Vector2i(48, 30), Vector2i(48, 33), 6, VD_CORR, "ruin")
	_vline(Vector2i(47, 33), Vector2i(42, 33), 6, VD_CORR, "ruin")
	nx = _vstairs(Vector2i(41, 33), Vector2i(-1, 0), 6, 3, 9.0, "arena")
	_vline(nx, Vector2i(34, 33), 3, 9.0, "arena")
	# 6. Арена босса: круглый зал, кольцо лавы, мост от входа.
	var ac := Vector2(29, 33)
	for r in range(28, 39):
		for c in range(24, 35):
			var d2 := Vector2(c, r).distance_squared_to(ac)
			if d2 <= 21.2:
				_vc(Vector2i(c, r), "lava" if d2 > 11.6 else "f", 3, 24.0, "arena", true)
	_vt(Vector2i(33, 33), "br")


# ---------------------------------------------------------------- проверки плана

## Связность (обход в ширину), тупики лабиринта, запас породы над сводом и под полом, карта-картинка.
func _vd_check() -> void:
	var start := Vector2i(27, 0)
	var seen := {start: 0}
	var queue: Array[Vector2i] = [start]
	var links := {}
	for l: Array in vd_links:
		links[l[0]] = l[1]
		links[l[1]] = l[0]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		var nbs: Array = []
		for d in VD_DIRS:
			var n: Vector2i = c + d
			if not _open(n) or _t(n) == "void":
				continue
			var fa := _floor_at(c, d)
			var fb := _floor_at(n, -d)
			if is_nan(fa) or is_nan(fb) or absf(fa - fb) > 0.05:
				continue
			nbs.append(n)
		if links.has(c):
			nbs.append(links[c])
		for n: Vector2i in nbs:
			if not seen.has(n):
				seen[n] = int(seen[c]) + 1
				queue.append(n)
	var walk := 0
	var lost: Array = []
	for c: Vector2i in vd_cells:
		var t := _t(c)
		if t == "lava" or t == "void":
			continue
		walk += 1
		if not seen.has(c):
			lost.append(c)
	print("  dungeon: cells=", vd_cells.size(), " walkable=", walk, " unreachable=", lost, " arena_steps=", seen.get(Vector2i(29, 33), -1))
	# тупики лабиринта (одна открытая соседняя клетка) — места для рычагов и сундука
	vd_maze_ends = []
	for c: Vector2i in vd_cells:
		if vd_cells[c]["z"] != "maze" or c.x < 21 or c.x > 37 or c.y < 12 or c.y > 20:
			continue
		var k := 0
		for d in VD_DIRS:
			if _open(c + d):
				k += 1
		if k == 1:
			vd_maze_ends.append(c)
	vd_maze_ends.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return int(seen.get(a, 0)) > int(seen.get(b, 0)))
	print("  maze dead ends: ", vd_maze_ends)
	# порода над сводом и под полом
	var worst := 1e9
	var worst_c := Vector2i.ZERO
	var worst_r := 1e9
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
		var a := atan2(p.z, p.x)
		var margin := island_r(a) * 0.95 - Vector2(p.x, p.z).length()
		worst_r = minf(worst_r, margin)
	print("  dungeon rock above (min m): ", worst, " at ", worst_c, "  edge margin (m): ", worst_r)
	# карта сверху (для проверки)
	var img := Image.create(60 * 8, 42 * 8, false, Image.FORMAT_RGB8)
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
		var lv := float(vd_cells[c]["l"]) / 19.0
		col = col.lerp(Color.WHITE, lv * 0.25) if _t(c) == "f" else col
		if _t(c) != "lava" and not seen.has(c) and _t(c) != "void":
			col = Color(1, 0, 1)
		img.fill_rect(Rect2i(c.x * 8 + 1, (c.y + 1) * 8 + 1, 7, 7), col)
	img.save_png(OS.get_user_data_dir() + "/volcano_dungeon_map.png")


func _vd_bounds() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for c: Vector2i in vd_cells:
		if _t(c) == "void":
			continue
		var x0 := VD_X0 + VD_CELL * c.x
		var z0 := VD_Z0 - VD_CELL * c.y
		var lo := _ly(vd_cells[c]["l"]) - (3.0 if _t(c) in ["lava", "br"] else 0.0)
		out.append_array([x0, z0, x0 + VD_CELL, z0 - VD_CELL, lo, _ceil(c) + 0.5])
	return out


# ---------------------------------------------------------------- оболочка: пол, стены, свод, лестницы, лава, мосты

func _vd_mats(z: String) -> Array:
	match z:
		"gate":
			return ["stone_dark", "stone_dark", "rock_world"]
		"ruin":
			return ["stone_dark", "stone_dark", "rock_world"]
		"maze":
			return ["rock_world", "rock", "rock_world"]
		"arena":
			return ["rock_world", "stone_dark", "rock_world"]
	return ["rock_world", "rock_world", "rock_world"]


func _vd_draw_shell(zone: String) -> void:
	var mt := _vd_mats(zone)
	var wall_m: String = mt[0]
	var floor_m: String = mt[1]
	var ceil_m: String = mt[2]
	var floors := {}
	var ceils := {}
	var pits := {}
	var walls := {}
	for c: Vector2i in vd_cells:
		var cell: Dictionary = vd_cells[c]
		if cell["z"] != zone:
			continue
		var t: String = cell["t"]
		var y := _ly(cell["l"])
		if t == "void":
			continue
		if t == "f":
			_vd_run(floors, "%d|%.2f" % [c.y, y], c.x)
		elif t == "lava" or t == "br":
			_vd_run(pits, "%d|%.2f" % [c.y, y], c.x)
		_vd_run(ceils, "%d|%.2f" % [c.y, _ceil(c)], c.x)
		if t == "s":
			_vd_stair(c, floor_m)
		elif t == "br":
			_vd_bridge(c, zone)
		# стены по краям клетки
		for d in VD_DIRS:
			var n: Vector2i = c + d
			var spans: Array
			if not _open(n):
				spans = [_iv(c, d)]
			else:
				if _t(n) != "void":
					var nz: String = vd_cells[n]["z"]
					if nz == zone:
						if d.x < 0 or d.y < 0:
							continue
					elif nz < zone:
						# стык двух зон рисует зона с большим именем
						continue
				spans = _spans(_iv(c, d), _iv(n, -d))
			for s: Vector2 in spans:
				if s.y - s.x < 0.02:
					continue
				var ori := 0 if d.x != 0 else 1
				var plane: float
				var along: int
				if ori == 0:
					plane = VD_X0 + VD_CELL * (c.x + (1 if d.x > 0 else 0))
					along = c.y
				else:
					plane = VD_Z0 - VD_CELL * (c.y + (1 if d.y > 0 else 0))
					along = c.x
				_vd_run(walls, "%d|%.2f|%.2f|%.2f" % [ori, plane, s.x, s.y], along)
	# склейка рядов в длинные блоки
	for key: String in floors:
		var parts := key.split("|")
		var r := int(parts[0])
		var y := float(parts[1])
		for run: Vector2i in _vd_runs(floors[key]):
			var cx := VD_X0 + VD_CELL * (run.x + run.y + 1) * 0.5
			var size := Vector3(VD_CELL * (run.y - run.x + 1) + 0.6, 2.0, VD_CELL + 0.6)
			var ctr := Vector3(cx, y - 1.0, VD_Z0 - VD_CELL * r - 3.0)
			mw(floor_m).box(ctr, size)
			_wc(ctr, size)
	for key: String in pits:
		var parts := key.split("|")
		var r := int(parts[0])
		var y := float(parts[1])
		for run: Vector2i in _vd_runs(pits[key]):
			var cx := VD_X0 + VD_CELL * (run.x + run.y + 1) * 0.5
			var len_x := VD_CELL * (run.y - run.x + 1)
			var ctr := Vector3(cx, y - 4.0, VD_Z0 - VD_CELL * r - 3.0)
			mw("rock_world").box(ctr, Vector3(len_x + 0.6, 2.0, VD_CELL + 0.6))
			_wc(ctr, Vector3(len_x + 0.6, 2.0, VD_CELL + 0.6))
			m("lava").box(Vector3(cx, y - 2.45, ctr.z), Vector3(len_x + 1.0, 0.1, VD_CELL + 1.0))
	for key: String in ceils:
		var parts := key.split("|")
		var r := int(parts[0])
		var y := float(parts[1])
		for run: Vector2i in _vd_runs(ceils[key]):
			var cx := VD_X0 + VD_CELL * (run.x + run.y + 1) * 0.5
			var size := Vector3(VD_CELL * (run.y - run.x + 1) + 0.6, 2.0, VD_CELL + 0.6)
			var ctr := Vector3(cx, y + 1.0, VD_Z0 - VD_CELL * r - 3.0)
			mw(ceil_m).box(ctr, size)
			_wc(ctr, size)
	for key: String in walls:
		var parts := key.split("|")
		var ori := int(parts[0])
		var plane := float(parts[1])
		var lo := float(parts[2])
		var hi := float(parts[3])
		for run: Vector2i in _vd_runs(walls[key]):
			var length := VD_CELL * (run.y - run.x + 1) + 1.0
			var ctr: Vector3
			var size: Vector3
			if ori == 0:
				ctr = Vector3(plane, (lo + hi) * 0.5, VD_Z0 - VD_CELL * (run.x + run.y + 1) * 0.5)
				size = Vector3(1.0, hi - lo, length)
			else:
				ctr = Vector3(VD_X0 + VD_CELL * (run.x + run.y + 1) * 0.5, (lo + hi) * 0.5, plane)
				size = Vector3(length, hi - lo, 1.0)
			mw(wall_m).box(ctr, size)
			_wc(ctr, size)


func _vd_run(store: Dictionary, key: String, idx: int) -> void:
	if not store.has(key):
		store[key] = []
	(store[key] as Array).append(idx)


func _vd_runs(ids: Array) -> Array:
	ids.sort()
	var out := []
	var a: int = ids[0]
	var b: int = ids[0]
	for i in range(1, ids.size()):
		if ids[i] == b + 1:
			b = ids[i]
		else:
			out.append(Vector2i(a, b))
			a = ids[i]
			b = ids[i]
	out.append(Vector2i(a, b))
	return out


## Лестница: шесть ступеней по 0.5 м и пологий скат-коллизия под ними.
func _vd_stair(c: Vector2i, mat: String) -> void:
	var cell: Dictionary = vd_cells[c]
	var u: Vector2i = cell["u"]
	var y := _ly(cell["l"])
	var w := _wd(u)
	var side := Vector3(absf(w.z), 0, absf(w.x))
	var base := _cc(c)
	for k in 6:
		var top := y + 0.5 * (k + 1)
		var ctr := base + w * (-3.0 + k + 0.5)
		ctr.y = (top + y - 1.0) * 0.5
		var size := side * 6.6 + w.abs() * 1.02 + Vector3(0, top - y + 1.0, 0)
		mw(mat).box(ctr, size, Vector3.ZERO, 1.0 - 0.03 * (k % 2))
	var a := base - w * 3.2 + Vector3(0, y - 0.1, 0)
	var b := base + w * 3.2 + Vector3(0, y + VD_STEP + 0.1, 0)
	var x := (b - a).normalized()
	var z := x.cross(Vector3.UP).normalized()
	var yv := z.cross(x)
	_wc((a + b) * 0.5 - yv * 0.3, Vector3(a.distance_to(b), 0.6, 6.0), Basis(x, yv, z))


## Мост над лавой: площадка в клетке и рукава к соседним проходимым клеткам.
func _vd_bridge(c: Vector2i, zone: String) -> void:
	var y := _ly(vd_cells[c]["l"])
	var natural := zone != "ruin" and zone != "arena" and zone != "gate"
	var mat := "rock_world" if natural else "stone_dark"
	var base := _cc(c) + Vector3(0, y, 0)
	var pad := Vector3(3.8, 1.2, 3.8)
	mw(mat).box(base + Vector3(0, -0.6, 0), pad)
	_wc(base + Vector3(0, -0.6, 0), pad)
	var arms := 0
	for d in VD_DIRS:
		var n: Vector2i = c + d
		if not _open(n) or _t(n) == "lava":
			continue
		arms += 1
		var w := _wd(d)
		var ctr := base + w * 2.4 + Vector3(0, -0.6, 0)
		var size := w.abs() * 1.6 + Vector3(absf(w.z), 0, absf(w.x)) * 3.4 + Vector3(0, 1.2, 0)
		mw(mat).box(ctr, size)
		_wc(ctr, size)
		if not natural:
			for s: float in [-1.0, 1.0]:
				var side := Vector3(absf(w.z), 0, absf(w.x)) * 1.75 * s
				m("stone_dark").box(base + w * 2.4 + side + Vector3(0, 0.45, 0), w.abs() * 1.6 + Vector3(absf(w.z), 0, absf(w.x)) * 0.3 + Vector3(0, 0.9, 0))
	# опора-скала под мостом
	vd_rng.seed = c.x * 131 + c.y * 17
	draw_rock(mat if natural else "rock_world", base + Vector3(vd_rng.randf_range(-0.6, 0.6), -2.4, vd_rng.randf_range(-0.6, 0.6)), 2.1, 0.7, c.x * 7 + c.y, 7, 4)
	if natural:
		for k in 3:
			var o := Vector3(vd_rng.randf_range(-1.6, 1.6), -0.15, vd_rng.randf_range(-1.6, 1.6))
			draw_rock("rock_world", base + o, vd_rng.randf_range(0.35, 0.7), 0.5, c.x * 31 + c.y * 3 + k, 6, 3)


# ---------------------------------------------------------------- декор

func _vd_draw_decor(zone: String) -> void:
	vd_rng.seed = zone.hash()
	for c: Vector2i in vd_cells:
		var cell: Dictionary = vd_cells[c]
		if cell["z"] != zone or cell["t"] == "void":
			continue
		var t: String = cell["t"]
		var y := _ly(cell["l"])
		var ch: float = cell["ch"]
		var base := _cc(c)
		var room := ch > VD_CORR + 0.5
		var rocky := zone != "ruin" and zone != "gate"
		# сталактиты
		if rocky and t != "s" and vd_rng.randf() < 0.6:
			for k in vd_rng.randi_range(1, 3):
				var p := base + Vector3(vd_rng.randf_range(-2.2, 2.2), _ceil(c) + 0.3, vd_rng.randf_range(-2.2, 2.2))
				var length := vd_rng.randf_range(0.8, minf(3.2, ch * 0.28))
				taper("rock_world", PackedVector3Array([p, p + Vector3(vd_rng.randf_range(-0.2, 0.2), -length * 0.6, 0), p + Vector3(0, -length, 0)]), vd_rng.randf_range(0.35, 0.8), 0.03, 6)
		# тлеющие трещины в полу
		if t == "f" and zone != "gate" and vd_rng.randf() < 0.22:
			for k in vd_rng.randi_range(1, 2):
				var p := base + Vector3(vd_rng.randf_range(-2.3, 2.3), y + 0.02, vd_rng.randf_range(-2.3, 2.3))
				m("ember").box(p, Vector3(vd_rng.randf_range(0.04, 0.09), 0.03, vd_rng.randf_range(0.4, 1.3)), Vector3(0, vd_rng.randf() * PI, 0))
		for d in VD_DIRS:
			if _open(c + d):
				continue
			var w := _wd(d)
			var side := Vector3(absf(w.z), 0, absf(w.x))
			var wy := y + (VD_STEP * 0.5 if t == "s" else 0.0)
			if rocky:
				# каменные наплывы на стенах: стены не выглядят ровными коробками
				if vd_rng.randf() < 0.55:
					var r := vd_rng.randf_range(1.1, 1.9)
					var p := base + w * (3.2 + r * 0.35) + side * vd_rng.randf_range(-2.0, 2.0) + Vector3(0, wy + vd_rng.randf_range(0.6, ch * 0.7), 0)
					draw_rock("rock_world", p, r, vd_rng.randf_range(0.8, 1.5), c.x * 97 + c.y * 13 + d.x * 5 + d.y, 7, 4)
				# сталагмиты у стен больших залов
				if room and t == "f" and vd_rng.randf() < 0.28:
					var p := base + w * 1.9 + side * vd_rng.randf_range(-1.8, 1.8) + Vector3(0, y, 0)
					var h := vd_rng.randf_range(1.4, 3.6)
					draw_spire(p, h, vd_rng.randf_range(0.45, 0.8), c.x * 7 + c.y * 3 + d.y)
					_wcyl(p, h * 0.7, 0.5)
				# лавопады в лавовых залах
				if t == "lava" and vd_rng.randf() < 0.16:
					var top := _ceil(c) - vd_rng.randf_range(0.0, 3.0)
					var p := base + w * 2.35 + side * vd_rng.randf_range(-1.5, 1.5)
					var bot := y - 2.5
					m("lava_fall").box(Vector3(p.x, (top + bot) * 0.5, p.z), side * vd_rng.randf_range(1.2, 2.6) + w.abs() * 0.25 + Vector3(0, top - bot, 0))
			else:
				# руины: пилястры и светящиеся руны
				if room and vd_rng.randf() < 0.35:
					m("stone_dark").box(base + w * 2.25 + Vector3(0, wy + ch * 0.5, 0), side * 1.1 + w.abs() * 0.5 + Vector3(0, ch, 0), Vector3.ZERO, 0.85)
				elif vd_rng.randf() < 0.3:
					var g := base + w * 2.47 + side * vd_rng.randf_range(-1.6, 1.6) + Vector3(0, wy + vd_rng.randf_range(2.2, 4.0), 0)
					glyph("rune_glow", g, Vector3.UP.cross(-w).normalized(), Vector3.UP, 0.9)


# ---------------------------------------------------------------- свет, кристаллы, огни

func _vd_lights() -> void:
	var g := _group(vd_root, "Lights")
	var sconce := _shared("vd_sconce", _vd_mesh_sconce)
	var brazier := _shared("brazier", mesh_brazier)
	var crystal := _shared("crystals_glow", func() -> ArrayMesh: return mesh_crystals(1, "crystal_glow"))
	var crystal2 := _shared("crystals_glow_b", func() -> ArrayMesh: return mesh_crystals(4, "crystal_glow"))
	var column: Array[ArrayMesh] = []
	for v in 3:
		column.append(_shared("column_%d" % v, func() -> ArrayMesh: return mesh_column(v)))
	var bones := _shared("bones_0", func() -> ArrayMesh: return mesh_bones(0))
	vd_rng.seed = 909
	var fires := 0
	var keys := vd_cells.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for c: Vector2i in keys:
		var cell: Dictionary = vd_cells[c]
		var t: String = cell["t"]
		var zone: String = cell["z"]
		if t == "void":
			continue
		var y := _ly(cell["l"])
		var ch: float = cell["ch"]
		var base := _cc(c)
		if t == "lava" or t == "br":
			if (c.x + c.y * 2) % 3 == 0:
				_light(g, base + Vector3(0, y - 1.0, 0), Color(1.0, 0.36, 0.07), 3.4, 14.0, 0.12)
			continue
		# верхний свет в больших залах
		if ch > 8.5 and t == "f" and c.x % 3 == 0 and c.y % 3 == 0:
			_light(g, base + Vector3(0, y + minf(ch - 2.0, 9.0), 0), Color(1.0, 0.5, 0.25), 2.2, 18.0, 0.05)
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
		if ch <= 10.5 and absi(h) % 3 == 0 and fires < 90:
			# настенный светильник с огнём
			var p := base + w * 2.5 + Vector3(0, y + 3.4, 0)
			_place(g, sconce, p, yaw)
			_fire(g, p + inward * 0.62 + Vector3(0, 0.35, 0), 0.75, false, 3.6, 15.0)
			fires += 1
		elif ch > 10.5 and absi(h) % 4 == 0 and fires < 90:
			# жаровня у стены большого зала
			var p := base + w * 1.6 + Vector3(0, y, 0)
			_place(g, brazier, p, yaw, 1.3, Vector3(1.0, 1.6, 1.0), 0.8)
			_fire(g, p + Vector3(0, 1.75, 0), 1.3, true, 3.6, 18.0)
			fires += 1
		elif zone in ["cave", "maze", "lava"] and absi(h) % 7 == 1:
			var p := base + w * 2.0 + Vector3(0, y, 0)
			_place(g, crystal if absi(h) % 2 == 0 else crystal2, p, yaw, vd_rng.randf_range(0.8, 1.4))
			_light(g, p + Vector3(0, 1.2, 0) + inward * 0.6, Color(1.0, 0.5, 0.18), 1.4, 7.0, 0.05)
		if zone == "ruin" and ch > 8.5 and absi(h) % 5 == 2:
			_place(g, column[absi(h) % 3], base + w * 1.7 + Vector3(0, y, 0), vd_rng.randf() * TAU, 1.0, Vector3(1.2, 4.0, 1.2), 2.0)
		if zone in ["arena", "lava"] and absi(h) % 6 == 3:
			_place(g, bones, base + w * 1.5 + Vector3(0, y, 0), vd_rng.randf() * TAU, 1.2)
	stats["dungeon_fires"] = fires


func _vd_mesh_sconce() -> ArrayMesh:
	m("iron").box(Vector3(0, 0, 0.3), Vector3(0.14, 0.14, 0.62))
	m("iron").box(Vector3(0, -0.25, 0.08), Vector3(0.1, 0.5, 0.1))
	m("iron").cyl(Vector3(0, 0.05, 0.62), Vector3(0, 0.32, 0.62), 0.14, 0.26, 8)
	m("charcoal").box(Vector3(0, 0.3, 0.62), Vector3(0.3, 0.06, 0.3))
	m("stone_dark").box(Vector3(0, 0, 0.02), Vector3(0.5, 0.7, 0.08))
	return finish("vd_sconce")


# ---------------------------------------------------------------- лава (урон)

func _vd_lava_areas() -> void:
	var area := Area3D.new()
	area.name = "LavaHazard"
	area.collision_layer = 0
	area.collision_mask = 1
	area.monitorable = false
	area.add_to_group("dungeon_lava", true)
	vd_root.add_child(area)
	var rows := {}
	for c: Vector2i in vd_cells:
		var t := _t(c)
		if t == "lava" or t == "br":
			_vd_run(rows, "%d|%.2f" % [c.y, _ly(vd_cells[c]["l"])], c.x)
	var i := 0
	for key: String in rows:
		var parts := key.split("|")
		var r := int(parts[0])
		var y := float(parts[1])
		for run: Vector2i in _vd_runs(rows[key]):
			var cs := CollisionShape3D.new()
			cs.name = "L%03d" % i
			i += 1
			var bs := BoxShape3D.new()
			bs.size = Vector3(VD_CELL * (run.y - run.x + 1), 1.6, VD_CELL)
			cs.shape = bs
			cs.position = Vector3(VD_X0 + VD_CELL * (run.x + run.y + 1) * 0.5, y - 2.2, VD_Z0 - VD_CELL * r - 3.0)
			area.add_child(cs)


# ---------------------------------------------------------------- двери, головоломки, сундуки, платформы

func _vd_objects() -> void:
	var pz := _group(vd_root, "Puzzles")
	# Тайник у первой пещеры (запад): треснувший камень открывает потайную стену.
	var s2 := _vd_puzzle(pz, "SecretCaveWest", "secret", "Потайная стена отъехала — за ней тайник!")
	_vd_stone(s2, "Stone", _vd_wall_pos(Vector2i(11, 12), Vector2i(-1, 0), 1.7))
	_vd_door(s2, "SecretWall", Vector2i(11, 13), Vector2i(-1, 0), true)
	_vd_chest(vd_root, "Chest_CaveWest", Vector2i(6, 13), Vector2i(-1, 0), "зелье лечения и 150 золота")
	# Тайник у восточной пещеры.
	var s1 := _vd_puzzle(pz, "SecretCaveEast", "secret", "В стене открылся проход — тайник!")
	_vd_stone(s1, "Stone", _vd_wall_pos(Vector2i(40, 6), Vector2i(1, 0), 1.7))
	_vd_door(s1, "SecretWall", Vector2i(40, 7), Vector2i(1, 0), true)
	_vd_chest(vd_root, "Chest_CaveEast", Vector2i(44, 7), Vector2i(1, 0), "огненный амулет и 150 золота")
	# Лабиринт: два рычага в дальних тупиках открывают дверь к залу рычагов; в третьем тупике — сундук.
	var mg := _vd_puzzle(pz, "MazeGate", "all", "Оба механизма сработали — дверь лабиринта открыта!")
	var ends := vd_maze_ends.filter(func(c: Vector2i) -> bool: return c != Vector2i(21, 13) and c != Vector2i(37, 13) and c != Vector2i(29, 20))
	# рычаги — в двух дальних тупиках, разнесённых по лабиринту
	var picks: Array = [ends[0]]
	for e: Vector2i in ends:
		if picks.size() < 2 and (e - (picks[0] as Vector2i)).length() >= 6.0:
			picks.append(e)
	for e: Vector2i in ends:
		if not picks.has(e):
			picks.append(e)
	ends = picks
	for i in 2:
		var e: Vector2i = ends[i]
		_vd_lever(mg, "Lever%d" % (i + 1), e, _vd_back(e), 0)
	_vd_door(mg, "Door", Vector2i(29, 20), Vector2i(0, 1), false)
	if ends.size() > 2:
		_vd_chest(vd_root, "Chest_Maze", ends[2], _vd_back(ends[2]), "свиток силы и 150 золота")
	# Зал четырёх рычагов: тянуть по числу огней 1 → 2 → 3 → 4, ошибка сбрасывает рычаги.
	var lh := _vd_puzzle(pz, "LeverHall", "sequence", "Рычаги встали по порядку — путь к лавовым залам открыт!")
	_vd_lever(lh, "LeverA", Vector2i(25, 23), Vector2i(-1, 0), 3)
	_vd_lever(lh, "LeverB", Vector2i(33, 23), Vector2i(1, 0), 1)
	_vd_lever(lh, "LeverC", Vector2i(27, 26), Vector2i(0, 1), 4)
	_vd_lever(lh, "LeverD", Vector2i(31, 26), Vector2i(0, 1), 2)
	_vd_door(lh, "Door", Vector2i(25, 24), Vector2i(-1, 0), false)
	_vd_sign(lh, Vector2i(27, 22), Vector2i(0, -1), "Огни на рычагах\nподскажут порядок")
	# Зал символов: повернуть четыре камня так, чтобы знаки совпали со знаками на стене за ними.
	var target := PackedInt32Array([2, 0, 3, 1])
	var sh := _vd_puzzle(pz, "SymbolHall", "match", "Знаки совпали — древняя дверь открыта!")
	sh.set("target", target)
	var start := [0, 2, 1, 3]
	var wall_z := VD_Z0 - VD_CELL * 27
	var y6 := _ly(6)
	for i in 4:
		var x := 99.0 + 8.0 * i
		_vd_tablet(sh, "Tablet%d" % (i + 1), Vector3(x, y6, -394.0), start[i])
	_vd_door(sh, "Door", Vector2i(46, 26), Vector2i(0, 1), false)
	_vd_sign(sh, Vector2i(43, 25), Vector2i(-1, 0), "Поверни камни,\nчтобы знаки совпали\nсо знаками на стене")
	_wm(pz, "SymbolMural", func() -> void:
		for i in 4:
			var cpos := Vector3(99.0 + 8.0 * i, y6 + 8.5, wall_z + 0.52)
			m("stone_dark").box(cpos + Vector3(0, 0, -0.05), Vector3(2.4, 2.4, 0.2), Vector3.ZERO, 0.8)
			_vd_symbol("rune_glow", target[i], cpos + Vector3(0, 0, 0.06), Vector3(0, 0, 1), 1.6)
		# арки трёх проходов: горят руны только над верным
		for k in 3:
			var cc := Vector2i(44 + 2 * k, 29)
			var p := _cc(cc) + Vector3(0, y6 + 7.6, -2.45)
			var ok := k == 2
			for s: float in [-1.0, 1.0]:
				m("stone_dark").box(_cc(cc) + Vector3(s * 2.55, y6 + 3.7, -2.9), Vector3(0.9, 7.4, 0.9))
			m("stone_dark").box(p + Vector3(0, 0.1, -0.45), Vector3(6.0, 1.0, 0.9))
			for j in 3:
				glyph("rune_glow" if ok else "obsidian", p + Vector3(-1.4 + 1.4 * j, -1.2, 0.02), Vector3.RIGHT, Vector3.UP, 0.8))
	_vd_sign(sh, Vector2i(45, 28), Vector2i(0, -1), "Верный путь\nотмечен огнём")
	# Тайник руин.
	var s3 := _vd_puzzle(pz, "SecretRuins", "secret", "Плита отъехала — древний тайник!")
	_vd_stone(s3, "Stone", _vd_wall_pos(Vector2i(40, 24), Vector2i(0, -1), 1.7))
	_vd_door(s3, "SecretWall", Vector2i(39, 24), Vector2i(0, -1), true)
	_vd_chest(vd_root, "Chest_Ruins", Vector2i(39, 20), Vector2i(0, -1), "древний клинок и 150 золота")
	# Движущиеся платформы над лавой.
	var pl := _group(vd_root, "Platforms")
	_vd_platform(pl, "PlatformLavaHall", _cp(Vector2i(10, 23)) - Vector3(6, 0, 0), _cp(Vector2i(6, 23)) + Vector3(6, 0, 0), 0.0)
	var y6p := _ly(6)
	_vd_platform(pl, "PlatformFallsHall", _cc(Vector2i(19, 33)) + Vector3(0, y6p, 0), _cc(Vector2i(19, 31)) + Vector3(0, y6p, 0), 1.5)
	# Контрольные точки (возврат после лавы) с названиями зон.
	var cp := _group(vd_root, "Checkpoints")
	for e: Array in [["Entrance", Vector2i(27, 1), "Врата вулкана"], ["Landing", Vector2i(27, 8), "Нижний зал врат"],
			["CavesWest", Vector2i(14, 11), "Первые пещеры"], ["CavesEast", Vector2i(36, 8), "Восточная пещера"],
			["MazeWest", Vector2i(20, 13), "Каменный лабиринт"], ["MazeEast", Vector2i(38, 13), "Каменный лабиринт"],
			["LeverHall", Vector2i(29, 23), "Зал четырёх рычагов"], ["LavaHall", Vector2i(17, 24), "Лавовое озеро"],
			["LavaIsland", Vector2i(11, 23), "Остров посреди лавы"], ["LavaWest", Vector2i(5, 23), "Западный берег"],
			["FallsHall", Vector2i(12, 31), "Зал лавопадов"], ["FallsIsland", Vector2i(18, 34), "Остров лавопадов"],
			["FallsExit", Vector2i(20, 29), "Выход из лавовых залов"], ["Ruins", Vector2i(38, 27), "Древние руины"],
			["SymbolHall", Vector2i(44, 24), "Зал символов"], ["ThreeWays", Vector2i(46, 29), "Зал трёх проходов"],
			["ArenaGate", Vector2i(36, 33), "Арена Владыки лавы"]]:
		var a := Area3D.new()
		a.name = e[0]
		a.collision_layer = 0
		a.collision_mask = 1
		a.monitorable = false
		a.add_to_group("dungeon_checkpoint", true)
		a.set_meta("title", e[2])
		a.position = _cp(e[1], 0.3)
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		var bs := BoxShape3D.new()
		bs.size = Vector3(4.5, 3.0, 4.5)
		cs.shape = bs
		cs.position = Vector3(0, 1.5, 0)
		a.add_child(cs)
		cp.add_child(a)
	# Арена: место для финального босса.
	var boss := Marker3D.new()
	boss.name = "BossSpawn"
	boss.position = _cp(Vector2i(29, 33))
	vd_root.add_child(boss)
	var arena := _group(vd_root, "ArenaProps")
	var bowl := _shared("fire_bowl", mesh_fire_bowl)
	var center := _cp(Vector2i(29, 33))
	for k in 6:
		var a := TAU * k / 6.0 + 0.3
		var p := center + Vector3(cos(a) * 15.5, 0, sin(a) * 15.5)
		_place(arena, bowl, p, a, 1.6, Vector3(2.2, 3.0, 2.2), 1.5)
		_fire(arena, p + Vector3(0, 2.4, 0), 2.4, true, 4.5, 26.0)
	_light(arena, center + Vector3(0, 16.0, 0), Color(1.0, 0.42, 0.15), 5.0, 40.0, 0.1)
	_wm(arena, "ArenaFloor", func() -> void:
		ring_tube("rune_glow", center + Vector3(0, 0.05, 0), Vector3.RIGHT, Vector3(0, 0, 1), 9.0, 0.12, 48, 4)
		ring_tube("rune_glow", center + Vector3(0, 0.05, 0), Vector3.RIGHT, Vector3(0, 0, 1), 4.0, 0.1, 32, 4)
		for k in 8:
			var a := TAU * k / 8.0
			glyph("rune_glow", center + Vector3(cos(a) * 6.5, 0.04, sin(a) * 6.5), Vector3(-sin(a), 0, cos(a)), Vector3(cos(a), 0, sin(a)), 1.1))


func _vd_puzzle(parent: Node3D, name: String, mode: String, text: String) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.set_script(load(SDIR + "dungeon_puzzle.gd"))
	n.set("mode", mode)
	n.set("solved_text", text)
	parent.add_child(n)
	return n


## Сторона тупика, противоположная выходу.
func _vd_back(c: Vector2i) -> Vector2i:
	for d in VD_DIRS:
		if _open(c + d):
			return -d
	return Vector2i(0, 1)


func _vd_wall_pos(c: Vector2i, d: Vector2i, inset: float) -> Vector3:
	return _cp(c) + _wd(d) * inset


func _vd_door(parent: Node3D, name: String, c: Vector2i, d: Vector2i, secret: bool) -> StaticBody3D:
	var n: Vector2i = c + d
	var ia := _iv(c, d)
	var ib := _iv(n, -d)
	var lo := maxf(ia.x, ib.x)
	var h := minf(ia.y, ib.y) - lo
	var key := "vd_%s_%d" % ["secret" if secret else "door", int(h * 10.0)]
	var mesh := _shared(key, func() -> ArrayMesh: return _vd_mesh_door(h, secret, key))
	var body := StaticBody3D.new()
	body.name = name
	body.set_script(load(SDIR + "dungeon_door.gd"))
	body.set("drop", h + 0.4)
	body.position = _cc(c) + _wd(d) * 3.0 + Vector3(0, lo, 0)
	body.rotation.y = PI * 0.5 if d.x != 0 else 0.0
	_inst(body, "Mesh", mesh, Transform3D.IDENTITY)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = Vector3(6.0, h, 1.0)
	cs.shape = bs
	cs.position = Vector3(0, h * 0.5, 0)
	body.add_child(cs)
	parent.add_child(body)
	return body


func _vd_mesh_door(h: float, secret: bool, name: String) -> ArrayMesh:
	if secret:
		mw("rock_world").box(Vector3(0, h * 0.5, 0), Vector3(6.0, h, 1.2))
		vd_rng.seed = int(h * 10.0)
		for k in 5:
			for s: float in [-1.0, 1.0]:
				draw_rock("rock_world", Vector3(vd_rng.randf_range(-2.0, 2.0), vd_rng.randf_range(0.8, h - 1.0), s * 0.5), vd_rng.randf_range(0.6, 1.1), 1.0, k * 3 + int(s), 6, 4)
	else:
		mw("stone_dark").box(Vector3(0, h * 0.5, 0), Vector3(6.0, h, 0.9))
		for f: float in [0.18, 0.82]:
			m("iron").box(Vector3(0, h * f, 0), Vector3(6.05, 0.3, 0.98))
		for k in 5:
			m("iron").box(Vector3(-2.4 + k * 1.2, h * 0.5, 0), Vector3(0.12, h - 0.2, 0.96))
		for s: float in [-1.0, 1.0]:
			glyph("rune_glow", Vector3(0, h * 0.5, s * 0.5), Vector3(s, 0, 0), Vector3.UP, 1.4)
	return finish(name)


func _vd_lever(parent: Node3D, name: String, c: Vector2i, wall: Vector2i, number: int) -> Node3D:
	var w := _wd(wall)
	var n := Node3D.new()
	n.name = name
	n.set_script(load(SDIR + "dungeon_interact.gd"))
	n.set("kind", "lever")
	n.set("number", number)
	n.position = _cp(c) + w * 1.7
	n.rotation.y = atan2(-w.x, -w.z)
	var base := _shared("vd_lever_%d" % number, func() -> ArrayMesh: return _vd_mesh_lever(number))
	var handle := _shared("vd_lever_handle", _vd_mesh_handle)
	_inst(n, "Base", base, Transform3D.IDENTITY)
	var hn := Node3D.new()
	hn.name = "Handle"
	hn.position = Vector3(0, 1.0, 0)
	hn.rotation.x = -0.65
	n.add_child(hn)
	_inst(hn, "Rod", handle, Transform3D.IDENTITY)
	parent.add_child(n)
	var cs := BoxShape3D.new()
	cs.size = Vector3(1.0, 1.0, 0.8)
	wshapes.append([Transform3D(Basis(Vector3.UP, n.rotation.y), n.position + Vector3(0, 0.5, 0)), cs])
	return n


func _vd_mesh_lever(number: int) -> ArrayMesh:
	m("stone_dark").box(Vector3(0, 0.5, 0), Vector3(0.9, 1.0, 0.7))
	m("dark").box(Vector3(0, 1.0, 0), Vector3(0.18, 0.04, 0.5))
	m("stone_dark").box(Vector3(0, 1.4, -0.62), Vector3(1.1, 2.8, 0.3), Vector3.ZERO, 0.85)
	for k in number:
		var x := (k - (number - 1) * 0.5) * 0.26
		m("rune_glow").box(Vector3(x, 2.45, -0.45), Vector3(0.16, 0.16, 0.05))
		m("rune_glow").box(Vector3(x, 0.72, 0.36), Vector3(0.1, 0.1, 0.03))
	return finish("vd_lever_%d" % number)


func _vd_mesh_handle() -> ArrayMesh:
	m("iron").cyl(Vector3(0, -0.05, 0), Vector3(0, 1.05, 0), 0.05, 0.045, 6)
	m("iron").box(Vector3(0, 0, 0), Vector3(0.22, 0.12, 0.12))
	sphere("wood", Vector3(0, 1.12, 0), 0.1, 8, 5)
	return finish("vd_lever_handle")


func _vd_tablet(parent: Node3D, name: String, pos: Vector3, value: int) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.set_script(load(SDIR + "dungeon_interact.gd"))
	n.set("kind", "tablet")
	n.set("value", value)
	n.position = pos
	var tb := _shared("vd_tablet_base", func() -> ArrayMesh:
		m("stone_dark").box(Vector3(0, 0.3, 0), Vector3(1.6, 0.6, 1.6))
		m("stone_dark").box(Vector3(0, 0.66, 0), Vector3(1.3, 0.12, 1.3), Vector3.ZERO, 0.8)
		return finish("vd_tablet_base"))
	_inst(n, "Base", tb, Transform3D.IDENTITY)
	var face := Node3D.new()
	face.name = "Face"
	face.position = Vector3(0, 0.72, 0)
	face.rotation.y = value * PI * 0.5
	n.add_child(face)
	_inst(face, "Cube", _shared("vd_tablet_face", _vd_mesh_tablet_face), Transform3D.IDENTITY)
	parent.add_child(n)
	var cs := BoxShape3D.new()
	cs.size = Vector3(1.6, 2.4, 1.6)
	wshapes.append([Transform3D(Basis.IDENTITY, pos + Vector3(0, 1.2, 0)), cs])
	return n


func _vd_mesh_tablet_face() -> ArrayMesh:
	m("stone_dark").box(Vector3(0, 0.8, 0), Vector3(1.2, 1.6, 1.2))
	m("stone_dark").box(Vector3(0, 1.65, 0), Vector3(1.35, 0.12, 1.35), Vector3.ZERO, 0.8)
	for k in 4:
		var nrm := Basis(Vector3.UP, -k * PI * 0.5) * Vector3(0, 0, 1)
		_vd_symbol("rune_glow", k, Vector3(0, 0.85, 0) + nrm * 0.6, nrm, 0.95)
	return finish("vd_tablet_face")


## Знак на поверхности с нормалью n: 0 — солнце (круг с точкой), 1 — пламя (треугольник), 2 — крест, 3 — волна (две черты).
func _vd_symbol(mat: String, k: int, c: Vector3, n: Vector3, s: float) -> void:
	var bx := Vector3.UP.cross(n).normalized()
	var by := Vector3.UP
	var f := c + n * 0.03
	match k:
		0:
			ring_tube(mat, f, bx, by, 0.4 * s, 0.06 * s, 20, 4)
			_vd_bar(mat, f, bx, by, n, Vector2(-0.07, 0), Vector2(0.07, 0), 0.14 * s, s)
		1:
			var pts := [Vector2(-0.42, -0.34), Vector2(0.42, -0.34), Vector2(0, 0.42)]
			for i in 3:
				_vd_bar(mat, f, bx, by, n, pts[i], pts[(i + 1) % 3], 0.1 * s, s)
		2:
			_vd_bar(mat, f, bx, by, n, Vector2(-0.38, -0.38), Vector2(0.38, 0.38), 0.11 * s, s)
			_vd_bar(mat, f, bx, by, n, Vector2(-0.38, 0.38), Vector2(0.38, -0.38), 0.11 * s, s)
		3:
			for yy: float in [-0.2, 0.2]:
				_vd_bar(mat, f, bx, by, n, Vector2(-0.42, yy), Vector2(-0.1, yy + 0.1), 0.1 * s, s)
				_vd_bar(mat, f, bx, by, n, Vector2(-0.1, yy + 0.1), Vector2(0.2, yy - 0.06), 0.1 * s, s)
				_vd_bar(mat, f, bx, by, n, Vector2(0.2, yy - 0.06), Vector2(0.42, yy + 0.06), 0.1 * s, s)


func _vd_bar(mat: String, f: Vector3, bx: Vector3, by: Vector3, n: Vector3, p: Vector2, q: Vector2, w: float, s: float) -> void:
	var a := f + (bx * p.x + by * p.y) * s
	var b := f + (bx * q.x + by * q.y) * s
	var xa := (b - a).normalized()
	var ya := n.cross(xa).normalized()
	push(Transform3D(Basis(xa, ya, n.normalized()), (a + b) * 0.5))
	m(mat).box(Vector3.ZERO, Vector3(a.distance_to(b) + w, w, 0.06))
	pop()


func _vd_chest(parent: Node3D, name: String, c: Vector2i, wall: Vector2i, reward: String) -> Node3D:
	var w := _wd(wall)
	var n := Node3D.new()
	n.name = name
	n.set_script(load(SDIR + "dungeon_interact.gd"))
	n.set("kind", "chest")
	n.set("reward", reward)
	n.position = _cp(c) + w * 1.6
	n.rotation.y = atan2(-w.x, -w.z)
	var closed := _shared("chest_closed", func() -> ArrayMesh: return mesh_chest(false, false, false, "chest_closed"))
	var opened := _shared("chest_open_gold", func() -> ArrayMesh: return mesh_chest(true, false, true, "chest_open_gold"))
	_inst(n, "Closed", closed, T(Vector3.ZERO, 0.0, 1.6))
	var o := _inst(n, "Open", opened, T(Vector3.ZERO, 0.0, 1.6))
	o.visible = false
	parent.add_child(n)
	_light(parent, n.position + Vector3(0, 1.6, 0) - w * 0.6, Color(1.0, 0.72, 0.35), 1.2, 6.0, 0.05)
	var cs := BoxShape3D.new()
	cs.size = Vector3(1.5, 0.9, 1.0)
	wshapes.append([Transform3D(Basis(Vector3.UP, n.rotation.y), n.position + Vector3(0, 0.45, 0)), cs])
	return n


func _vd_stone(parent: Node3D, name: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.set_script(load(SDIR + "dungeon_interact.gd"))
	n.set("kind", "stone")
	n.position = pos
	var rk := _shared("vd_crack_stone", func() -> ArrayMesh:
		draw_rock("rock_world", Vector3(0, 0.7, 0), 1.0, 1.2, 4141, 7, 4)
		return finish("vd_crack_stone"))
	_inst(n, "Rock", rk, Transform3D.IDENTITY)
	var glow := Node3D.new()
	glow.name = "Glow"
	n.add_child(glow)
	var ck := _shared("vd_crack_glow", func() -> ArrayMesh:
		for k in 5:
			var a := k * 1.3
			m("ember").box(Vector3(cos(a) * 0.55, 0.5 + k * 0.17, sin(a) * 0.55), Vector3(0.09, 0.55, 0.09), Vector3(0, -a, 0.5 - k * 0.2))
		return finish("vd_crack_glow"))
	_inst(glow, "Crack", ck, Transform3D.IDENTITY)
	var l := OmniLight3D.new()
	l.name = "GlowLight"
	l.light_color = Color(1.0, 0.45, 0.12)
	l.light_energy = 1.6
	l.omni_range = 4.0
	l.position = Vector3(0, 1.0, 0)
	glow.add_child(l)
	parent.add_child(n)
	return n


func _vd_sign(parent: Node3D, c: Vector2i, wall: Vector2i, text: String) -> void:
	var w := _wd(wall)
	var lb := Label3D.new()
	lb.name = "Hint_%d_%d" % [c.x, c.y]
	lb.text = text
	lb.font_size = 64
	lb.pixel_size = 0.006
	lb.outline_size = 12
	lb.modulate = Color(1.0, 0.7, 0.35)
	lb.outline_modulate = Color(0.12, 0.04, 0.0)
	lb.position = _cp(c) + w * 2.42 + Vector3(0, 3.2, 0)
	lb.rotation.y = atan2(-w.x, -w.z)
	parent.add_child(lb)


func _vd_platform(parent: Node3D, name: String, a: Vector3, b: Vector3, phase: float) -> void:
	var body := AnimatableBody3D.new()
	body.name = name
	body.set_script(load(SDIR + "dungeon_platform.gd"))
	body.set("a", a)
	body.set("b", b)
	body.set("phase", phase)
	body.position = a
	var mesh := _shared("vd_platform", func() -> ArrayMesh:
		mw("rock_world").box(Vector3(0, -0.5, 0), Vector3(4.4, 1.0, 4.4))
		for s: float in [-1.0, 1.0]:
			m("ember").box(Vector3(s * 2.2, -0.1, 0), Vector3(0.08, 0.08, 4.0))
			m("ember").box(Vector3(0, -0.1, s * 2.2), Vector3(4.0, 0.08, 0.08))
		draw_rock("rock_world", Vector3(0, -1.3, 0), 1.9, 0.55, 5151, 8, 4)
		return finish("vd_platform"))
	_inst(body, "Mesh", mesh, Transform3D.IDENTITY)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = Vector3(4.4, 1.0, 4.4)
	cs.shape = bs
	cs.position = Vector3(0, -0.5, 0)
	body.add_child(cs)
	var l := OmniLight3D.new()
	l.name = "Glow"
	l.light_color = Color(1.0, 0.4, 0.1)
	l.light_energy = 1.2
	l.omni_range = 6.0
	l.position = Vector3(0, -1.5, 0)
	body.add_child(l)
	parent.add_child(body)


# ---------------------------------------------------------------- врата: тоннель больше не заканчивается стеной

func _draw_dungeon() -> void:
	rng.seed = 6161
	var FL := 1.5
	# каменная скала, в которой вырублены врата
	for b: Array in [[-30.0, -9.0, -3.0, 54.0], [9.0, 30.0, -3.0, 54.0], [-9.0, 9.0, 21.0 + FL, 54.0]]:
		var x0: float = b[0]
		var x1: float = b[1]
		var y0: float = b[2]
		var y1: float = b[3]
		mw("rock_world").box(Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, -14.5), Vector3(x1 - x0, y1 - y0, 23.0))
		_wc(Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, -14.5), Vector3(x1 - x0, y1 - y0, 23.0))
	# резной фасад из тёмного камня
	for b: Array in [[-23.0, -9.0, 0.0, 44.0], [9.0, 23.0, 0.0, 44.0], [-9.0, 9.0, 21.0 + FL, 44.0]]:
		var x0: float = b[0]
		var x1: float = b[1]
		var y0: float = b[2]
		var y1: float = b[3]
		mw("stone_dark").box(Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, -2.0), Vector3(x1 - x0, y1 - y0, 2.0), Vector3.ZERO, 0.9)
	mw("stone_dark").box(Vector3(0, 44.8, -1.6), Vector3(48.0, 1.6, 3.0))
	mw("stone_dark").box(Vector3(0, 46.2, -2.0), Vector3(40.0, 1.2, 2.4))
	# дикие скалы вокруг, чтобы фасад врастал в гору
	for k in 16:
		var side := -1.0 if k % 2 == 0 else 1.0
		var p: Vector3
		if k < 8:
			p = Vector3(side * rng.randf_range(26.0, 36.0), rng.randf_range(0.0, 40.0), rng.randf_range(-20.0, -4.0))
		else:
			p = Vector3(rng.randf_range(-30.0, 30.0), rng.randf_range(48.0, 56.0), rng.randf_range(-22.0, -6.0))
		draw_rock("rock_world", p, rng.randf_range(7.0, 13.0), 0.8, 7000 + k, 8, 5)
	# тоннель: пол, тёмная глубина и багровое свечение
	mw("stone_dark").box(Vector3(0, FL - 0.5, -8.0), Vector3(18.0, 1.0, 22.0))
	_wc(Vector3(0, FL - 0.5, -8.0), Vector3(18.0, 1.0, 22.0))
	for k in 10:
		var x := rng.randf_range(-8.0, 8.0)
		m("ember").box(Vector3(x, FL + 0.02, rng.randf_range(-17.0, -4.0)), Vector3(rng.randf_range(0.15, 0.35), 0.04, rng.randf_range(1.0, 3.0)), Vector3(0, rng.randf_range(-0.6, 0.6), 0))
	# платформа и ступени (с пологой коллизией)
	mw("stone_dark").box(Vector3(0, (FL - 2.0) * 0.5, 1.5), Vector3(30.0, FL + 2.0, 7.0))
	_wc(Vector3(0, (FL - 2.0) * 0.5, 1.5), Vector3(30.0, FL + 2.0, 7.0))
	for k in range(1, 6):
		var top := FL - 0.3 * k
		mw("stone_dark").box(Vector3(0, (top - 2.0) * 0.5, 5.0 + 0.9 * (k - 0.5)), Vector3(26.0, top + 2.0, 0.9))
	var ramp_a := Vector3(0, FL - 0.4, 5.0)
	var ramp_b := Vector3(0, -0.4, 9.5)
	var x := (ramp_b - ramp_a).normalized()
	var yv := x.cross(Vector3.RIGHT).normalized()
	_wc((ramp_a + ramp_b) * 0.5, Vector3(26.0, 0.8, ramp_a.distance_to(ramp_b)), Basis(Vector3.RIGHT, yv, Vector3.RIGHT.cross(yv)))
	# косяки и арка из клиньев обсидиана
	for sx: float in [-1.0, 1.0]:
		m("obsidian").box(Vector3(sx * 10.3, FL + 10.5, -0.2), Vector3(2.6, 21.0, 2.6))
		_wc(Vector3(sx * 10.3, FL + 10.5, -0.2), Vector3(2.6, 21.0, 2.6))
		for k in 5:
			glyph("rune_glow", Vector3(sx * 10.3, FL + 3.0 + k * 3.8, 1.12), Vector3.RIGHT, Vector3.UP, 1.3)
	var ac := Vector3(0, FL + 21.0, -0.2)
	for k in 13:
		var phi := PI * (k + 0.5) / 13.0
		var c := ac + Vector3(cos(phi) * 10.3, sin(phi) * 10.3, 0)
		var big := k == 6
		m("obsidian").box(c, Vector3(2.7, 3.2 if big else 2.6, 3.2 if big else 2.6), Vector3(0, 0, phi - PI * 0.5))
	# огненный знак в тимпане
	var sc := Vector3(0, FL + 25.0, -0.95)
	ring_tube("rune_glow", sc, Vector3.RIGHT, Vector3.UP, 3.6, 0.16, 40, 4)
	ring_tube("rune_glow", sc, Vector3.RIGHT, Vector3.UP, 4.3, 0.08, 44, 4)
	var fb := m("rune_glow")
	fb.tri(sc + Vector3(-1.6, -2.2, 0.02), sc + Vector3(1.6, -2.2, 0.02), sc + Vector3(0, 2.6, 0.02))
	fb.tri(sc + Vector3(-1.9, -1.6, 0.02), sc + Vector3(-0.6, -1.0, 0.02), sc + Vector3(-1.5, 1.2, 0.02))
	fb.tri(sc + Vector3(0.6, -1.0, 0.02), sc + Vector3(1.9, -1.6, 0.02), sc + Vector3(1.5, 1.2, 0.02))
	m("dark").tri(sc + Vector3(-0.6, -2.0, 0.04), sc + Vector3(0.6, -2.0, 0.04), sc + Vector3(0, 0.4, 0.04))
	for k in 14:
		glyph("rune_glow", Vector3(-19.5 + k * 3.0, 38.5, -0.95), Vector3.RIGHT, Vector3.UP, 1.4)
	# колонны перед вратами
	for sx: float in [-1.0, 1.0]:
		var px := sx * 13.5
		mw("stone_dark").box(Vector3(px, FL + 1.0, 3.0), Vector3(6.0, 2.0, 6.0))
		mw("stone_dark").box(Vector3(px, FL + 15.0, 3.0), Vector3(4.0, 26.0, 4.0))
		mw("stone_dark").box(Vector3(px, FL + 28.8, 3.0), Vector3(6.0, 1.6, 6.0))
		_wc(Vector3(px, FL + 15.0, 3.0), Vector3(6.0, 31.0, 6.0))
		for k in 6:
			glyph("rune_glow", Vector3(px, FL + 5.0 + k * 3.6, 5.03), Vector3.RIGHT, Vector3.UP, 1.4)
		# огненная эмблема на капители
		var e := Vector3(px, FL + 28.8, 6.03)
		m("rune_glow").tri(e + Vector3(-0.7, -0.6, 0), e + Vector3(0.7, -0.6, 0), e + Vector3(0, 0.75, 0))
	# полуоткрытые огромные створки
	big_door(Vector3(-9.0, FL, -2.5), deg_to_rad(40.0), 8.7, 20.5, "obsidian", "iron", 0.9)
	big_door(Vector3(9.0, FL, -2.5), deg_to_rad(140.0), 8.7, 20.5, "obsidian", "iron", 0.9)
	for sx: float in [-1.0, 1.0]:
		var hinge := Vector3(sx * 9.0, FL, -2.5)
		var yaw := deg_to_rad(40.0 if sx < 0 else 140.0)
		var along_door := Vector3(cos(yaw), 0, -sin(yaw))
		var nrm := Vector3(sin(yaw), 0, cos(yaw))
		var bx := along_door
		if nrm.z < 0.0:
			nrm = -nrm
			bx = -along_door
		for k in 3:
			glyph("rune_glow", hinge + along_door * 4.3 + Vector3(0, 5.0 + k * 5.0, 0) + nrm * 0.52, bx, Vector3.UP, 1.6)
	# цепи
	for sx: float in [-1.0, 1.0]:
		big_chain(Vector3(sx * 13.5, FL + 29.0, 5.2), Vector3(sx * 19.0, 0.6, 14.0), 1.1, 0.14, 1.2)
		m("stone_dark").box(Vector3(sx * 19.0, 0.4, 14.0), Vector3(1.6, 1.0, 1.6))
		ring_tube("iron", Vector3(sx * 19.0, 1.05, 14.0), Vector3.RIGHT, Vector3.UP, 0.5, 0.1, 10, 4)
		big_chain(Vector3(sx * 10.3, FL + 20.0, 1.3), Vector3(sx * 23.0, FL + 36.0, -0.5), 0.9, 0.12, 2.5)
	big_chain(Vector3(-10.3, FL + 18.5, 1.4), Vector3(10.3, FL + 18.5, 1.4), 1.0, 0.13, 3.6)
	# колонны под чаши огня вдоль подхода
	for sx: float in [-1.0, 1.0]:
		for zz: float in [17.0, 31.0]:
			mw("stone_dark").box(Vector3(sx * 9.0, 2.0, zz), Vector3(1.6, 6.4, 1.6))
			mw("stone_dark").box(Vector3(sx * 9.0, -0.2, zz), Vector3(2.4, 1.2, 2.4))
			_wc(Vector3(sx * 9.0, 2.0, zz), Vector3(1.8, 6.4, 1.8))
			glyph("rune_glow", Vector3(sx * 9.0, 3.0, zz + 0.82), Vector3.RIGHT, Vector3.UP, 0.8)



# ---------------------------------------------------------------- деревья: реже и разнообразнее

func w_scatter() -> void:
	var g := _group(world, "Nature")
	var trees: Array[ArrayMesh] = []
	for v in 12:
		trees.append(_shared("burnt_tree_%d" % v, func() -> ArrayMesh: return mesh_tree(v)))
	var bushes: Array[ArrayMesh] = []
	for v in 3:
		bushes.append(_shared("charred_bush_%d" % v, func() -> ArrayMesh: return mesh_bush(v)))
	var grass: Array[ArrayMesh] = []
	for v in 3:
		grass.append(_shared("ash_grass_%d" % v, func() -> ArrayMesh: return mesh_grass(v)))
	var rocks: Array[ArrayMesh] = []
	for v in 5:
		rocks.append(_shared("boulder_%d" % v, func() -> ArrayMesh: return mesh_rock(v)))
	var obs: Array[ArrayMesh] = [_shared("crystals_obsidian_0", func() -> ArrayMesh: return mesh_crystals(0, "obsidian")),
		_shared("crystals_obsidian_2", func() -> ArrayMesh: return mesh_crystals(2, "obsidian"))]
	var trunk_shape := CylinderShape3D.new()
	trunk_shape.radius = 0.45
	trunk_shape.height = 7.0
	var cells := {}
	var tree_pts: Array[Vector2] = []
	# Деревья: реже, с полянами, без плотных кучек и без одинаковых моделей рядом.
	var glade := FastNoiseLite.new()
	glade.seed = 4242
	glade.frequency = 0.018
	var placed: Array = []
	var fc: Vector2 = ZONES["burning_forest"][0]
	var fr: float = ZONES["burning_forest"][1]
	rng.seed = 31
	var count := 0
	for i in 20000:
		if count >= 700:
			break
		var a := rng.randf() * TAU
		var p := fc + Vector2(cos(a), sin(a)) * sqrt(rng.randf()) * (fr + 10.0)
		var w := zone_w(p, "burning_forest")
		var open := clampf(0.62 + 1.0 * glade.get_noise_2d(p.x, p.y), 0.12, 1.0)
		if rng.randf() > w * 1.2 * open:
			continue
		if not _tree_ok(p) or not _spaced(cells, p, rng.randf_range(5.5, 8.0)):
			continue
		var v := _tree_variant(placed, p, false)
		_add_tree(trees, p, v, trunk_shape, true)
		placed.append([p, v])
		tree_pts.append(p)
		count += 1
	# редкие деревья по всему острову, сломанные — чаще в пустоши
	rng.seed = 32
	var others := 0
	for i in 9000:
		var p := Vector2(rng.randf_range(-440, 440), rng.randf_range(-500, 440))
		var h := height_at(p.x, p.y)
		if h > 70.0:
			continue
		var d := 0.03 + 0.2 * zone_w(p, "ashen_wasteland") + 0.05 * zone_w(p, "ancient_ruins")
		d *= 1.0 - 0.85 * zone_w(p, "magma_fields")
		d *= 1.0 - zone_w(p, "burning_forest")
		if rng.randf() > d:
			continue
		if not _tree_ok(p) or not _spaced(cells, p, rng.randf_range(9.0, 13.0)):
			continue
		var broken := zone_w(p, "ashen_wasteland") > 0.3 and rng.randf() < 0.6
		var v := _tree_variant(placed, p, broken)
		_add_tree(trees, p, v, trunk_shape, false)
		placed.append([p, v])
		tree_pts.append(p)
		others += 1
	stats["trees"] = count + others
	stats["trees_forest"] = count
	# кусты
	rng.seed = 33
	var nb := 0
	for i in 9000:
		var p: Vector2
		if i < 6000:
			var a := rng.randf() * TAU
			p = fc + Vector2(cos(a), sin(a)) * sqrt(rng.randf()) * (fr + 15.0)
			if rng.randf() > zone_w(p, "burning_forest") + 0.1:
				continue
		else:
			p = Vector2(rng.randf_range(-440, 440), rng.randf_range(-500, 440))
			if rng.randf() > 0.25 or height_at(p.x, p.y) > 80.0:
				continue
		if not ground_ok(p, 4.0, 0.02, 0.7) or not _spaced(cells, p, 1.3, false):
			continue
		var t := _upright(gp(p.x, p.y, -0.05), rng.randf() * TAU, rng.randf_range(0.8, 1.8), rng.randf_range(0.0, 0.12))
		_bucket(bushes[rng.randi_range(0, 2)], t, 260.0, false)
		nb += 1
	stats["bushes"] = nb
	# пепельная трава
	rng.seed = 34
	var ng := 0
	for i in 16000:
		var p := Vector2(rng.randf_range(-440, 440), rng.randf_range(-500, 440))
		var h := height_at(p.x, p.y)
		if h > 110.0 or rng.randf() > 0.55 + 0.45 * maxf(zone_w(p, "burning_forest"), zone_w(p, "ashen_wasteland")):
			continue
		if not ground_ok(p, 2.5, 0.25, 0.65, false):
			continue
		var t := _upright(gp(p.x, p.y, -0.02), rng.randf() * TAU, rng.randf_range(0.8, 1.6), 0.0)
		_bucket(grass[rng.randi_range(0, 2)], t, 120.0, false)
		ng += 1
	stats["grass"] = ng
	# валуны
	rng.seed = 35
	var nr := 0
	for i in 5000:
		if nr >= 750:
			break
		var p := Vector2(rng.randf_range(-450, 450), rng.randf_range(-510, 450))
		if not ground_ok(p, 3.0, 0.02, 0.55):
			continue
		var s := 0.3 + pow(rng.randf(), 3.0) * 3.4
		var pos := gp(p.x, p.y, -0.15 * s)
		var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), pos)
		_bucket(rocks[rng.randi_range(0, 4)], t, 900.0, s > 1.0)
		if s > 1.3:
			_wsph(pos + Vector3(0, 0.2 * s, 0), s * 0.75)
		nr += 1
	stats["rocks"] = nr
	# обсидиан у лавы
	rng.seed = 36
	var no := 0
	for i in 2000:
		if no >= 170:
			break
		var r: Array = river_pts[rng.randi_range(0, river_pts.size() - 1)]
		var line: PackedVector2Array = r[0]
		var k := rng.randi_range(0, line.size() - 1)
		var a := rng.randf() * TAU
		var p := line[k] + Vector2(cos(a), sin(a)) * rng.randf_range(8.0, 22.0)
		if not ground_ok(p, 3.0, 0.02, 0.7):
			continue
		var t := _upright(gp(p.x, p.y, -0.1), rng.randf() * TAU, rng.randf_range(0.7, 1.8), rng.randf_range(0.0, 0.2))
		_bucket(obs[rng.randi_range(0, 1)], t, 500.0, true)
		no += 1
	stats["obsidian"] = no
	_flush_buckets(g)
	# горящие деревья: пламя, дым, свет
	var fx := _group(g, "BurningTrees")
	rng.seed = 37
	var burning := 0
	for t: Transform3D in _forest_trees:
		if burning >= 34 or rng.randf() > 0.09:
			continue
		var s := t.basis.get_scale().x
		var up := t.basis.y.normalized()
		for k in rng.randi_range(2, 3):
			var hh := rng.randf_range(1.5, 6.5) * s
			var p := t.origin + up * hh + Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.8, 0.8)) * s
			_fx(fx, "fire", p, rng.randf_range(0.9, 1.6), 18, 0.9, 260.0)
		_fx(fx, "smoke", t.origin + up * 8.0 * s, 1.8, 10, 7.0, 400.0)
		_light(fx, t.origin + up * 4.0 * s, FIRE_COL, 2.4, 15.0, 0.25)
		burning += 1
	stats["burning_trees"] = burning



## Место для дерева: не на дорогах (с запасом), не у лавы, не в деревне/у врат, не на крутом склоне.
func _tree_ok(p: Vector2) -> bool:
	if not ground_ok(p, 7.0, 0.02, 0.75):
		return false
	for o: Vector2 in [Vector2(5, 0), Vector2(-5, 0), Vector2(0, 5), Vector2(0, -5), Vector2(3.5, 3.5), Vector2(-3.5, -3.5)]:
		if path_f[_gid(p.x + o.x, p.y + o.y)] > 0.02:
			return false
	return true


## Вариант модели, которого нет у соседей в радиусе 16 м (одинаковые деревья не стоят рядом).
func _tree_variant(placed: Array, p: Vector2, broken: bool) -> int:
	var used := {}
	for e: Array in placed:
		if (e[0] as Vector2).distance_squared_to(p) < 256.0:
			used[e[1]] = true
	var pool: Array[int] = []
	for v in 12:
		if broken and v % 3 != 2:
			continue
		if not used.has(v):
			pool.append(v)
	if pool.is_empty():
		return rng.randi_range(0, 11)
	return pool[rng.randi_range(0, pool.size() - 1)]


func _add_tree(trees: Array[ArrayMesh], p: Vector2, v: int, trunk: CylinderShape3D, forest: bool) -> void:
	var s := rng.randf_range(0.7, 1.45)
	var t := _upright(gp(p.x, p.y, -0.15), rng.randf() * TAU, s, rng.randf_range(0.0, 0.11))
	t.basis = t.basis * Basis.from_scale(Vector3(rng.randf_range(0.85, 1.15), rng.randf_range(0.9, 1.12), rng.randf_range(0.85, 1.15)))
	_bucket(trees[v], t, 700.0, true)
	wshapes.append([Transform3D(Basis.IDENTITY, t.origin + Vector3(0, 3.5, 0)), trunk])
	if forest and v % 3 != 2:
		_forest_trees.append(t)

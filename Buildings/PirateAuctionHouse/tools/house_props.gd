extends "res://Buildings/PirateAuctionHouse/tools/mesh_kit.gd"
## Модульные предметы. Функции mesh_* возвращают готовую сетку: начало координат — низ по центру
## (у фонаря — точка подвеса). Функции draw_* рисуют предмет в текущую деталь в точке p.


# ---------------------------------------------------------------- бочка, ящик, сундук

func mesh_barrel() -> ArrayMesh:
	m("wood").loft([rg(0.0, 0.29), rg(0.03, 0.3), rg(0.25, 0.355), rg(0.5, 0.375),
		rg(0.75, 0.355), rg(0.97, 0.3), rg(1.0, 0.29), rg(0.975, 0.26)], 12,
		{"cap_bottom": true, "cap_top": true})
	for hy in [0.1, 0.3, 0.7, 0.9]:
		var rad: float = 0.29 + 0.085 * sin(PI * hy) + 0.014
		m("iron").loft([rg(hy - 0.028, rad), rg(hy + 0.028, rad)], 12)
	return finish("barrel")


func mesh_crate(s: Vector3, name: String) -> ArrayMesh:
	var e := 0.07
	m("wood").box(Vector3(0, s.y * 0.5, 0), s - Vector3(0.04, 0.04, 0.04))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			m("beam").box(Vector3(sx * (s.x * 0.5 - e * 0.5), s.y * 0.5, sz * (s.z * 0.5 - e * 0.5)), Vector3(e + 0.01, s.y, e + 0.01))
	for y in [e * 0.5, s.y - e * 0.5]:
		for sz in [-1.0, 1.0]:
			m("beam").box(Vector3(0, y, sz * (s.z * 0.5 - e * 0.5)), Vector3(s.x - 0.02, e, e + 0.01))
		for sx in [-1.0, 1.0]:
			m("beam").box(Vector3(sx * (s.x * 0.5 - e * 0.5), y, 0), Vector3(e + 0.01, e, s.z - 0.02))
	for sz in [-1.0, 1.0]:
		var z: float = sz * (s.z * 0.5 + 0.008)
		m("beam").strut(Vector3(-s.x * 0.5 + e, e, z), Vector3(s.x * 0.5 - e, s.y - e, z), 0.02, 0.07)
	for sx in [-1.0, 1.0]:
		var x: float = sx * (s.x * 0.5 + 0.008)
		m("beam").strut(Vector3(x, e, -s.z * 0.5 + e), Vector3(x, s.y - e, s.z * 0.5 - e), 0.02, 0.07)
	return finish(name)


## Полуцилиндр крышки вдоль X: шарнир в начале координат, крышка уходит в +Z.
func _half_cyl(mat: String, x0: float, x1: float, r: float, ends: bool, n: int = 6) -> void:
	var pts: Array[Vector3] = []
	for k in n + 1:
		var a := PI * k / n
		pts.append(Vector3(0, r * sin(a), r - r * cos(a)))
	for k in n:
		var p0 := pts[k]
		var p1 := pts[k + 1]
		m(mat).quad(Vector3(x0, p0.y, p0.z), Vector3(x0, p1.y, p1.z), Vector3(x1, p1.y, p1.z), Vector3(x1, p0.y, p0.z))
		if ends:
			var c := Vector3(0, 0, r)
			m(mat).tri(Vector3(x1, c.y, c.z), Vector3(x1, p0.y, p0.z), Vector3(x1, p1.y, p1.z))
			m(mat).tri(Vector3(x0, c.y, c.z), Vector3(x0, p1.y, p1.z), Vector3(x0, p0.y, p0.z))
	if ends:
		m(mat).quad(Vector3(x0, 0, 0), Vector3(x1, 0, 0), Vector3(x1, 0, 2 * r), Vector3(x0, 0, 2 * r), 0.7)


func draw_chest(open: bool, grand: bool, with_gold: bool) -> void:
	var w := 0.9
	var hb := 0.42
	var d := 0.55
	var trim := "gold" if grand else "iron"
	m("wood_red" if grand else "wood").box(Vector3(0, hb * 0.5, 0), Vector3(w, hb, d))
	m("beam").box(Vector3(0, 0.03, 0), Vector3(w + 0.03, 0.06, d + 0.03))
	for sx in [-1.0, 1.0]:
		m(trim).box(Vector3(sx * 0.28, hb * 0.5, 0), Vector3(0.06, hb + 0.01, d + 0.02))
		for sz in [-1.0, 1.0]:
			m(trim).box(Vector3(sx * (w * 0.5 - 0.03), hb * 0.5, sz * (d * 0.5 - 0.03)), Vector3(0.075, hb + 0.015, 0.075))
	m("gold" if grand else "brass").box(Vector3(0, hb - 0.08, d * 0.5 + 0.012), Vector3(0.13, 0.15, 0.02))
	m("dark").box(Vector3(0, hb - 0.1, d * 0.5 + 0.024), Vector3(0.022, 0.045, 0.006))
	if grand:
		for i in 3:
			gem(["gem_red", "gem_blue", "gem_green"][i], Vector3(-0.2 + 0.2 * i if i != 1 else 0.0, 0.13, d * 0.5 + 0.0), 0.035)
	var ang := -1.95 if open else 0.0
	push(Transform3D(Basis(Vector3.RIGHT, ang), Vector3(0, hb, -d * 0.5)))
	_half_cyl("wood_red" if grand else "wood", -w * 0.5, w * 0.5, d * 0.5, true)
	for sx in [-1.0, 1.0]:
		push(Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.008)))
		_half_cyl(trim, sx * 0.28 - 0.03, sx * 0.28 + 0.03, d * 0.5 + 0.012, false)
		_half_cyl(trim, sx * (w * 0.5 - 0.035) - 0.04, sx * (w * 0.5 - 0.035) + 0.04, d * 0.5 + 0.014, false)
		pop()
	pop()
	if open and with_gold:
		m("gold").loft([rg(hb - 0.1, w * 0.5 - 0.03, d * 0.5 - 0.03), rg(hb - 0.01, w * 0.48 - 0.03, d * 0.48 - 0.03),
			rg(hb + 0.07, w * 0.33, d * 0.3), rg(hb + 0.12, w * 0.16, d * 0.15), rg(hb + 0.14, 0.0, 0.0)], 10)
		for i in 26:
			var a := rng.randf() * TAU
			var rr := sqrt(rng.randf())
			var px := cos(a) * rr * w * 0.42
			var pz := sin(a) * rr * d * 0.4
			var py := hb + 0.13 * (1.0 - rr) + 0.005
			coin(Vector3(px, py, pz), rng.randf_range(0.1, 0.7), rng.randf() * TAU)
		gem("gem_red", Vector3(0.12, hb + 0.08, 0.04), 0.045)
		gem("gem_blue", Vector3(-0.18, hb + 0.05, -0.05), 0.04)
		gem("gem_green", Vector3(0.02, hb + 0.12, -0.08), 0.035)
		draw_necklace(Vector3(-0.05, hb + 0.1, 0.12), 0.09)
		draw_goblet(Vector3(0.25, hb + 0.03, -0.06))


func mesh_chest(open: bool, grand: bool, with_gold: bool, name: String) -> ArrayMesh:
	draw_chest(open, grand, with_gold)
	return finish(name)


# ---------------------------------------------------------------- фонарь и верёвка

func mesh_lantern() -> ArrayMesh:
	ring_tube("iron", Vector3(0, -0.035, 0), Vector3.RIGHT, Vector3.UP, 0.03, 0.008, 8, 4)
	m("iron").loft([rg(-0.13, 0.135), rg(-0.065, 0.03)], 4, {"phase": PI / 4.0, "cap_bottom": true, "cap_top": true})
	m("iron").box(Vector3(0, -0.14, 0), Vector3(0.21, 0.025, 0.21))
	m("lantern_glow").box(Vector3(0, -0.28, 0), Vector3(0.15, 0.25, 0.15))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			m("iron").box(Vector3(sx * 0.088, -0.28, sz * 0.088), Vector3(0.026, 0.27, 0.026))
	for i in 4:
		var a := PI * 0.5 * i
		var dir := Vector3(sin(a), 0, cos(a))
		var side := Vector3(cos(a), 0, -sin(a))
		push(Transform3D(Basis(side, Vector3.UP, dir), dir * 0.078))
		m("iron").box(Vector3(0, -0.28, 0), Vector3(0.012, 0.25, 0.012))
		m("iron").box(Vector3(0, -0.28, 0), Vector3(0.15, 0.012, 0.012))
		pop()
	m("iron").box(Vector3(0, -0.425, 0), Vector3(0.21, 0.035, 0.21))
	m("iron").loft([rg(-0.47, 0.045), rg(-0.443, 0.1)], 4, {"phase": PI / 4.0, "cap_bottom": true})
	return finish("lantern")


func mesh_rope_coil() -> ArrayMesh:
	var pts := PackedVector3Array()
	var turns := 3.4
	var steps := 70
	for i in steps + 1:
		var t := float(i) / steps
		var a := t * turns * TAU
		var r := lerpf(0.31, 0.1, t)
		pts.append(Vector3(cos(a) * r, 0.032 + 0.004 * sin(a * 3.0), sin(a) * r))
	m("rope").tube(pts, 0.032, 6)
	var tail := PackedVector3Array()
	var last := pts[0]
	for i in 6:
		var t := float(i) / 5.0
		tail.append(last + Vector3(0.06 * t, 0.0, -0.25 * t + 0.05 * sin(t * 4.0)))
	m("rope").tube(tail, 0.03, 6)
	return finish("rope_coil")


# ---------------------------------------------------------------- мебель

func mesh_table() -> ArrayMesh:
	m("wood").box(Vector3(0, 0.815, 0), Vector3(1.6, 0.07, 0.9))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			m("beam").box(Vector3(sx * 0.7, 0.39, sz * 0.36), Vector3(0.09, 0.78, 0.09))
		m("beam").box(Vector3(sx * 0.7, 0.7, 0), Vector3(0.05, 0.12, 0.66))
	for sz in [-1.0, 1.0]:
		m("beam").box(Vector3(0, 0.7, sz * 0.36), Vector3(1.34, 0.12, 0.05))
	m("beam").box(Vector3(0, 0.18, 0), Vector3(1.34, 0.06, 0.06))
	return finish("display_table")


func mesh_pedestal(kind: String) -> ArrayMesh:
	m("stone").loft([rg(0.0, 0.27), rg(0.12, 0.27), rg(0.16, 0.18), rg(0.86, 0.15), rg(0.9, 0.23), rg(0.98, 0.23)], 6,
		{"cap_top": true, "grain": 1})
	if kind == "orb":
		for i in 3:
			var a := TAU * i / 3.0
			var base := Vector3(cos(a) * 0.12, 0.98, sin(a) * 0.12)
			var tip := Vector3(cos(a) * 0.1, 1.2, sin(a) * 0.1)
			m("brass").strut(base, Vector3(cos(a) * 0.17, 1.08, sin(a) * 0.17), 0.025)
			m("brass").strut(Vector3(cos(a) * 0.17, 1.08, sin(a) * 0.17), tip, 0.022)
		m("brass").cyl(Vector3(0, 0.98, 0), Vector3(0, 1.0, 0), 0.13, 0.12, 8)
		sphere("orb", Vector3(0, 1.17, 0), 0.15, 10, 6)
	else:
		push(Transform3D(Basis.IDENTITY.scaled(Vector3(0.9, 0.9, 0.9)), Vector3(0, 1.12, 0)))
		skull("bone", "gem_red")
		pop()
		coin_stack(Vector3(-0.15, 0.98, 0.08), 4)
		coin_stack(Vector3(0.16, 0.98, 0.05), 6)
		coin(Vector3(0.05, 0.985, 0.17), 0.1, 0.4)
	return finish("pedestal_" + kind)


## Стеллаж с коллекционными предметами: лицевая сторона +Z, задняя у стены.
func mesh_shelf(seed_value: int, name: String) -> ArrayMesh:
	rng.seed = seed_value
	var w := 2.0
	var h := 2.4
	var d := 0.4
	for sx in [-1.0, 1.0]:
		m("beam").box(Vector3(sx * (w * 0.5 - 0.04), h * 0.5, 0), Vector3(0.08, h, d))
	var levels := [0.08, 0.62, 1.16, 1.7, 2.24]
	for y in levels:
		m("wood").box(Vector3(0, y, 0), Vector3(w - 0.1, 0.05, d - 0.02))
	m("beam").box(Vector3(0, h - 0.03, 0.02), Vector3(w + 0.1, 0.06, d + 0.06))
	for li in range(0, 4):
		var y: float = levels[li] + 0.025
		var x := -w * 0.5 + 0.15
		while x < w * 0.5 - 0.2:
			var kind := rng.randi_range(0, 8)
			var p := Vector3(x, y, rng.randf_range(-0.05, 0.05))
			var used := 0.2
			match kind:
				0, 1:
					draw_bottle(p, rng.randf_range(0.22, 0.3))
					used = 0.13
				2:
					draw_jar(p)
					used = 0.2
				3:
					used = draw_books(p, rng.randi_range(3, 6))
				4:
					draw_scrolls(p)
					used = 0.3
				5:
					push(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)).scaled(Vector3(0.55, 0.55, 0.55)), p + Vector3(0.06, 0.085, 0)))
					skull("bone", "dark")
					pop()
					used = 0.2
				6:
					coin_stack(p + Vector3(0.04, 0, 0), rng.randi_range(4, 9))
					coin_stack(p + Vector3(0.12, 0, 0.05), rng.randi_range(2, 6))
					used = 0.22
				7:
					draw_spyglass(p + Vector3(0.18, 0.03, 0.02), rng.randf_range(-0.2, 0.2))
					used = 0.42
				8:
					push(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)).scaled(Vector3(0.38, 0.38, 0.38)), p + Vector3(0.18, 0, 0)))
					draw_chest(false, rng.randf() < 0.4, false)
					pop()
					used = 0.4
			x += used + rng.randf_range(0.03, 0.08)
	return finish(name)


# ---------------------------------------------------------------- мелкие предметы

func draw_bottle(p: Vector3, h: float) -> void:
	m("bottle").loft([rg(p.y, 0.045, -1, p.x, p.z), rg(p.y + h * 0.55, 0.05, -1, p.x, p.z),
		rg(p.y + h * 0.72, 0.02, -1, p.x, p.z), rg(p.y + h, 0.016, -1, p.x, p.z)], 7, {"cap_bottom": true, "cap_top": true})
	m("wood").cyl(p + Vector3(0, h, 0), p + Vector3(0, h + 0.03, 0), 0.018, 0.02, 6)


func draw_jar(p: Vector3) -> void:
	var c := p + Vector3(0.08, 0, 0)
	m("clay").loft([rg(c.y, 0.055, -1, c.x, c.z), rg(c.y + 0.07, 0.085, -1, c.x, c.z), rg(c.y + 0.15, 0.07, -1, c.x, c.z),
		rg(c.y + 0.18, 0.045, -1, c.x, c.z), rg(c.y + 0.2, 0.05, -1, c.x, c.z)], 8, {"cap_bottom": true, "cap_top": true})


func draw_books(p: Vector3, count: int) -> float:
	var x := p.x
	var colors := ["leather", "wood_red", "cloth_red", "cloth_black", "leather"]
	for i in count:
		var bw := rng.randf_range(0.04, 0.07)
		var bh := rng.randf_range(0.2, 0.3)
		var tilt := 0.0
		if i == count - 1 and rng.randf() < 0.6:
			tilt = -0.25
		m(colors[rng.randi_range(0, colors.size() - 1)]).box(Vector3(x + bw * 0.5, p.y + bh * 0.5, p.z), Vector3(bw, bh, 0.2), Vector3(0, 0, tilt))
		m("parchment").box(Vector3(x + bw * 0.5, p.y + bh * 0.5, p.z + 0.005), Vector3(bw - 0.012, bh - 0.02, 0.2), Vector3(0, 0, tilt))
		x += bw + 0.004
	return x - p.x + (0.08 if count > 0 else 0.0)


func draw_scrolls(p: Vector3) -> void:
	for i in 3:
		var y := p.y + 0.03 + (0.055 if i == 2 else 0.0)
		var x := p.x + 0.02 + (0.03 if i == 2 else 0.06 * i)
		var a := Vector3(x, y, p.z - 0.14)
		var b := Vector3(x + rng.randf_range(-0.03, 0.03), y, p.z + 0.14)
		m("parchment").cyl(a, b, 0.03, 0.03, 7)
		var mid := (a + b) * 0.5
		m("cloth_red").cyl(mid - (b - a).normalized() * 0.012, mid + (b - a).normalized() * 0.012, 0.033, 0.033, 7, false)


func draw_spyglass(p: Vector3, yaw: float) -> void:
	var dir := Vector3(cos(yaw), 0, -sin(yaw))
	var a := p - dir * 0.2
	m("brass").cyl(a, a + dir * 0.14, 0.032, 0.03, 8)
	m("leather").cyl(a + dir * 0.14, a + dir * 0.26, 0.03, 0.03, 8)
	m("brass").cyl(a + dir * 0.26, a + dir * 0.36, 0.025, 0.024, 8)
	m("brass").cyl(a + dir * 0.36, a + dir * 0.42, 0.02, 0.02, 8)


func draw_compass(p: Vector3) -> void:
	m("brass").cyl(p, p + Vector3(0, 0.03, 0), 0.07, 0.068, 10)
	m("parchment").cyl(p + Vector3(0, 0.03, 0), p + Vector3(0, 0.032, 0), 0.058, 0.058, 10, false)
	m("cloth_red").tri(p + Vector3(0, 0.036, -0.05), p + Vector3(-0.012, 0.036, 0), p + Vector3(0.012, 0.036, 0))
	m("dark").tri(p + Vector3(0, 0.036, 0.05), p + Vector3(0.012, 0.036, 0), p + Vector3(-0.012, 0.036, 0))
	m("glass_clear").cyl(p + Vector3(0, 0.03, 0), p + Vector3(0, 0.045, 0), 0.06, 0.055, 10)


func draw_hourglass(p: Vector3) -> void:
	m("wood").cyl(p, p + Vector3(0, 0.025, 0), 0.075, 0.075, 8)
	m("wood").cyl(p + Vector3(0, 0.255, 0), p + Vector3(0, 0.28, 0), 0.075, 0.075, 8)
	for i in 3:
		var a := TAU * i / 3.0
		var o := Vector3(cos(a) * 0.06, 0, sin(a) * 0.06)
		m("wood").cyl(p + o + Vector3(0, 0.025, 0), p + o + Vector3(0, 0.255, 0), 0.008, 0.008, 5)
	m("glass_clear").loft([rg(p.y + 0.025, 0.045, -1, p.x, p.z), rg(p.y + 0.13, 0.008, -1, p.x, p.z), rg(p.y + 0.15, 0.008, -1, p.x, p.z),
		rg(p.y + 0.255, 0.045, -1, p.x, p.z)], 8)
	m("parchment").loft([rg(p.y + 0.025, 0.042, -1, p.x, p.z), rg(p.y + 0.07, 0.0, -1, p.x, p.z)], 8)
	m("parchment").loft([rg(p.y + 0.16, 0.012, -1, p.x, p.z), rg(p.y + 0.2, 0.04, -1, p.x, p.z), rg(p.y + 0.2, 0.0, -1, p.x, p.z)], 8)


func draw_goblet(p: Vector3) -> void:
	m("gold").loft([rg(p.y, 0.05, -1, p.x, p.z), rg(p.y + 0.012, 0.048, -1, p.x, p.z), rg(p.y + 0.02, 0.012, -1, p.x, p.z),
		rg(p.y + 0.09, 0.012, -1, p.x, p.z), rg(p.y + 0.1, 0.035, -1, p.x, p.z), rg(p.y + 0.16, 0.05, -1, p.x, p.z),
		rg(p.y + 0.168, 0.048, -1, p.x, p.z), rg(p.y + 0.155, 0.04, -1, p.x, p.z)], 8, {"cap_bottom": true, "cap_top": true})
	gem("gem_red", p + Vector3(0, 0.115, 0.04), 0.015)


func draw_gold_bars(p: Vector3, yaw: float) -> void:
	push(Transform3D(Basis(Vector3.UP, yaw), p))
	var k := 1.0 / sqrt(2.0)
	var layout := [[-0.1, 0.0, -0.06], [0.0, 0.0, -0.06], [0.1, 0.0, -0.06], [-0.1, 0.0, 0.06], [0.0, 0.0, 0.06],
		[0.1, 0.0, 0.06], [-0.05, 0.05, 0.0], [0.05, 0.05, 0.0], [0.0, 0.1, 0.0]]
	for b in layout:
		var bx: float = b[0]
		var by: float = b[1]
		var bz: float = b[2]
		m("gold").loft([rg(by, 0.048 / k * 0.5, 0.11 / k * 0.5, bx, bz), rg(by + 0.048, 0.036 / k * 0.5, 0.095 / k * 0.5, bx, bz)], 4,
			{"phase": PI / 4.0, "cap_bottom": true, "cap_top": true})
	pop()


func draw_crown(p: Vector3) -> void:
	m("gold").loft([rg(p.y, 0.1, -1, p.x, p.z), rg(p.y + 0.06, 0.105, -1, p.x, p.z)], 10, {"two_sided": true})
	for i in 5:
		var a := TAU * i / 5.0
		var c := p + Vector3(sin(a) * 0.1, 0.06, cos(a) * 0.1)
		m("gold").loft([rg(c.y, 0.03, -1, c.x, c.z), rg(c.y + 0.07, 0.0, -1, c.x, c.z)], 4)
		sphere("gold", c + Vector3(0, 0.075, 0), 0.012, 5, 3)
		gem(["gem_red", "gem_blue", "gem_green", "gem_blue", "gem_red"][i], p + Vector3(sin(a + 0.63) * 0.104, 0.02, cos(a + 0.63) * 0.104), 0.014)


func draw_necklace(p: Vector3, r: float) -> void:
	var pts := PackedVector3Array()
	for i in 16:
		var a := TAU * i / 16.0
		pts.append(p + Vector3(cos(a) * r, 0.0, sin(a) * r * 0.75))
	m("gold").tube(pts, 0.006, 4, true)
	gem("gem_blue", p + Vector3(0, -0.01, r * 0.75 + 0.02), 0.022)


func draw_pistol(p: Vector3, yaw: float) -> void:
	push(Transform3D(Basis(Vector3.UP, yaw), p))
	m("steel").cyl(Vector3(-0.02, 0.035, 0), Vector3(0.3, 0.035, 0), 0.016, 0.015, 7)
	m("wood").strut(Vector3(-0.05, 0.03, 0), Vector3(0.22, 0.03, 0), 0.034, 0.03)
	m("wood").strut(Vector3(-0.05, 0.03, 0), Vector3(-0.17, 0.02, 0), 0.034, 0.05)
	sphere("brass", Vector3(-0.18, 0.02, 0), 0.03, 6, 3)
	m("brass").box(Vector3(-0.01, 0.06, 0), Vector3(0.05, 0.03, 0.02))
	m("brass").cyl(Vector3(0.28, 0.035, 0), Vector3(0.3, 0.035, 0), 0.02, 0.02, 7)
	pop()


## Холодное оружие, лежащее плашмя на поверхности.
func draw_blade_flat(p: Vector3, yaw: float, length: float, blade: String = "steel", hilt: String = "brass") -> void:
	push(Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI * 0.5), p + Vector3(0, 0.02, 0)))
	sword(blade, hilt, "leather", length, 0.12 if length > 0.5 else 0.0)
	pop()

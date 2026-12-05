extends "res://Worlds/FireIsland/tools/fire_base.gd"
## Огненный остров — модели: обгоревшие деревья, кусты, пепельная трава, валуны, кристаллы,
## жаровни, руины, статуи, кости, брошенное снаряжение, кострища, обломки, летающие скалы.
## Функции mesh_* вызываются через _shared(...) и возвращают ArrayMesh (основание — y = 0).
## Функции draw_* рисуют прямо в текущую деталь (в её координатах).


# ---------------------------------------------------------------- общие помощники

## Конусная трубка вдоль ломаной: радиус меняется от r0 к r1, на конце — крышка.
func taper(mat: String, pts: PackedVector3Array, r0: float, r1: float, sides: int = 6, shade: float = 1.0) -> void:
	var n := pts.size()
	if n < 2:
		return
	var rows: Array = []
	var prev_nrm := Vector3.ZERO
	var last_t := Vector3.UP
	for i in n:
		var t: Vector3
		if i == 0:
			t = (pts[1] - pts[0]).normalized()
		elif i == n - 1:
			t = (pts[n - 1] - pts[n - 2]).normalized()
		else:
			t = (pts[i + 1] - pts[i - 1]).normalized()
		last_t = t
		var nrm: Vector3
		if prev_nrm == Vector3.ZERO:
			var ref := Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT
			nrm = ref.cross(t).normalized()
		else:
			nrm = (prev_nrm - t * prev_nrm.dot(t)).normalized()
		prev_nrm = nrm
		var bn := t.cross(nrm)
		var r := lerpf(r0, r1, float(i) / (n - 1))
		var row := PackedVector3Array()
		for j in sides:
			var th := TAU * j / sides
			row.append(pts[i] + (nrm * cos(th) + bn * sin(th)) * r)
		rows.append(row)
	var b := m(mat)
	for i in n - 1:
		var ra: PackedVector3Array = rows[i]
		var rb: PackedVector3Array = rows[i + 1]
		var sh := shade * lerpf(0.85, 1.0, float(i) / maxf(1.0, n - 2))
		for j in sides:
			var j2 := (j + 1) % sides
			b.quad(ra[j], ra[j2], rb[j2], rb[j], sh)
	var tip: PackedVector3Array = rows[n - 1]
	var c := pts[n - 1] + last_t * r1 * 0.6
	for j in sides:
		b.tri(c, tip[j], tip[(j + 1) % sides], shade)


static func along(pts: PackedVector3Array, t: float) -> Vector3:
	var f := clampf(t, 0.0, 1.0) * (pts.size() - 1)
	var i := mini(int(f), pts.size() - 2)
	return pts[i].lerp(pts[i + 1], f - i)


## Изогнутая ветка: из start в направлении dir, длина length, n отрезков.
func bent(start: Vector3, dir: Vector3, length: float, n: int, wobble: float = 0.35) -> PackedVector3Array:
	var pts := PackedVector3Array([start])
	var d := dir.normalized()
	var p := start
	for i in n:
		d = (d + Vector3(rng.randf_range(-wobble, wobble), rng.randf_range(-wobble * 0.7, wobble * 0.4), rng.randf_range(-wobble, wobble))).normalized()
		p += d * length / n
		pts.append(p)
	return pts


## Четырёхугольник лицом вверх (порядок вершин выбирается сам).
func up_quad(mat: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, shade: float = 1.0) -> void:
	if (b - a).cross(c - a).y >= 0.0:
		m(mat).quad(a, b, c, d, shade)
	else:
		m(mat).quad(a, d, c, b, shade)


## Руна: 2–4 штриха на плоскости (bx — вправо, by — вверх, нормаль = bx × by).
func glyph(mat: String, c: Vector3, bx: Vector3, by: Vector3, s: float) -> void:
	push(Transform3D(Basis(bx, by, bx.cross(by)), c))
	var grid := [Vector2(-0.5, -0.5), Vector2(0, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0), Vector2(0.5, 0),
		Vector2(-0.5, 0.5), Vector2(0, 0.5), Vector2(0.5, 0.5), Vector2(0, 0)]
	var strokes := rng.randi_range(2, 4)
	var k := 0
	var guard := 0
	while k < strokes and guard < 30:
		guard += 1
		var p: Vector2 = grid[rng.randi_range(0, grid.size() - 1)]
		var q: Vector2 = grid[rng.randi_range(0, grid.size() - 1)]
		var d := q - p
		if d.length() < 0.4:
			continue
		var mid := (p + q) * 0.5 * s
		m(mat).box(Vector3(mid.x, mid.y, 0), Vector3(d.length() * s + 0.1 * s, 0.1 * s, 0.05 * s), Vector3(0, 0, atan2(d.y, d.x)))
		k += 1
	if rng.randf() < 0.4:
		m(mat).box(Vector3(0, 0.62 * s, 0), Vector3(0.14 * s, 0.14 * s, 0.05 * s))
	pop()


## Огромная створка ворот: петля в hinge, полотно уходит по локальной +X после поворота yaw.
func big_door(hinge: Vector3, yaw: float, w: float, h: float, plank: String, band: String, thick: float = 0.35) -> void:
	push(Transform3D(Basis(Vector3.UP, yaw), hinge))
	var n := maxi(2, int(round(w / 0.62)))
	var pw := w / n
	for i in n:
		m(plank).box(Vector3(pw * (i + 0.5), h * 0.5 - rng.randf_range(0.0, 0.05), 0), Vector3(pw - 0.04, h - rng.randf_range(0.0, 0.1), thick),
			Vector3.ZERO, rng.randf_range(0.82, 1.0), 1)
	for y: float in [h * 0.12, h * 0.5, h * 0.88]:
		for side: float in [-1.0, 1.0]:
			m(band).box(Vector3(w * 0.5, y, side * (thick * 0.5 + 0.04)), Vector3(w * 0.98, h * 0.045, 0.08))
			var sx := 0.3
			while sx < w - 0.2:
				m(band).box(Vector3(sx, y, side * (thick * 0.5 + 0.1)), Vector3(0.12, 0.12, 0.06))
				sx += 0.7
	_wc(Vector3(w * 0.5, h * 0.5, 0), Vector3(w, h, thick + 0.1))
	pop()


## Толстая цепь между a и b с провисом sag (звенья — кольца-трубки).
func big_chain(a: Vector3, b: Vector3, link: float, thick: float, sag: float, mat: String = "iron") -> void:
	var path := sag_line(a, b, sag, 24)
	var total := 0.0
	for i in path.size() - 1:
		total += path[i].distance_to(path[i + 1])
	var count := maxi(2, int(total / (link * 0.78)))
	for i in count:
		var t := (i + 0.5) / count
		var c := along(path, t)
		var dir := (along(path, minf(1.0, t + 0.01)) - along(path, maxf(0.0, t - 0.01))).normalized()
		var ref := Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT
		var s1 := dir.cross(ref).normalized()
		var s2 := dir.cross(s1).normalized()
		var other := s1 if i % 2 == 0 else s2
		var pts := PackedVector3Array()
		for k in 10:
			var th := TAU * k / 10
			pts.append(c + dir * cos(th) * link * 0.55 + other * sin(th) * link * 0.32)
		m(mat).tube(pts, thick, 5, true)


## Коллизия-коробка в координатах текущей детали (с учётом push).
func _wc(center: Vector3, size: Vector3, basis: Basis = Basis.IDENTITY) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	wshapes.append([xf * Transform3D(basis, center), shape])


func _wcyl(base: Vector3, h: float, r: float) -> void:
	var shape := CylinderShape3D.new()
	shape.height = h
	shape.radius = r
	wshapes.append([xf * Transform3D(Basis.IDENTITY, base + Vector3(0, h * 0.5, 0)), shape])


func _wsph(c: Vector3, r: float) -> void:
	var shape := SphereShape3D.new()
	shape.radius = r
	wshapes.append([xf * Transform3D(Basis.IDENTITY, c), shape])


## Брус с коллизией (настил моста, перила, балки).
func wstrut(mat: String, a: Vector3, b: Vector3, w: float, h: float) -> void:
	m(mat).strut(a, b, w, h)
	var x := (b - a).normalized()
	var ref := Vector3.UP if absf(x.y) < 0.95 else Vector3.FORWARD
	var z := x.cross(ref).normalized()
	var y := z.cross(x)
	_wc((a + b) * 0.5, Vector3(a.distance_to(b), h, w), Basis(x, y, z))


var wshapes: Array = []


# ---------------------------------------------------------------- камни

## Неровный валун (плоские грани), низ прижат к земле.
func draw_rock(mat: String, c: Vector3, r: float, sy: float, seed_value: int, sides: int = 9, bands: int = 6) -> void:
	var nz := FastNoiseLite.new()
	nz.seed = seed_value
	nz.frequency = 0.9
	var rows: Array = []
	for i in bands + 1:
		var a := PI * float(i) / bands - PI * 0.5
		var row := PackedVector3Array()
		for j in sides:
			var th := TAU * j / sides + 0.3 * float(i % 2)
			var d := Vector3(cos(a) * sin(th), sin(a), cos(a) * cos(th))
			var rr := 1.0 + 0.3 * nz.get_noise_3dv(d * 1.3) + 0.14 * nz.get_noise_3dv(d * 3.4 + Vector3(7, 7, 7))
			var p := d * rr
			p.y *= sy
			if p.y < -0.3:
				p.y = -0.3 + (p.y + 0.3) * 0.25
			row.append(c + p * r)
		rows.append(row)
	var b := m(mat)
	for i in bands:
		var r0: PackedVector3Array = rows[i]
		var r1: PackedVector3Array = rows[i + 1]
		for j in sides:
			var j2 := (j + 1) % sides
			b.quad(r0[j], r0[j2], r1[j2], r1[j], rng.randf_range(0.78, 1.0))


func mesh_rock(v: int) -> ArrayMesh:
	rng.seed = 8000 + v * 53
	draw_rock("rock", Vector3.ZERO, 1.0, rng.randf_range(0.55, 0.85), 400 + v)
	if v % 3 == 1:
		# камень поменьше рядом
		draw_rock("rock", Vector3(1.0, 0, 0.5), 0.45, 0.7, 500 + v, 7, 4)
	return finish("boulder_%d" % v)


## Высокая скала-шпиль (рисуется в текущей детали).
func draw_spire(c: Vector3, h: float, r: float, seed_value: int, mat: String = "rock_world") -> void:
	rng.seed = seed_value
	var rings: Array = []
	var lean := Vector2(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.12, 0.12)) * h
	var steps := 7
	for i in steps + 1:
		var t := float(i) / steps
		var rr := r * (1.0 - 0.85 * pow(t, 0.8)) * rng.randf_range(0.88, 1.1)
		var off := lean * t * t + Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6)) * r * 0.15
		rings.append(rg(c.y - 3.0 + (h + 3.0) * t, rr, rr * rng.randf_range(0.75, 1.0), c.x + off.x, c.z + off.y))
	m(mat).loft(rings, 7, {"phase": rng.randf() * TAU, "cap_top": true, "shade": 0.85})


# ---------------------------------------------------------------- растительность

func mesh_tree(v: int) -> ArrayMesh:
	rng.seed = 5000 + v * 77
	var snapped := v % 3 == 2
	var h := rng.randf_range(7.5, 12.0) * (0.5 if snapped else 1.0)
	var r := rng.randf_range(0.32, 0.48)
	var lean := Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7))
	var trunk := PackedVector3Array()
	var segs := 7
	for i in segs + 1:
		var t := float(i) / segs
		var wob := Vector3(sin(t * 5.0 + v) * 0.3, 0, cos(t * 4.0 + v * 1.7) * 0.3) * t
		trunk.append(Vector3(0, t * h, 0) + lean * t * t + wob)
	trunk[0] = Vector3(0, -0.5, 0)
	taper("charcoal", trunk, r, r * (0.5 if snapped else 0.1), 7)
	# корни
	for k in 5:
		var a := TAU * k / 5 + rng.randf() * 0.6
		var d := Vector3(cos(a), 0, sin(a))
		var rp := PackedVector3Array([Vector3(0, 0.9, 0) + d * r * 0.3, Vector3(0, 0.25, 0) + d * (r + 0.5), d * (r + 1.5) + Vector3(0, -0.3, 0)])
		taper("charcoal", rp, r * 0.55, 0.05, 5)
	# ветви — голые, скрюченные
	var nb := rng.randi_range(5, 8) if not snapped else rng.randi_range(1, 3)
	for k in nb:
		var t := rng.randf_range(0.35, 0.92) if not snapped else rng.randf_range(0.3, 0.8)
		var base := along(trunk, t)
		var a := TAU * k / nb + rng.randf_range(-0.4, 0.4)
		var out := Vector3(cos(a), rng.randf_range(0.35, 1.1), sin(a)).normalized()
		var bl := rng.randf_range(2.2, 4.8) * (1.0 - t * 0.35)
		var bp := bent(base, out, bl, 4, 0.4)
		var br := r * lerpf(0.5, 0.25, t)
		taper("charcoal", bp, br, 0.03, 5)
		for s in rng.randi_range(1, 3):
			var sb := along(bp, rng.randf_range(0.35, 0.8))
			var so := (out + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(0.0, 0.7), rng.randf_range(-0.9, 0.9))).normalized()
			taper("charcoal", bent(sb, so, bl * 0.45, 3, 0.5), br * 0.45, 0.02, 4)
	if snapped:
		# расщеплённый излом на месте сломанной верхушки
		var top := trunk[segs]
		var rr := r * 0.5
		for k in 6:
			var a := TAU * k / 6.0 + rng.randf() * 0.3
			var p := top + Vector3(cos(a) * rr * 0.6, -0.25, sin(a) * rr * 0.6)
			m("charcoal").cyl(p, p + Vector3(cos(a) * 0.15, rng.randf_range(0.4, 1.4), sin(a) * 0.15), rr * 0.45, 0.02, 4)
	# тлеющие трещины в коре
	for k in rng.randi_range(2, 4):
		var t := rng.randf_range(0.06, 0.45)
		var p := along(trunk, t)
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var rad := lerpf(r, r * 0.3, t)
		m("ember").box(p + d * rad * 0.92, Vector3(0.08, rng.randf_range(0.5, 1.4), 0.08), Vector3(0, -a, rng.randf_range(-0.25, 0.25)))
	return finish("burnt_tree_%d" % v)


func mesh_bush(v: int) -> ArrayMesh:
	rng.seed = 6000 + v * 31
	for k in rng.randi_range(10, 15):
		var a := rng.randf() * TAU
		var out := Vector3(cos(a) * rng.randf_range(0.3, 1.0), 1.0, sin(a) * rng.randf_range(0.3, 1.0)).normalized()
		var bp := bent(Vector3(cos(a) * 0.1, -0.05, sin(a) * 0.1), out, rng.randf_range(0.7, 1.7), 3, 0.4)
		taper("charcoal", bp, 0.045, 0.01, 4)
		if rng.randf() < 0.7:
			var sb := along(bp, rng.randf_range(0.4, 0.7))
			var so := (out + Vector3(rng.randf_range(-1, 1), 0.2, rng.randf_range(-1, 1))).normalized()
			taper("charcoal", bent(sb, so, 0.5, 2, 0.4), 0.025, 0.008, 3)
	if v % 2 == 0:
		sphere("ember", Vector3(0.1, 0.02, 0.05), 0.09, 5, 3, 0.5)
	# сухие пепельные листья-клочья у основания
	for k in 6:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.1, 0.5)
		m("ash_grass").tri(p, p + Vector3(0.12, 0.0, 0.05), p + Vector3(0.04, 0.35, 0.02))
	return finish("charred_bush_%d" % v)


func mesh_grass(v: int) -> ArrayMesh:
	rng.seed = 7000 + v * 13
	var b := m("ash_grass")
	for k in 16:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.4)
		var h := rng.randf_range(0.22, 0.6)
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.05, 0.28) + Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1))
		var side := Vector3(-sin(a + 1.2), 0, cos(a + 1.2)) * 0.035
		b.tri(p - side - Vector3(0, 0.03, 0), p + side - Vector3(0, 0.03, 0), p + lean + Vector3(0, h, 0), rng.randf_range(0.55, 1.0))
	return finish("ash_grass_%d" % v)


func mesh_crystals(v: int, mat: String) -> ArrayMesh:
	rng.seed = 9000 + v * 17
	var n := rng.randi_range(5, 9)
	for k in n:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.15, 0.6) if k > 0 else 0.0
		var h := rng.randf_range(0.8, 2.0) * (1.5 if k == 0 else 1.0)
		var r := h * rng.randf_range(0.13, 0.2)
		var tilt := rng.randf_range(0.15, 0.7) if k > 0 else 0.08
		push(Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, tilt), Vector3(cos(a) * d, -0.25, sin(a) * d)))
		m(mat).loft([rg(0, r), rg(h * 0.72, r * 0.92), rg(h, 0.0)], 6, {"phase": rng.randf() * TAU})
		pop()
	draw_rock("rock", Vector3(0, -0.1, 0), 0.6, 0.4, 900 + v, 7, 4)
	return finish("crystals_%s_%d" % [mat, v])


# ---------------------------------------------------------------- огонь

func mesh_brazier() -> ArrayMesh:
	rng.seed = 10100
	for k in 3:
		var a := TAU * k / 3.0
		var foot := Vector3(cos(a) * 0.55, 0, sin(a) * 0.55)
		m("iron").strut(foot, Vector3(cos(a) * 0.22, 1.0, sin(a) * 0.22), 0.07)
		m("iron").box(foot + Vector3(0, 0.03, 0), Vector3(0.16, 0.06, 0.16))
	m("iron").loft([rg(0.95, 0.18), rg(1.0, 0.42), rg(1.22, 0.62), rg(1.32, 0.66)], 10, {"cap_bottom": true, "two_sided": true})
	ring_tube("iron", Vector3(0, 1.32, 0), Vector3.RIGHT, Vector3.BACK, 0.66, 0.04, 14, 4)
	for k in 9:
		sphere("ember", Vector3(rng.randf_range(-0.35, 0.35), 1.2, rng.randf_range(-0.35, 0.35)), rng.randf_range(0.1, 0.17), 5, 3, 0.7)
	for k in 3:
		var a := rng.randf() * TAU
		m("charcoal").cyl(Vector3(cos(a) * 0.3, 1.18, sin(a) * 0.3), Vector3(-cos(a) * 0.2, 1.45, -sin(a) * 0.2), 0.07, 0.06, 5)
	return finish("brazier")


func mesh_torch_post() -> ArrayMesh:
	m("stone").cyl(Vector3.ZERO, Vector3(0, 0.35, 0), 0.34, 0.28, 7)
	m("beam").box(Vector3(0, 1.5, 0), Vector3(0.22, 2.7, 0.22), Vector3.ZERO, 1.0, 1)
	m("iron").box(Vector3(0, 2.3, 0), Vector3(0.27, 0.08, 0.27))
	m("iron").loft([rg(2.78, 0.08), rg(2.92, 0.22), rg(3.08, 0.27)], 8, {"cap_bottom": true, "two_sided": true})
	for k in 4:
		sphere("ember", Vector3(cos(k * 1.6) * 0.1, 3.0, sin(k * 1.6) * 0.1), 0.08, 5, 3, 0.7)
	return finish("torch_post")


## Большая каменная чаша огня на ножке (высота ~1.45, радиус чаши 1.15).
func mesh_fire_bowl() -> ArrayMesh:
	rng.seed = 10200
	m("stone").loft([rg(0, 0.75), rg(0.22, 0.65), rg(0.28, 0.42), rg(0.9, 0.36), rg(1.0, 0.5), rg(1.35, 1.1), rg(1.47, 1.16)], 12,
		{"cap_bottom": true, "two_sided": true})
	ring_tube("iron", Vector3(0, 1.2, 0), Vector3.RIGHT, Vector3.BACK, 0.85, 0.05, 16, 4)
	for k in 16:
		sphere("ember", Vector3(rng.randf_range(-0.7, 0.7), 1.33, rng.randf_range(-0.7, 0.7)), rng.randf_range(0.13, 0.24), 5, 3, 0.6)
	return finish("fire_bowl")


func mesh_fire_pit() -> ArrayMesh:
	rng.seed = 10300
	for k in 11:
		var a := TAU * k / 11.0
		draw_rock("stone", Vector3(cos(a) * 0.9, 0.05, sin(a) * 0.9), 0.24, 0.65, 1000 + k, 6, 4)
	m("charcoal").cyl(Vector3(0, -0.02, 0), Vector3(0, 0.03, 0), 0.75, 0.75, 10)
	for k in 5:
		var a := TAU * k / 5.0 + 0.3
		m("charcoal").cyl(Vector3(cos(a) * 0.62, 0.05, sin(a) * 0.62), Vector3(cos(a) * 0.05, 0.6, sin(a) * 0.05), 0.08, 0.06, 6)
	for k in 10:
		sphere("ember", Vector3(rng.randf_range(-0.45, 0.45), 0.06, rng.randf_range(-0.45, 0.45)), rng.randf_range(0.07, 0.13), 5, 3, 0.6)
	return finish("fire_pit")


## Горящие обломки: обугленные балки и доски, тлеющие угли.
func mesh_debris(v: int) -> ArrayMesh:
	rng.seed = 10400 + v
	for k in rng.randi_range(6, 9):
		var a := rng.randf() * TAU
		var p := Vector3(rng.randf_range(-1.8, 1.8), rng.randf_range(0.1, 0.35), rng.randf_range(-1.8, 1.8))
		var big := rng.randf() < 0.5
		var size := Vector3(rng.randf_range(1.6, 3.2), 0.25 if big else 0.08, 0.25 if big else 0.3)
		m("charcoal" if rng.randf() < 0.7 else "beam").box(p, size, Vector3(rng.randf_range(-0.3, 0.3), a, rng.randf_range(-0.25, 0.25)), rng.randf_range(0.6, 0.9), 0)
	for k in 12:
		sphere("ember", Vector3(rng.randf_range(-1.6, 1.6), 0.08, rng.randf_range(-1.6, 1.6)), rng.randf_range(0.06, 0.14), 5, 3, 0.6)
	# сломанное колесо телеги
	if v % 2 == 0:
		var c := Vector3(1.2, 0.12, -0.9)
		ring_tube("charcoal", c, Vector3.RIGHT, Vector3.BACK, 0.6, 0.06, 12, 4)
		for k in 5:
			var a := TAU * k / 6.0
			m("charcoal").strut(c, c + Vector3(cos(a), 0, sin(a)) * 0.58, 0.05)
	return finish("burning_debris_%d" % v)


## Дымящаяся трещина-жерло: кольцо камней, раскалённая сердцевина.
func draw_vent(c: Vector3, r: float, seed_value: int) -> void:
	rng.seed = seed_value
	for k in 9:
		var a := TAU * k / 9.0 + rng.randf() * 0.3
		draw_rock("rock", c + Vector3(cos(a) * r, 0, sin(a) * r), r * rng.randf_range(0.3, 0.45), 0.6, seed_value + k, 7, 4)
	m("ember").cyl(c + Vector3(0, -0.2, 0), c + Vector3(0, 0.12, 0), r * 0.7, r * 0.55, 9)
	for k in 5:
		var a := rng.randf() * TAU
		var pts := PackedVector3Array()
		for q in 5:
			var d := r * 0.6 + q * r * 0.45
			var p := c + Vector3(cos(a + q * 0.12) * d, 0, sin(a + q * 0.12) * d)
			p.y = height_at(p.x, p.z) + 0.05
			pts.append(p)
		for q in pts.size() - 1:
			var dir := (pts[q + 1] - pts[q]).normalized()
			var side := Vector3(-dir.z, 0, dir.x) * 0.18 * (1.0 - q / 5.0)
			up_quad("ember", pts[q] - side, pts[q] + side, pts[q + 1] + side * 0.7, pts[q + 1] - side * 0.7)


# ---------------------------------------------------------------- руины и статуи

func mesh_column(v: int) -> ArrayMesh:
	rng.seed = 9500 + v
	var broken := v % 3 != 2
	var h := rng.randf_range(2.2, 4.8) if broken else 7.2
	m("stone").box(Vector3(0, 0.3, 0), Vector3(1.7, 0.6, 1.7))
	m("stone").box(Vector3(0, 0.75, 0), Vector3(1.35, 0.3, 1.35))
	var y := 0.9
	while y < h - 0.05:
		var top := minf(y + rng.randf_range(0.9, 1.2), h)
		var off := Vector2(rng.randf_range(-0.04, 0.04), rng.randf_range(-0.04, 0.04))
		m("stone").loft([rg(y, 0.52, -1, off.x, off.y), rg(top - 0.02, 0.49, -1, off.x, off.y)], 12, {"cap_top": true, "phase": rng.randf() * 0.3})
		y = top
	if broken:
		for k in 4:
			var a := TAU * k / 4.0 + rng.randf()
			m("stone").box(Vector3(cos(a) * 0.25, h + rng.randf_range(0.0, 0.25), sin(a) * 0.25), Vector3(0.4, 0.45, 0.35),
				Vector3(rng.randf_range(-0.4, 0.4), a, rng.randf_range(-0.4, 0.4)))
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		m("stone").cyl(d * 1.4 + Vector3(0, 0.45, 0), d * 2.5 + Vector3(0.3, 0.5, -0.2), 0.48, 0.48, 12)
		draw_rock("stone", d * 1.0 + Vector3(-d.z, 0, d.x) * 1.2, 0.35, 0.6, 3300 + v, 6, 4)
	else:
		m("stone").box(Vector3(0, h + 0.15, 0), Vector3(1.0, 0.3, 1.0))
		m("stone").box(Vector3(0, h + 0.45, 0), Vector3(1.5, 0.3, 1.5))
	return finish("ruin_column_%d" % v)


func mesh_wall_ruin(v: int) -> ArrayMesh:
	rng.seed = 9600 + v
	var length := rng.randf_range(6.0, 10.0)
	var x := -length * 0.5
	var col := 0
	while x < length * 0.5:
		var bw := rng.randf_range(0.8, 1.2)
		var t := (x + length * 0.5) / length
		var rows := int(round(1.0 + 6.0 * sin(t * PI) * rng.randf_range(0.5, 1.0) * (0.6 + 0.4 * sin(t * 9.0 + v))))
		for r in rows:
			var off := 0.3 if r % 2 == 1 else 0.0
			m("stone").box(Vector3(x + bw * 0.5 + off, 0.28 + r * 0.56, rng.randf_range(-0.04, 0.04)), Vector3(bw - 0.04, 0.52, 1.0),
				Vector3(0, rng.randf_range(-0.03, 0.03), 0), rng.randf_range(0.8, 1.0))
		x += bw
		col += 1
	for k in rng.randi_range(4, 7):
		var a := rng.randf() * TAU
		m("stone").box(Vector3(rng.randf_range(-length * 0.5, length * 0.5), 0.2, rng.randf_range(0.9, 2.2) * (1.0 if k % 2 == 0 else -1.0)),
			Vector3(0.9, 0.5, 0.9), Vector3(rng.randf_range(-0.3, 0.3), a, rng.randf_range(-0.3, 0.3)), rng.randf_range(0.75, 0.95))
	return finish("ruin_wall_%d" % v)


## Разбитая статуя воина: на постаменте остались ноги, торс и голова лежат рядом.
func mesh_statue_ruin() -> ArrayMesh:
	rng.seed = 9700
	m("stone").box(Vector3(0, 0.6, 0), Vector3(2.4, 1.2, 2.4))
	m("stone").box(Vector3(0, 1.3, 0), Vector3(2.0, 0.2, 2.0))
	for sx: float in [-1.0, 1.0]:
		m("stone").box(Vector3(sx * 0.35, 1.5, 0.15), Vector3(0.4, 0.2, 0.7))
		m("stone").cyl(Vector3(sx * 0.35, 1.5, 0.05), Vector3(sx * 0.33, 2.6, 0.05), 0.22, 0.25, 8)
	m("stone").cyl(Vector3(0.33, 2.6, 0.05), Vector3(0.3, 3.0, 0.05), 0.26, 0.26, 8)
	m("stone").box(Vector3(0.3, 3.05, 0.05), Vector3(0.35, 0.15, 0.4), Vector3(0.3, 0, 0.4))
	# упавший торс
	push(Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5 - 0.1) * Basis(Vector3.UP, 0.4), Vector3(2.8, 0.55, 0.8)))
	m("stone").loft([rg(-0.9, 0.45, 0.3), rg(0.0, 0.55, 0.35), rg(0.7, 0.7, 0.4), rg(0.95, 0.4, 0.3)], 8, {"cap_top": true, "cap_bottom": true})
	sphere("stone", Vector3(0.7, 0.75, 0), 0.3, 7, 4)
	pop()
	# голова в шлеме
	var hp := Vector3(-1.6, 0.3, 1.5)
	m("stone").loft([rg(hp.y - 0.3, 0.28, -1, hp.x, hp.z), rg(hp.y + 0.1, 0.32, -1, hp.x, hp.z), rg(hp.y + 0.35, 0.0, -1, hp.x, hp.z)], 8, {"cap_bottom": true})
	draw_rock("stone", Vector3(1.5, 0.05, -1.2), 0.35, 0.6, 3401, 6, 4)
	draw_rock("stone", Vector3(-1.0, 0.05, -1.6), 0.25, 0.6, 3402, 6, 4)
	return finish("broken_statue")


## Гигантская статуя-страж с двуручным мечом остриём вниз (высота ~12 м вместе с постаментом).
func mesh_guardian() -> ArrayMesh:
	rng.seed = 9800
	var S := "stone_dark"
	var A := "obsidian"
	m(S).box(Vector3(0, 1.0, 0.3), Vector3(6.0, 2.0, 6.0))
	m(S).box(Vector3(0, 2.15, 0.3), Vector3(5.4, 0.3, 5.4))
	for sx: float in [-1.0, 1.0]:
		m(A).box(Vector3(sx * 0.95, 2.6, 0.35), Vector3(1.0, 0.6, 1.7))
		m(S).cyl(Vector3(sx * 0.95, 2.8, 0.1), Vector3(sx * 0.9, 4.6, 0.15), 0.55, 0.62, 8)
		sphere(A, Vector3(sx * 0.9, 4.65, 0.28), 0.52, 8, 4)
		m(S).cyl(Vector3(sx * 0.9, 4.7, 0.15), Vector3(sx * 0.8, 6.3, 0.0), 0.62, 0.75, 8)
	m(A).loft([rg(5.3, 1.75, 1.25), rg(6.2, 1.5, 1.05), rg(6.7, 1.3, 0.95)], 10, {"two_sided": true})
	m(S).loft([rg(6.5, 1.25, 0.85), rg(7.6, 1.5, 0.95), rg(8.6, 1.9, 1.15), rg(9.15, 1.7, 1.05), rg(9.35, 0.7, 0.6)], 10, {"cap_top": true})
	m(A).loft([rg(6.45, 1.33, 0.93), rg(6.85, 1.36, 0.95)], 10)
	m(A).loft([rg(7.7, 1.58, 1.02), rg(8.6, 1.96, 1.2), rg(8.9, 1.9, 1.18)], 10)
	for sx: float in [-1.0, 1.0]:
		sphere(A, Vector3(sx * 1.95, 8.95, 0.0), 0.85, 8, 4, 0.75)
		var sh := Vector3(sx * 1.95, 8.7, 0.0)
		var el := Vector3(sx * 1.75, 7.2, 0.75)
		var hand := Vector3(sx * 0.32, 6.85, 1.6)
		m(S).cyl(sh, el, 0.5, 0.45, 8)
		sphere(S, el, 0.47, 7, 4)
		m(S).cyl(el, hand, 0.45, 0.38, 8)
		sphere(A, hand, 0.42, 7, 4)
	m(S).cyl(Vector3(0, 9.3, 0.05), Vector3(0, 9.6, 0.05), 0.42, 0.42, 8)
	m(A).loft([rg(9.55, 0.62, 0.66), rg(10.2, 0.66, 0.7), rg(10.75, 0.5, 0.52), rg(11.0, 0.0, 0.0)], 10, {"cap_bottom": true})
	for sx: float in [-1.0, 1.0]:
		m("rune_glow").box(Vector3(sx * 0.22, 10.05, 0.66), Vector3(0.22, 0.08, 0.06))
		taper(A, PackedVector3Array([Vector3(sx * 0.55, 10.4, 0), Vector3(sx * 1.1, 10.6, 0.05), Vector3(sx * 1.45, 11.2, 0.15), Vector3(sx * 1.5, 11.9, 0.3)]), 0.22, 0.03, 6)
	m(A).box(Vector3(0, 9.85, 0.62), Vector3(0.12, 0.6, 0.12))
	# меч
	var gz := 1.75
	m(A).box(Vector3(0, 4.2, gz), Vector3(0.6, 3.75, 0.16))
	for side: float in [-1.0, 1.0]:
		m("rune_glow").box(Vector3(0, 4.4, gz + side * 0.085), Vector3(0.1, 3.0, 0.02))
	m(S).box(Vector3(0, 6.15, gz), Vector3(2.1, 0.3, 0.34))
	for sx: float in [-1.0, 1.0]:
		sphere(A, Vector3(sx * 1.08, 6.15, gz), 0.22, 6, 3)
	m("leather").cyl(Vector3(0, 6.3, gz), Vector3(0, 7.3, gz), 0.13, 0.13, 8)
	sphere(A, Vector3(0, 7.45, gz), 0.22, 7, 4)
	# плащ за спиной
	var rows: Array = []
	for i in 6:
		var y := 9.0 - i * 1.25
		var row := PackedVector3Array()
		for k in 7:
			var t := float(k) / 6.0 - 0.5
			var w := 1.7 + i * 0.12
			row.append(Vector3(t * w * 2.0, y, -0.95 - i * 0.12 - 0.15 * sin(k * 1.4 + i)))
		rows.append(row)
	m(A).sheet(rows)
	return finish("guardian_statue")


## Брошенная деревянная сторожевая башня (обгоревшая).
func mesh_watchtower() -> ArrayMesh:
	rng.seed = 9900
	var h := 8.0
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var mat := "charcoal" if sx * sz > 0 else "beam"
			m(mat).strut(Vector3(sx * 1.7, -0.3, sz * 1.7), Vector3(sx * 1.3, h + 3.0, sz * 1.3), 0.3, 0.3)
	for side in 4:
		var a := side * PI * 0.5
		var bs := Basis(Vector3.UP, a)
		for lvl: float in [0.5, 4.2]:
			var p0 := bs * Vector3(-1.65, lvl, 1.62)
			var p1 := bs * Vector3(1.5, lvl + 3.3, 1.5)
			if rng.randf() < 0.8:
				m("beam" if rng.randf() < 0.6 else "charcoal").strut(p0, p1, 0.12, 0.2)
	# площадка с дырами
	for k in 11:
		if k in [3, 7, 8]:
			continue
		var z := -1.75 + k * 0.35
		m("planks").box(Vector3(0, h, z), Vector3(3.6, 0.1, 0.32), Vector3(0, 0, rng.randf_range(-0.02, 0.02)), rng.randf_range(0.6, 0.85), 0)
	m("charcoal").box(Vector3(1.3, h - 1.2, 1.9), Vector3(0.32, 0.1, 2.6), Vector3(1.0, 0.2, 0.3))
	for sx: float in [-1.0, 1.0]:
		m("beam").box(Vector3(sx * 1.6, h - 0.15, 0), Vector3(0.2, 0.2, 3.6))
	# перила, частично сломаны
	for side in 4:
		if side == 2:
			continue
		var bs := Basis(Vector3.UP, side * PI * 0.5)
		m("beam").strut(bs * Vector3(-1.4, h + 1.0, 1.55), bs * Vector3(1.4 if side != 1 else 0.3, h + 1.0, 1.55), 0.08, 0.1)
	# крыша провалилась: несколько косых досок
	for k in 6:
		var a := k * 0.9
		var p := Vector3(cos(a) * 0.9, h + 3.4, sin(a) * 0.9)
		m("charcoal").box(p, Vector3(2.4, 0.08, 0.35), Vector3(0.0, a, 0.5 + rng.randf_range(-0.2, 0.2)), 0.7, 0)
	# лестница
	for sx: float in [-1.0, 1.0]:
		m("beam").strut(Vector3(sx * 0.3, 0, 2.6), Vector3(sx * 0.3, h + 0.1, 1.75), 0.08, 0.1)
	var y := 0.4
	while y < h:
		var z := lerpf(2.6, 1.75, y / h)
		if rng.randf() < 0.85:
			m("beam").box(Vector3(0, y, z), Vector3(0.65, 0.06, 0.06))
		y += 0.4
	return finish("abandoned_watchtower")


# ---------------------------------------------------------------- кости и снаряжение

## Скелет огромного зверя: позвоночник, рёбра, череп с рогами (длина ~6 м).
func mesh_ribcage(v: int) -> ArrayMesh:
	rng.seed = 11000 + v
	var spine := PackedVector3Array()
	for i in 11:
		var t := float(i) / 10.0
		spine.append(Vector3(lerpf(-2.8, 2.2, t), 1.0 + 0.35 * sin(t * PI) - 0.25 * t * t, 0.1 * sin(t * 5.0 + v)))
	taper("bone", spine, 0.1, 0.13, 6)
	for i in 12:
		var p := along(spine, i / 11.0)
		m("bone").box(p + Vector3(0, 0.16, 0), Vector3(0.12, 0.3, 0.09), Vector3(0, 0, -0.2))
	for i in 9:
		var t := 0.18 + i * 0.075
		var b := along(spine, t)
		var span := 1.05 - absf(t - 0.5) * 0.8
		var rr := 1.15 * span
		for sz: float in [-1.0, 1.0]:
			if rng.randf() < 0.12:
				continue
			var n := 7 if rng.randf() > 0.25 else 4
			var pts := PackedVector3Array()
			for k in n:
				var a := 2.35 * k / 6.0
				pts.append(b + Vector3(0.06 * a, rr * (cos(a) - 1.0) * 0.6, sz * rr * sin(a)))
			taper("bone", pts, 0.07, 0.04, 5)
	# череп
	var head := spine[10] + Vector3(0.2, -0.3, 0)
	push(Transform3D(Basis(Vector3(0, 0, 1), -PI * 0.5 - 0.25), head))
	m("bone").loft([rg(0, 0.4, 0.34), rg(0.45, 0.46, 0.38), rg(1.0, 0.32, 0.27), rg(1.5, 0.18, 0.15), rg(1.62, 0.0, 0.0)], 9, {"cap_bottom": true})
	m("dark").box(Vector3(-0.15, 0.55, 0.3), Vector3(0.2, 0.22, 0.12))
	m("dark").box(Vector3(-0.15, 0.55, -0.3), Vector3(0.2, 0.22, 0.12))
	m("bone").box(Vector3(0.35, 0.8, 0), Vector3(0.12, 1.4, 0.4), Vector3(0, 0, 0.12))
	for sz: float in [-1.0, 1.0]:
		taper("bone", PackedVector3Array([Vector3(-0.25, 0.25, sz * 0.25), Vector3(-0.6, 0.0, sz * 0.55), Vector3(-0.8, -0.6, sz * 0.75), Vector3(-0.7, -1.1, sz * 0.7)]), 0.12, 0.02, 6)
	pop()
	return finish("beast_skeleton_%d" % v)


func mesh_bones(v: int) -> ArrayMesh:
	rng.seed = 11100 + v
	for k in rng.randi_range(5, 8):
		var a := rng.randf() * TAU
		var c := Vector3(rng.randf_range(-0.9, 0.9), 0.05, rng.randf_range(-0.9, 0.9))
		var d := Vector3(cos(a), rng.randf_range(-0.05, 0.1), sin(a)) * rng.randf_range(0.25, 0.45)
		m("bone").cyl(c - d, c + d, 0.035, 0.035, 5)
		sphere("bone", c - d, 0.055, 5, 3)
		sphere("bone", c + d, 0.055, 5, 3)
	push(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, 0.3), Vector3(0.3, 0.1, -0.2)))
	skull("bone", "dark")
	pop()
	return finish("bones_%d" % v)


func _shield(c: Vector3, n: Vector3) -> void:
	var ax := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var ay := n.cross(ax).normalized()
	m("wood").cyl(c - n * 0.03, c + n * 0.03, 0.45, 0.45, 12)
	ring_tube("iron", c + n * 0.03, ax, ay, 0.45, 0.025, 14, 4)
	sphere("iron", c + n * 0.05, 0.09, 8, 3)


func _helmet(p: Vector3, tilt: Vector3) -> void:
	push(Transform3D(Basis.from_euler(tilt), p))
	m("iron").loft([rg(0, 0.17, 0.19), rg(0.09, 0.17, 0.19), rg(0.17, 0.13, 0.15), rg(0.22, 0.06, 0.07), rg(0.24, 0.0, 0.0)], 10, {"two_sided": true})
	m("iron").box(Vector3(0, 0.02, 0.19), Vector3(0.04, 0.16, 0.02))
	pop()


## Брошенное снаряжение: меч в земле, щиты, шлемы, сломанные копья.
func mesh_equipment(v: int) -> ArrayMesh:
	rng.seed = 11200 + v
	if v == 0:
		push(Transform3D(Basis(Vector3.RIGHT, 0.15) * Basis(Vector3(0, 0, 1), -PI * 0.5), Vector3(0, 1.0, 0)))
		sword("steel", "iron", "leather", 1.15, 0.0)
		pop()
		_shield(Vector3(0.1, 0.42, 0.45), Vector3(0.1, 0.35, 1.0).normalized())
		_helmet(Vector3(-0.6, 0.0, 0.3), Vector3(0.3, 0.5, 0.5))
	elif v == 1:
		_helmet(Vector3(0.2, 0.0, 0.0), Vector3(0.0, 1.0, 0.2))
		_shield(Vector3(-0.6, 0.05, 0.4), Vector3(0.1, 1.0, 0.05).normalized())
		m("wood").cyl(Vector3(-1.2, 0.05, -0.6), Vector3(0.4, 0.08, -0.9), 0.03, 0.03, 6)
		m("wood").cyl(Vector3(0.5, 0.06, -0.92), Vector3(1.1, 0.05, -0.95), 0.03, 0.03, 6)
		m("steel").box(Vector3(1.25, 0.06, -0.96), Vector3(0.3, 0.02, 0.08), Vector3(0, 0.05, 0))
		push(Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.6, 0.03, 0.7)))
		sword("steel", "brass", "leather", 0.95, 0.1)
		pop()
	else:
		# три меча в земле — память о павших
		for k in 3:
			var a := TAU * k / 3.0
			push(Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, rng.randf_range(-0.15, 0.15)) * Basis(Vector3(0, 0, 1), -PI * 0.5),
				Vector3(cos(a) * 0.5, 0.95, sin(a) * 0.5)))
			sword("steel", "iron", "leather", 1.1, 0.0)
			pop()
		_helmet(Vector3(0, 0.0, 0), Vector3(0.0, 0.3, 0.0))
	return finish("abandoned_equipment_%d" % v)


# ---------------------------------------------------------------- летающие скалы

func mesh_float_rock(v: int) -> ArrayMesh:
	rng.seed = 12000 + v
	var nz := FastNoiseLite.new()
	nz.seed = 300 + v
	nz.frequency = 0.25
	var sides := 12
	var levels := [[-2.7, 0.0], [-2.1, 0.18], [-1.5, 0.42], [-0.9, 0.68], [-0.4, 0.88], [-0.1, 1.0], [0.0, 0.96]]
	var tip := Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3))
	var rows: Array = []
	for li in levels.size():
		var y: float = levels[li][0]
		var f: float = levels[li][1]
		var row := PackedVector3Array()
		for j in sides:
			var th := TAU * j / sides
			var rr := f * (1.0 + 0.32 * nz.get_noise_2d(j * 9.0, li * 13.0))
			var yy := y + (0.18 if li < levels.size() - 1 else 0.04) * nz.get_noise_2d(j * 17.0 + 99.0, li * 7.0)
			var o := tip * (1.0 - f)
			row.append(Vector3(sin(th) * rr + o.x, yy, cos(th) * rr + o.y))
		rows.append(row)
	var b := mw("rock_world")
	for li in rows.size() - 1:
		var r0: PackedVector3Array = rows[li]
		var r1: PackedVector3Array = rows[li + 1]
		for j in sides:
			var j2 := (j + 1) % sides
			b.quad(r0[j], r0[j2], r1[j2], r1[j], rng.randf_range(0.6, 0.85))
	var top: PackedVector3Array = rows[rows.size() - 1]
	var ct := Vector3(0, 0.06, 0)
	for j in sides:
		b.tri(ct, top[j], top[(j + 1) % sides], 0.9)
	# светящиеся жилы
	for q in 3:
		var j := rng.randi_range(0, sides - 1)
		var g2: Array = []
		for li in range(5, 0, -1):
			var p: Vector3 = (rows[li] as PackedVector3Array)[j] * 1.02
			var side := Vector3(p.z, 0, -p.x).normalized() * 0.03
			g2.append(PackedVector3Array([p - side, p + side]))
		m("ember").sheet(g2)
	return finish("floating_rock_%d" % v)

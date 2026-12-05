extends "res://Characters/Heroes/tools/hero_body.gd"
## Снаряжение героев: мечник (лёгкая кожа, длинный разрезной плащ, катана),
## паладин (латы, табард, двуручный меч, щит), лучник (кожа рейнджера, плащ с капюшоном, длинный лук, колчан).

var grip_l := Vector3.ZERO
var grip_r := Vector3.ZERO
## Концы тетивы лука относительно рукояти (для живой тетивы при натяжении).
var bow_tips: Array = []


func build_gear() -> void:
	_grips()
	match P["cls"]:
		"swordsman":
			gear_swordsman()
		"paladin":
			gear_paladin()
		"archer":
			gear_archer()
	side = 1.0


func _grips() -> void:
	var k: float = H / 1.78 * (0.93 if fem else 1.0) * P.get("hand_k", 1.0)
	var o := Vector3(sh_x, y_sh - l_upper - l_fore, -0.01)
	grip_l = o + Vector3(-0.022 * k, -0.088 * k, 0.0)
	grip_r = Vector3(-grip_l.x, grip_l.y, grip_l.z)
	add_bone("WeaponR", "HandR", grip_r)
	add_bone("WeaponL", "HandL", grip_l)


# ---------------------------------------------------------------- общие помощники

## Пояс/ремень на высоте y.
func belt(y: float, w: float, grow: float, mat: String, bone: String = "Hips") -> void:
	on(bone, false)
	m(mat)
	torso_shell(y - w * 0.5, y + w * 0.5, 2, grow, 30)


## Кольцо-кромка вокруг торса (декоративный кант).
func trim_ring(y: float, grow: float, r: float, mat: String, arc: Array = []) -> void:
	m(mat)
	var path := PackedVector3Array()
	var n := 36
	for j in n + 1:
		var th: float = (TAU * j / n) if arc.is_empty() else lerpf(arc[0], arc[1], float(j) / n)
		path.append(torso_pt(y, th, grow))
	cur.tube(path, rads([r]), 6, {"caps": not arc.is_empty()})


## Профиль «юбки» (полы, табард, набедренники) от пояса вниз с расширением.
func skirt_pt(y: float, th: float, y0: float, grow: float, flare: float) -> Vector3:
	var yy := maxf(y, y_hip - 0.01 * H)
	var p := torso_pt(yy, th, grow)
	var d := maxf(0.0, y0 - y)
	var k := 1.0 + flare * d
	return Vector3(p.x * k, y, p.z * k + (0.0 if cos(th) > 0.0 else -0.004 * d * 10.0))


func skirt(y0: float, y1: float, th0: float, th1: float, grow: float, flare: float, n: int = 8, sides: int = 12) -> void:
	var rows: Array = []
	for i in n + 1:
		var y := lerpf(y1, y0, float(i) / n)
		var row := PackedVector3Array()
		for j in sides + 1:
			var th := lerpf(th0, th1, float(j) / sides)
			row.append(skirt_pt(y, th, y0, grow, flare))
		rows.append(row)
	cur.grid(rows, false)


func skirt_edge(y0: float, y1: float, th: float, grow: float, flare: float, r: float, mat: String) -> void:
	m(mat)
	var path := PackedVector3Array()
	for i in 9:
		var y := lerpf(y0, y1, i / 8.0)
		path.append(skirt_pt(y, th, y0, grow + 0.002, flare))
	cur.tube(path, rads([r]), 5, {"caps": true})


func skirt_hem(y0: float, y: float, th0: float, th1: float, grow: float, flare: float, r: float, mat: String) -> void:
	m(mat)
	var path := PackedVector3Array()
	for j in 13:
		path.append(skirt_pt(y, lerpf(th0, th1, j / 12.0), y0, grow + 0.002, flare))
	cur.tube(path, rads([r]), 5, {"caps": true})


## Оболочка конечности (вертикальный отрезок в позе покоя): кольца [y, rx, rz, ox, oz, sq].
func limb_shell(rings: Array, sides: int = 16, arc: Array = []) -> void:
	var o := {}
	if not arc.is_empty():
		o["arc"] = arc
	cur.loft(rings, sides, o)


## Светящийся рунический знак (штрихи) в точке c, плоскость задаётся базисом b (z — нормаль).
func rune(c: Vector3, b: Basis, s: float, seed_v: int = 0) -> void:
	m("rune")
	var r := RandomNumberGenerator.new()
	r.seed = seed_v + 101
	var strokes := 3 + r.randi() % 3
	cur.box(c + b * Vector3(0, 0, 0), b.get_scale() * 0.0 + Vector3(s * 0.12, s, s * 0.06), b.orthonormalized())
	for k in strokes:
		var a := r.randf_range(-1.2, 1.2)
		var py := r.randf_range(-0.4, 0.4) * s
		var px := r.randf_range(-0.15, 0.15) * s
		var ln := r.randf_range(0.3, 0.55) * s
		cur.box(c + b * Vector3(px + cos(a) * ln * 0.3, py, 0), Vector3(ln, s * 0.1, s * 0.06), b.orthonormalized() * Basis(Vector3.FORWARD, a))


## Заклёпки/украшения-шарики вдоль ломаной.
func studs(path: PackedVector3Array, r: float, mat: String) -> void:
	m(mat)
	for p in path:
		cur.ellipsoid(p, Vector3.ONE * r, 6, 4)


func torso_basis(y: float, th: float) -> Basis:
	var p := torso_pt(y, th, 0.0)
	var n := Vector3(sin(th), 0, cos(th)).normalized()
	var up := Vector3.UP
	var x := up.cross(n).normalized()
	return Basis(x, up, n)


# ---------------------------------------------------------------- МЕЧНИК

func gear_swordsman() -> void:
	var cloth := "cloth_a"
	# Гибкий кожаный нагрудник с сегментами.
	side = 1.0
	on("Chest", false)
	m("leather_a")
	torso_shell(0.675 * H, 0.792 * H, 10, 0.009, 30)
	m("leather_b")
	for k in 4:
		var y := (0.69 + 0.025 * k) * H
		trim_ring(y, 0.013, 0.0035, "leather_b", [-1.2, 1.2])
	trim_ring(0.792 * H, 0.012, 0.005, "steel", [-1.6, 1.6])
	on("Spine", false)
	m("leather_a")
	torso_shell(y_waist + 0.005 * H, 0.69 * H, 4, 0.007, 30)
	# Длинный разрезной плащ: верх открыт спереди, высокий воротник-стойка.
	on("Chest", false)
	m(cloth)
	torso_shell(0.675 * H, y_sh + 0.004 * H, 12, 0.02, 30, [0.62, TAU - 0.62])
	trim_ring(y_sh + 0.003 * H, 0.022, 0.004, "cloth_c", [0.62, TAU - 0.62])
	for s in [1.0, -1.0]:
		var path := PackedVector3Array()
		for i in 9:
			var y := lerpf(0.675 * H, y_sh, i / 8.0)
			path.append(torso_pt(y, 0.62 * s if s > 0 else TAU - 0.62, 0.022))
		m("cloth_c")
		cur.tube(path, rads([0.006]), 5)
		studs(PackedVector3Array([path[2], path[4], path[6]]), 0.0055, "steel")
	# Воротник.
	m(cloth)
	var nr: float = P["neck_r"]
	cur.loft([HMesh.ring(y_neck - 0.01 * H, nr * 1.55, nr * 1.45, 0, -0.016),
		HMesh.ring(y_neck + 0.045 * H, nr * 1.4, nr * 1.3, 0, -0.02)], 20, {"arc": [0.5, TAU - 0.5]})
	var col_top := PackedVector3Array()
	for j in 17:
		var th := lerpf(0.5, TAU - 0.5, j / 16.0)
		col_top.append(Vector3(nr * 1.4 * sin(th), y_neck + 0.045 * H, -0.02 + nr * 1.3 * cos(th)))
	m("steel")
	cur.tube(col_top, rads([0.0035]), 5)
	# Талия плаща.
	on("Spine", false)
	m(cloth)
	torso_shell(y_waist - 0.02 * H, 0.69 * H, 5, 0.018, 30, [0.62, TAU - 0.62])
	# Полы: передние — на бёдрах (двигаются с ногами), задние — на тазе.
	var y0 := y_waist - 0.02 * H
	var y1 := (y_knee - 0.02 * H) if not fem else (y_knee + 0.06 * H)
	var fl := 0.55
	for s in [1.0, -1.0]:
		side = s
		on(sb("Thigh"))
		m(cloth)
		skirt(y0, y1, 0.62, 2.1, 0.022, fl)
		skirt_edge(y0, y1, 0.62, 0.022, fl, 0.006, "cloth_c")
		skirt_hem(y0, y1 + 0.004, 0.62, 2.1, 0.022, fl, 0.006, "cloth_c")
		on("Hips")
		m(cloth)
		skirt(y0, y1 - 0.03 * H, 2.12, PI - 0.05, 0.024, fl)
		skirt_edge(y0, y1 - 0.03 * H, PI - 0.05, 0.024, fl, 0.006, "cloth_c")
		skirt_hem(y0, y1 - 0.03 * H + 0.004, 2.12, PI - 0.05, 0.024, fl, 0.006, "cloth_c")
	side = 1.0
	# Знак на спине плаща.
	on("Chest", false)
	var bp := torso_pt(0.745 * H, PI, 0.028)
	rune(bp, Basis(Vector3.UP, PI), 0.05, 7)
	# Тканевый пояс-кушак с узлом и свисающими концами + кожаный ремень.
	belt(y_waist - 0.005 * H, 0.05 * H, 0.03, "cloth_c", "Hips")
	on("Hips", false)
	var kn := torso_pt(y_waist - 0.005 * H, 0.45, 0.04)
	m("cloth_c")
	cur.ellipsoid(kn, Vector3(0.03, 0.026, 0.02), 10, 6)
	for k in 2:
		var p0 := kn + Vector3(0.004 * k, -0.01, 0.006)
		var path := PackedVector3Array()
		var half := PackedVector3Array()
		for i in 7:
			var t := i / 6.0
			path.append(p0 + Vector3(0.012 * k + 0.015 * t, -0.2 * t * (1.0 - 0.15 * k), 0.012 + 0.01 * t))
			half.append(Vector3(0.018 - 0.004 * t, 0, -0.004))
		cur.ribbon(path, half)
	belt(y_waist - 0.04 * H, 0.022 * H, 0.032, "leather_b", "Hips")
	on("Hips", false)
	m("steel")
	cur.box(torso_pt(y_waist - 0.04 * H, -0.25, 0.04), Vector3(0.04, 0.03, 0.01), Basis(Vector3.UP, -0.25))
	# Лёгкие наплечники из трёх пластин и наручи.
	for s in [1.0, -1.0]:
		side = s
		_light_pauldron(3, "leather_a", "steel")
		_bracer("leather_a", "steel", 0.85)
		_leg_wraps()
	side = 1.0
	_katana()


func _light_pauldron(lames: int, mat: String, edge: String) -> void:
	on(sb("UpperArm"))
	var ar: float = P["arm_r"]
	var c := Vector3(sh_x + ar * 0.2, y_sh, -0.01)
	for k in lames:
		var top := c.y + 0.035 - k * 0.032
		var r := ar * (1.55 + 0.08 * k)
		m(mat)
		var rings := [HMesh.ring(top - 0.05, r, r * 1.05, c.x + 0.005, c.z), HMesh.ring(top, r * 0.92, r * 0.95, c.x, c.z),
			HMesh.ring(top + 0.02, r * 0.6, r * 0.7, c.x - 0.01, c.z)]
		if k > 0:
			rings = [HMesh.ring(top - 0.045, r, r * 1.05, c.x + 0.006, c.z), HMesh.ring(top, r * 0.98, r * 1.0, c.x + 0.004, c.z)]
		cur.loft(rings, 18, {"arc": [0.15, PI - 0.15 + PI * 0.7]})
		m(edge)
		var path := PackedVector3Array()
		var rb: Array = rings[0]
		for j in 13:
			path.append(HMesh.ring_point(rb, lerpf(0.15, PI - 0.15 + PI * 0.7, j / 12.0)))
		cur.tube(path, rads([0.003]), 5)


func _bracer(mat: String, edge: String, len_k: float) -> void:
	on(sb("Forearm"))
	var fr: float = P["fore_r"]
	var e := Vector3(sh_x, y_sh - l_upper, -0.01)
	var w := e + Vector3(0, -l_fore, 0)
	var y_top := w.y + l_fore * len_k
	m(mat)
	cur.loft([HMesh.ring(w.y + 0.012, fr * 0.82, fr * 0.72, w.x, w.z), HMesh.ring(lerpf(w.y, y_top, 0.5), fr * 1.08, fr * 0.98, w.x, w.z + 0.002),
		HMesh.ring(y_top, fr * 1.2, fr * 1.1, w.x, w.z + 0.002)], 18)
	m(edge)
	for yy in [w.y + 0.012, y_top]:
		var rr: float = fr * (0.84 if yy < y_top else 1.22)
		var path := PackedVector3Array()
		for j in 19:
			var th := TAU * j / 18.0
			path.append(Vector3(w.x + rr * sin(th), yy, w.z + rr * 0.92 * cos(th)))
		cur.tube(path, rads([0.003]), 5, {"caps": false})
	# Стальные полосы и руна на внешней стороне.
	for k in 3:
		var th := PI * 0.5 + (k - 1) * 0.45
		var a := Vector3(w.x + fr * 1.0 * sin(th), w.y + 0.03, w.z + fr * 0.95 * cos(th))
		var b := Vector3(w.x + fr * 1.18 * sin(th), y_top - 0.015, w.z + fr * 1.08 * cos(th))
		cur.limb(PackedVector3Array([a, b]), rads([0.004]), 5)
	rune(Vector3(w.x + fr * 1.2, lerpf(w.y, y_top, 0.5), w.z), Basis(Vector3.UP, PI * 0.5), 0.025, 3)


func _leg_wraps() -> void:
	on(sb("Shin"))
	var cr: float = P["calf_r"]
	var top: float = P.get("boot_top", 0.25) * H
	var c := Vector3(leg_x, 0, -0.01)
	m("wrap")
	for k in 5:
		var y := top - 0.025 - k * 0.022
		var path := PackedVector3Array()
		for j in 21:
			var th := TAU * j / 20.0
			var yy := y + 0.012 * (j / 20.0)
			path.append(Vector3(c.x + cr * 1.17 * sin(th), yy, c.z + cr * 1.2 * cos(th)))
		cur.tube(path, rads([0.004]), 5, {"caps": false, "flat": 0.5})


func _katana() -> void:
	# Катана в правой руке: ось рукояти — +Z (клинок смотрит вперёд), лезвие вниз.
	side = 1.0
	on("WeaponR", false)
	var g := grip_r
	var L := 0.72 if not fem else 0.68
	var hl := 0.26
	var b := Basis.IDENTITY
	# Рукоять с оплёткой.
	m("wrap")
	cur.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), g))
	# После поворота ось Y лофта смотрит в +Z модели.
	cur.loft([HMesh.ring(-hl * 0.55, 0.0135, 0.0165, 0, 0, 2.6), HMesh.ring(-hl * 0.5, 0.0145, 0.0175, 0, 0, 2.6),
		HMesh.ring(hl * 0.42, 0.0145, 0.0175, 0, 0, 2.6), HMesh.ring(hl * 0.45, 0.0135, 0.0165, 0, 0, 2.6)], 12,
		{"cap_bottom": true, "cap_top": true})
	m("leather_b")
	for k in 9:
		var y := lerpf(-hl * 0.45, hl * 0.38, k / 8.0)
		cur.box(Vector3(0, y, 0.0), Vector3(0.031, 0.008, 0.036), Basis(Vector3.UP, 0.6 if k % 2 == 0 else -0.6))
	# Навершие (касира) и муфта.
	m("steel_dark")
	cur.loft([HMesh.ring(-hl * 0.6, 0.012, 0.015), HMesh.ring(-hl * 0.55, 0.0155, 0.0185)], 12, {"cap_bottom": true})
	cur.loft([HMesh.ring(hl * 0.45, 0.0155, 0.019), HMesh.ring(hl * 0.5, 0.016, 0.0195)], 12)
	# Гарда (цуба) — диск с прорезным узором.
	m("steel_dark")
	cur.loft([HMesh.ring(hl * 0.5, 0.042, 0.05, 0, 0, 3.0), HMesh.ring(hl * 0.5 + 0.008, 0.042, 0.05, 0, 0, 3.0)], 24,
		{"cap_bottom": true, "cap_top": true})
	m("steel")
	cur.loft([HMesh.ring(hl * 0.5 - 0.001, 0.044, 0.052, 0, 0, 3.0), HMesh.ring(hl * 0.5 + 0.009, 0.044, 0.052, 0, 0, 3.0)], 24)
	m("gold")
	cur.loft([HMesh.ring(hl * 0.5 + 0.008, 0.017, 0.021), HMesh.ring(hl * 0.5 + 0.03, 0.016, 0.019)], 12)
	# Клинок с изгибом (сори): лезвие внизу (-Z в локальных = вниз в модели после поворота).
	m("blade")
	var y_b := hl * 0.5 + 0.03
	var n := 16
	var spine_pts: Array = []
	for k in n + 1:
		var t := float(k) / n
		var y := y_b + L * t
		var curve_off := 0.035 * t * t
		var wd := lerpf(0.016, 0.013, t)
		if t > 0.88:
			wd *= 1.0 - (t - 0.88) / 0.12 * 0.9
		spine_pts.append([y, curve_off, wd])
	var rows: Array = []
	for sp in spine_pts:
		var y: float = sp[0]
		var off: float = sp[1]
		var wd: float = sp[2]
		# Сечение: обух (z+) толще, лезвие (z-) острое. x — толщина.
		var row := PackedVector3Array([
			Vector3(0, y, off + wd), Vector3(0.0035, y, off + wd * 0.55), Vector3(0.003, y, off - wd * 0.2),
			Vector3(0, y, off - wd), Vector3(-0.003, y, off - wd * 0.2), Vector3(-0.0035, y, off + wd * 0.55)])
		rows.append(row)
	# Обход: точки идут по часовой при взгляде сверху → разворачиваем.
	for i in rows.size():
		var rr: PackedVector3Array = rows[i]
		rr.reverse()
		rows[i] = rr
	cur.grid(rows, true)
	var last: PackedVector3Array = rows[rows.size() - 1]
	cur._flat_end(last, Vector3(0, 1, 0))
	# Хамон — светящаяся руническая линия вдоль клинка.
	m("rune")
	var hamon := PackedVector3Array()
	for k in range(1, n - 1):
		var sp: Array = spine_pts[k]
		hamon.append(Vector3(0.0034, sp[0], sp[1] - sp[2] * 0.05 + 0.002 * sin(k * 1.7)))
	cur.limb(hamon, rads([0.0012]), 4)
	var hamon2 := PackedVector3Array()
	for p in hamon:
		hamon2.append(Vector3(-p.x, p.y, p.z))
	cur.limb(hamon2, rads([0.0012]), 4)
	for k in 4:
		var sp: Array = spine_pts[2 + k * 2]
		cur.box(Vector3(0.0036, sp[0], sp[1] + sp[2] * 0.3), Vector3(0.001, 0.012, 0.006), Basis(Vector3.FORWARD, 0.4 * (k % 2 * 2 - 1)))
	cur.pop()
	# Ножны (сая) на левом бедре, рукоятью вперёд.
	on("Hips", false)
	var hip_p := torso_pt(y_waist - 0.02 * H, 1.15, 0.05)
	var dirv := Vector3(0.12, -0.35, -1.0).normalized()
	var sb_ := Basis.looking_at(-dirv, Vector3.UP)
	cur.push(Transform3D(sb_ * Basis(Vector3.RIGHT, PI * 0.5), hip_p + Vector3(0.02, 0, 0.18)))
	m("wood")
	var sl := L + 0.06
	var srings: Array = []
	for k in 9:
		var t := k / 8.0
		srings.append(HMesh.ring(t * sl, 0.011, 0.024, 0, 0.035 * t * t, 2.4))
	cur.loft(srings, 12, {"cap_bottom": true, "cap_top": true})
	m("steel_dark")
	cur.loft([HMesh.ring(-0.002, 0.013, 0.026, 0, 0, 2.4), HMesh.ring(0.03, 0.013, 0.026, 0, 0, 2.4)], 12)
	cur.loft([HMesh.ring(sl - 0.04, 0.0125, 0.0255, 0, 0.033, 2.4), HMesh.ring(sl + 0.002, 0.0125, 0.0255, 0, 0.035, 2.4)], 12, {"cap_top": true})
	m("cloth_c")
	cur.loft([HMesh.ring(0.11, 0.0125, 0.026, 0, 0.0, 2.4), HMesh.ring(0.125, 0.0125, 0.026, 0, 0.0, 2.4)], 12)
	# Рукоять второго клинка (вакидзаси) не добавляем — только катана по описанию.
	cur.pop()
	# Сагэо — шнур от ножен к поясу.
	m("cloth_c")
	var cord := curve(hip_p + Vector3(0.01, 0.0, 0.07), hip_p + Vector3(0.03, -0.06, 0.05), hip_p + Vector3(0.03, -0.05, -0.02),
		torso_pt(y_waist - 0.01 * H, 1.5, 0.045), 8)
	cur.limb(cord, rads([0.004]), 5)


# ---------------------------------------------------------------- ПАЛАДИН

func gear_paladin() -> void:
	side = 1.0
	var big := 1.0 if not fem else 0.9
	# Кираса: нагрудник + спинная пластина.
	on("Chest", false)
	m("steel")
	_cuirass_rows(0.655 * H, 0.802 * H, 0.03, 0.012)
	trim_ring(0.802 * H, 0.032, 0.006, "gold", [-PI * 0.55, PI * 0.55])
	trim_ring(0.802 * H, 0.032, 0.006, "gold", [PI * 0.62, PI * 1.38])
	trim_ring(0.655 * H, 0.044, 0.007, "gold")
	# Рёбро жёсткости по центру и гравировка.
	m("steel")
	var keel := PackedVector3Array()
	for k in 9:
		var y := lerpf(0.665 * H, 0.79 * H, k / 8.0)
		keel.append(torso_pt(y, 0.0, 0.03 + 0.012 * (1.0 - absf(y - 0.73 * H) / (0.07 * H))) + Vector3(0, 0, 0.002))
	cur.limb(keel, rads([0.007]), 6)
	m("gold")
	for s in [1.0, -1.0]:
		for k in 3:
			var path := PackedVector3Array()
			for i in 9:
				var t := i / 8.0
				var th: float = s * (0.35 + 0.18 * k + 0.25 * t)
				var y := lerpf(0.7 * H, 0.785 * H, t) - 0.012 * k
				path.append(torso_pt(y, th, 0.044 + 0.002 * sin(t * PI)))
			cur.tube(path, rads([0.0022]), 4)
	# Священный знак: солнечный щит с сияющим ядром.
	var ec := torso_pt(0.735 * H, 0.0, 0.05) + Vector3(0, 0, 0.004)
	m("gold")
	var star := PackedVector2Array()
	for k in 16:
		var a := TAU * k / 16.0 + PI * 0.5
		var r := (0.055 if k % 2 == 0 else 0.03) * big
		star.append(Vector2(cos(a) * r, sin(a) * r))
	cur.extrude(star, 0.008, Transform3D(Basis.IDENTITY, ec), 0.15)
	m("rune")
	cur.ellipsoid(ec + Vector3(0, 0, 0.006), Vector3(0.018, 0.018, 0.008) * big, 12, 8)
	# Ворот (горжет).
	var nr: float = P["neck_r"]
	m("steel")
	cur.loft([HMesh.ring(y_neck - 0.03 * H, nr * 2.1, nr * 1.9, 0, -0.012), HMesh.ring(y_neck + 0.0 * H, nr * 1.8, nr * 1.6, 0, -0.014),
		HMesh.ring(y_neck + 0.035 * H, nr * 1.45, nr * 1.35, 0, -0.016)], 24)
	var gtop := PackedVector3Array()
	for j in 25:
		var th := TAU * j / 24.0
		gtop.append(Vector3(nr * 1.45 * sin(th), y_neck + 0.035 * H, -0.016 + nr * 1.35 * cos(th)))
	m("gold")
	cur.tube(gtop, rads([0.004]), 5, {"caps": false})
	# Щит в левой руке (кость WeaponL): поднимается, блокирует и бьёт вместе с рукой.
	_shield_arm(big)
	# Пластины живота (лямы).
	on("Spine", false)
	for k in 3:
		var y_top := 0.672 * H - k * 0.026 * H
		m("steel" if k % 2 == 0 else "steel_dark")
		_cuirass_rows(y_top - 0.034 * H, y_top, 0.034 + 0.003 * k, 0.006)
		trim_ring(y_top - 0.034 * H, 0.04 + 0.003 * k, 0.003, "gold")
	# Пояс, фолды и табард.
	belt(y_waist - 0.03 * H, 0.03 * H, 0.04, "leather_a", "Hips")
	on("Hips", false)
	m("gold")
	cur.extrude(PackedVector2Array([Vector2(-0.035, -0.025), Vector2(0.035, -0.025), Vector2(0.035, 0.025), Vector2(-0.035, 0.025)]),
		0.012, Transform3D(Basis.IDENTITY, torso_pt(y_waist - 0.03 * H, 0.0, 0.05)), 0.2)
	m("rune")
	cur.ellipsoid(torso_pt(y_waist - 0.03 * H, 0.0, 0.058), Vector3(0.01, 0.01, 0.005), 8, 5)
	for k in 2:
		var y0 := y_waist - 0.05 * H - k * 0.035 * H
		m("steel" if k == 0 else "steel_dark")
		skirt(y0, y0 - 0.05 * H, -PI * 0.92, PI * 0.92, 0.05 + 0.006 * k, 0.5, 3, 30)
		skirt_hem(y0, y0 - 0.05 * H, -PI * 0.92, PI * 0.92, 0.054 + 0.006 * k, 0.5, 0.004, "gold")
	# Табард: синие полотнища спереди и сзади с золотой каймой и знаком.
	var ty0 := y_waist - 0.06 * H
	var ty1 := y_knee - 0.03 * H
	for back in [false, true]:
		var c := PI if back else 0.0
		m("cloth_a")
		skirt(ty0, ty1, c - 0.42, c + 0.42, 0.07, 0.15, 8, 8)
		skirt_edge(ty0, ty1, c - 0.42, 0.07, 0.15, 0.005, "gold")
		skirt_edge(ty0, ty1, c + 0.42, 0.07, 0.15, 0.005, "gold")
		skirt_hem(ty0, ty1, c - 0.42, c + 0.42, 0.07, 0.15, 0.006, "gold")
		var tc := skirt_pt(lerpf(ty0, ty1, 0.55), c, ty0, 0.074, 0.15)
		var tb := Basis(Vector3.UP, c)
		m("gold")
		var cross := PackedVector2Array([Vector2(-0.008, -0.05), Vector2(0.008, -0.05), Vector2(0.008, -0.008), Vector2(0.035, -0.008),
			Vector2(0.035, 0.008), Vector2(0.008, 0.008), Vector2(0.008, 0.05), Vector2(-0.008, 0.05), Vector2(-0.008, 0.008),
			Vector2(-0.035, 0.008), Vector2(-0.035, -0.008), Vector2(-0.008, -0.008)])
		cur.extrude(cross, 0.004, Transform3D(tb, tc), 0.0)
	for s in [1.0, -1.0]:
		side = s
		_pauldron(big)
		_arm_plates(big)
		_leg_plates(big)
	side = 1.0
	_greatsword(big)


func _cuirass_rows(y0: float, y1: float, grow: float, flare: float) -> void:
	var rows: Array = []
	var n := 10
	for i in n + 1:
		var t := float(i) / n
		var y := lerpf(y0, y1, t)
		var row := PackedVector3Array()
		for j in 32:
			var th := TAU * j / 32.0
			var p := torso_pt(y, th, grow + flare * (1.0 - t) * (1.0 - t))
			row.append(p)
		rows.append(row)
	cur.grid(rows, true)


func _pauldron(big: float) -> void:
	on(sb("UpperArm"))
	var ar: float = P["arm_r"]
	var c := Vector3(sh_x + ar * 0.35, y_sh, -0.012)
	var R := ar * 2.05 * big
	# Купол.
	m("steel")
	var arc := [-0.25, PI + 0.25 + PI * 0.5]
	cur.loft([HMesh.ring(c.y - 0.075, R, R * 1.05, c.x + 0.012, c.z), HMesh.ring(c.y - 0.02, R * 0.98, R, c.x + 0.008, c.z),
		HMesh.ring(c.y + 0.035, R * 0.82, R * 0.85, c.x, c.z), HMesh.ring(c.y + 0.07, R * 0.45, R * 0.5, c.x - 0.012, c.z),
		HMesh.ring(c.y + 0.082, R * 0.05, R * 0.06, c.x - 0.02, c.z)], 24, {"arc": arc})
	_arc_trim(HMesh.ring(c.y - 0.075, R, R * 1.05, c.x + 0.012, c.z), arc, 0.006, "gold")
	# Гребень и руна.
	m("gold")
	var ridge := PackedVector3Array()
	for k in 7:
		var t := k / 6.0
		var th := lerpf(-0.1, PI + 0.1, t)
		ridge.append(Vector3(c.x + 0.02 + R * 0.55 * sin(t * PI) * 0.0 + R * 0.62, c.y + 0.065 - 0.02 * absf(t - 0.5), c.z + lerpf(R * 0.55, -R * 0.55, t)))
	cur.limb(ridge, rads([0.005]), 5)
	rune(Vector3(c.x + R * 0.98, c.y - 0.02, c.z), Basis(Vector3.UP, PI * 0.5), 0.035, 11)
	# Нижние пластины.
	for k in 3:
		var top := c.y - 0.06 - k * 0.04
		var r2 := R * (1.0 - 0.04 * k)
		m("steel" if k % 2 == 1 else "steel_dark")
		var a2 := [0.15, PI - 0.15 + PI * 0.7]
		var rr := [HMesh.ring(top - 0.05, r2 * 0.98, r2 * 1.0, c.x + 0.016, c.z), HMesh.ring(top, r2 * 0.96, r2 * 0.98, c.x + 0.012, c.z)]
		cur.loft(rr, 20, {"arc": a2})
		_arc_trim(rr[0], a2, 0.004, "gold")


func _arc_trim(r: Array, arc: Array, rad: float, mat: String) -> void:
	m(mat)
	var path := PackedVector3Array()
	for j in 17:
		path.append(HMesh.ring_point(r, lerpf(arc[0], arc[1], j / 16.0)))
	cur.tube(path, rads([rad]), 5)


func _arm_plates(big: float) -> void:
	var ar: float = P["arm_r"]
	var fr: float = P["fore_r"]
	var s0 := Vector3(sh_x, y_sh, -0.01)
	var e := s0 + Vector3(0, -l_upper, 0)
	var w := e + Vector3(0, -l_fore, 0)
	on(sb("UpperArm"))
	m("steel_dark")
	cur.loft([HMesh.ring(e.y + 0.05, ar * 1.12, ar * 1.15, e.x, e.z), HMesh.ring(e.y + l_upper * 0.55, ar * 1.2, ar * 1.22, e.x, e.z)], 18)
	# Налокотник.
	on(sb("Forearm"))
	m("steel")
	cur.ellipsoid(e + Vector3(0.004, -0.004, -0.012), Vector3(ar * 1.05, ar * 1.1, ar * 1.1), 14, 8)
	cur.ellipsoid(e + Vector3(ar * 0.9, -0.01, -0.01), Vector3(0.012, ar * 1.0, ar * 1.0), 10, 6)
	# Наруч.
	m("steel")
	cur.loft([HMesh.ring(w.y + 0.015, fr * 1.05, fr * 0.95, w.x, w.z), HMesh.ring(lerpf(w.y, e.y, 0.5), fr * 1.25, fr * 1.15, w.x, w.z),
		HMesh.ring(e.y - 0.04, fr * 1.3, fr * 1.2, e.x, e.z)], 20)
	for yy in [w.y + 0.03, e.y - 0.05]:
		var path := PackedVector3Array()
		var rr: float = fr * (1.12 if yy < e.y - 0.1 else 1.32)
		for j in 21:
			var th := TAU * j / 20.0
			path.append(Vector3(w.x + rr * sin(th), yy, w.z + rr * 0.93 * cos(th)))
		m("gold")
		cur.tube(path, rads([0.0035]), 5, {"caps": false})
	rune(Vector3(w.x + fr * 1.28, lerpf(w.y, e.y, 0.5), w.z), Basis(Vector3.UP, PI * 0.5), 0.03, 17)
	# Раструб латной перчатки.
	on(sb("Hand"))
	m("steel")
	cur.loft([HMesh.ring(w.y - 0.035, fr * 1.0, fr * 1.15, w.x - 0.004, w.z), HMesh.ring(w.y + 0.01, fr * 1.25, fr * 1.3, w.x, w.z)], 18)
	m("steel_dark")
	cur.loft([HMesh.ring(w.y - 0.075, 0.022, 0.046, w.x + 0.004, w.z, 3.0), HMesh.ring(w.y - 0.03, 0.022, 0.048, w.x + 0.004, w.z, 3.0)], 14,
		{"arc": [0.2, PI - 0.2]})


func _leg_plates(big: float) -> void:
	var tr: float = P["thigh_r"]
	var cr: float = P["calf_r"]
	var hip := Vector3(leg_x, y_hip, 0)
	var knee := Vector3(leg_x, y_knee, 0.005)
	# Набедренники (тассеты) — сталь на бедре, спереди-сбоку.
	on(sb("Thigh"))
	m("steel")
	cur.loft([HMesh.ring(knee.y + 0.05, tr * 0.95, tr * 0.98, knee.x, knee.z + 0.004), HMesh.ring(hip.y - 0.06, tr * 1.18, tr * 1.15, hip.x + 0.004, hip.z)],
		18, {"arc": [-1.2, 2.2]})
	for k in 2:
		var y0 := hip.y - 0.07 * H - k * 0.05 * H
		m("steel_dark" if k == 0 else "steel")
		cur.loft([HMesh.ring(y0 - 0.055 * H, tr * 1.3, tr * 1.25, hip.x + 0.01, hip.z), HMesh.ring(y0, tr * 1.22, tr * 1.2, hip.x + 0.006, hip.z)],
			18, {"arc": [-0.6, 2.0]})
		_arc_trim(HMesh.ring(y0 - 0.055 * H, tr * 1.3, tr * 1.25, hip.x + 0.01, hip.z), [-0.6, 2.0], 0.0035, "gold")
	# Наколенник.
	m("steel")
	cur.ellipsoid(knee + Vector3(0, 0.005, cr * 0.75), Vector3(cr * 1.05, cr * 1.2, cr * 0.65), 14, 8)
	m("gold")
	cur.ellipsoid(knee + Vector3(0, 0.005, cr * 1.38), Vector3(0.014, 0.014, 0.006), 8, 5)
	# Поножи.
	on(sb("Shin"))
	m("steel")
	var top: float = P.get("boot_top", 0.25) * H
	cur.loft([HMesh.ring(y_ankle + 0.035 * H, cr * 0.95, cr * 0.98, knee.x, knee.z - 0.008),
		HMesh.ring(knee.y - 0.12 * H, cr * 1.25, cr * 1.28, knee.x, knee.z - 0.012),
		HMesh.ring(knee.y - 0.035 * H, cr * 1.12, cr * 1.15, knee.x, knee.z - 0.008)], 20)
	var gl := PackedVector3Array()
	for k in 7:
		var y := lerpf(y_ankle + 0.04 * H, knee.y - 0.04 * H, k / 6.0)
		var prof := g(y - (knee.y - 0.12 * H), 0.1 * H)
		gl.append(Vector3(knee.x, y, knee.z - 0.008 + cr * lerpf(1.0, 1.29, prof) + 0.002))
	m("gold")
	cur.limb(gl, rads([0.0035]), 5)
	# Сабатоны — пластины на стопе.
	on(sb("Foot"))
	var fl := 0.15 * H
	m("steel")
	cur.ellipsoid(Vector3(leg_x + 0.004, 0.045, -0.01 + fl * 0.45), Vector3(0.048 * H * 0.55, 0.035, fl * 0.32), 14, 8)


func _shield_back(big: float) -> void:
	on("Chest", false)
	var c := torso_pt(0.73 * H, PI, 0.07) + Vector3(0, 0, -0.03)
	var b := Basis(Vector3.UP, PI) * Basis(Vector3.FORWARD, 0.12)
	var Wd := 0.3 * big
	var Ht := 0.5 * big
	var outline := PackedVector2Array()
	for k in 25:
		var t := k / 24.0
		var a := lerpf(0.0, PI, t)
		outline.append(Vector2(cos(a) * Wd, Ht * 0.35 + sin(a) * Ht * 0.12))
	for k in range(1, 12):
		var t := k / 12.0
		outline.append(Vector2(-Wd * (1.0 - pow(t, 1.6)), Ht * 0.35 - t * Ht * 1.05))
	outline.append(Vector2(0, -Ht * 0.72))
	for k in range(11, 0, -1):
		var t := k / 12.0
		outline.append(Vector2(Wd * (1.0 - pow(t, 1.6)), Ht * 0.35 - t * Ht * 1.05))
	outline.reverse()
	m("steel_dark")
	cur.extrude(outline, 0.03, Transform3D(b, c), 0.05)
	m("cloth_a")
	var inner := PackedVector2Array()
	for p in outline:
		inner.append(p * 0.86 + Vector2(0, 0.01))
	cur.extrude(inner, 0.012, Transform3D(b, c + b * Vector3(0, 0, 0.018)), 0.0)
	m("gold")
	var rim := PackedVector3Array()
	for p in outline:
		rim.append(c + b * Vector3(p.x, p.y, 0.017))
	rim.append(rim[0])
	cur.tube(rim, rads([0.008]), 6, {"caps": false})
	var sun := PackedVector2Array()
	for k in 16:
		var a := TAU * k / 16.0 + PI * 0.5
		var r := (0.12 if k % 2 == 0 else 0.065) * big
		sun.append(Vector2(cos(a) * r, sin(a) * r + 0.02))
	cur.extrude(sun, 0.012, Transform3D(b, c + b * Vector3(0, 0, 0.026)), 0.15)
	m("rune")
	cur.ellipsoid(c + b * Vector3(0, 0.02, 0.036), Vector3(0.035, 0.035, 0.012) * big, 12, 8, b)
	# Ремень щита через грудь.
	m("leather_a")
	var strap := PackedVector3Array()
	for k in 21:
		var th := lerpf(-2.4, 0.9, k / 20.0)
		var y := lerpf(0.79 * H, 0.665 * H, k / 20.0)
		strap.append(torso_pt(y, th, 0.05))
	cur.tube(strap, rads([0.022]), 6, {"flat": 0.25, "up": Vector3.UP})


## Щит паладина в левой руке. Ручка в кулаке (центр кости WeaponL), лицевая сторона смотрит наружу (+X);
## анимации поворачивают руку и кость WeaponL, чтобы закрыться щитом спереди.
func _shield_arm(big: float) -> void:
	side = 1.0
	on("WeaponL", false)
	var g := grip_l
	var c := g + Vector3(0.055, 0.04, 0.0)
	var b := Basis(Vector3.UP, PI * 0.5)
	var Wd := 0.27 * big
	var Ht := 0.5 * big
	var outline := PackedVector2Array()
	for k in 25:
		var t := k / 24.0
		var a := lerpf(0.0, PI, t)
		outline.append(Vector2(cos(a) * Wd, Ht * 0.35 + sin(a) * Ht * 0.12))
	for k in range(1, 12):
		var t := k / 12.0
		outline.append(Vector2(-Wd * (1.0 - pow(t, 1.6)), Ht * 0.35 - t * Ht * 1.05))
	outline.append(Vector2(0, -Ht * 0.72))
	for k in range(11, 0, -1):
		var t := k / 12.0
		outline.append(Vector2(Wd * (1.0 - pow(t, 1.6)), Ht * 0.35 - t * Ht * 1.05))
	outline.reverse()
	m("steel_dark")
	cur.extrude(outline, 0.03, Transform3D(b, c), 0.05)
	m("cloth_a")
	var inner := PackedVector2Array()
	for p in outline:
		inner.append(p * 0.86 + Vector2(0, 0.01))
	cur.extrude(inner, 0.012, Transform3D(b, c + b * Vector3(0, 0, 0.018)), 0.0)
	m("gold")
	var rim := PackedVector3Array()
	for p in outline:
		rim.append(c + b * Vector3(p.x, p.y, 0.017))
	rim.append(rim[0])
	cur.tube(rim, rads([0.008]), 6, {"caps": false})
	var sun := PackedVector2Array()
	for k in 16:
		var a := TAU * k / 16.0 + PI * 0.5
		var r := (0.12 if k % 2 == 0 else 0.065) * big
		sun.append(Vector2(cos(a) * r, sin(a) * r + 0.02))
	cur.extrude(sun, 0.012, Transform3D(b, c + b * Vector3(0, 0, 0.026)), 0.15)
	m("rune")
	cur.ellipsoid(c + b * Vector3(0, 0.02, 0.036), Vector3(0.035, 0.035, 0.012) * big, 12, 8, b)
	# Обратная сторона: кожаная рукоять в кулаке и металлические крепления.
	m("leather_a")
	cur.limb(PackedVector3Array([g + Vector3(0.04, 0.0, -0.06), g + Vector3(0.0, 0.0, -0.045), g + Vector3(0.0, 0.0, 0.045), g + Vector3(0.04, 0.0, 0.06)]),
		rads([0.011]), 6)
	m("steel")
	cur.box(g + Vector3(0.035, 0.0, -0.065), Vector3(0.02, 0.03, 0.014))
	cur.box(g + Vector3(0.035, 0.0, 0.065), Vector3(0.02, 0.03, 0.014))


func _greatsword(big: float) -> void:
	side = 1.0
	on("WeaponR", false)
	var g := grip_r
	var L := 1.2 * big
	var gl := 0.32 * big
	cur.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), g + Vector3(0, 0, -0.04)))
	m("leather_a")
	cur.loft([HMesh.ring(-gl * 0.6, 0.016, 0.019), HMesh.ring(gl * 0.4, 0.017, 0.02)], 12)
	m("gold")
	for k in 6:
		var y := lerpf(-gl * 0.55, gl * 0.35, k / 5.0)
		cur.loft([HMesh.ring(y - 0.004, 0.0185, 0.0215), HMesh.ring(y + 0.004, 0.0185, 0.0215)], 12)
	# Навершие с камнем.
	m("gold")
	cur.ellipsoid(Vector3(0, -gl * 0.6 - 0.028, 0), Vector3(0.034, 0.03, 0.034), 14, 8)
	m("rune")
	cur.ellipsoid(Vector3(0.0, -gl * 0.6 - 0.028, 0.03), Vector3(0.012, 0.012, 0.008), 8, 5)
	cur.ellipsoid(Vector3(0.0, -gl * 0.6 - 0.028, -0.03), Vector3(0.012, 0.012, 0.008), 8, 5)
	# Гарда — широкая, с изгибом к клинку и магическим ядром.
	var gy := gl * 0.42
	m("gold")
	var guard := PackedVector3Array()
	for k in 13:
		var t := k / 12.0
		var x := lerpf(-0.2, 0.2, t) * big
		guard.append(Vector3(0, gy + 0.03 * pow(absf(t - 0.5) * 2.0, 2.0), x))
	cur.limb(guard, rads([0.02, 0.019, 0.017, 0.016, 0.016, 0.017, 0.02, 0.017, 0.016, 0.016, 0.017, 0.019, 0.02]), 10, {"flat": 0.7})
	m("steel_dark")
	cur.loft([HMesh.ring(gy - 0.03, 0.026, 0.06, 0, 0, 3.0), HMesh.ring(gy + 0.045, 0.026, 0.06, 0, 0, 3.0)], 18, {"cap_bottom": true, "cap_top": true})
	m("rune")
	cur.ellipsoid(Vector3(0.027, gy + 0.008, 0), Vector3(0.006, 0.022, 0.022), 10, 6)
	cur.ellipsoid(Vector3(-0.027, gy + 0.008, 0), Vector3(0.006, 0.022, 0.022), 10, 6)
	# Клинок: широкий, с долом, рикассо и острым концом.
	m("blade")
	var yb := gy + 0.045
	var rows: Array = []
	var n := 14
	for k in n + 1:
		var t := float(k) / n
		var y := yb + L * t
		var wd := 0.042 * big * (1.0 - 0.25 * t)
		if t > 0.85:
			wd *= 1.0 - (t - 0.85) / 0.15 * 0.97
		var th := 0.0075 * (1.0 - 0.4 * t)
		rows.append(PackedVector3Array([Vector3(th, y, 0), Vector3(th * 0.35, y, wd), Vector3(-th * 0.35, y, wd), Vector3(-th, y, 0),
			Vector3(-th * 0.35, y, -wd), Vector3(th * 0.35, y, -wd)]))
	cur.grid(rows, true)
	cur._flat_end(rows[rows.size() - 1], Vector3.UP)
	cur._flat_end(rows[0], Vector3.DOWN)
	# Дол со светящимися письменами.
	for s in [1.0, -1.0]:
		m("steel_dark")
		cur.box(Vector3(0.0069 * s, yb + L * 0.36, 0), Vector3(0.0012, L * 0.6, 0.013 * big))
		m("rune")
		for k in 9:
			var y := yb + L * (0.1 + 0.075 * k)
			cur.box(Vector3(0.0076 * s, y, 0), Vector3(0.0006, 0.022, 0.006), Basis(Vector3.RIGHT, 0.0) * Basis(Vector3(1, 0, 0), 0.5 * ((k % 3) - 1)))
	cur.pop()


# ---------------------------------------------------------------- ЛУЧНИК

func gear_archer() -> void:
	side = 1.0
	# Кожаная куртка без рукавов с запахом, прострочкой и шнуровкой.
	on("Chest", false)
	m("leather_b")
	torso_shell(0.672 * H, 0.796 * H, 10, 0.011, 30)
	trim_ring(0.796 * H, 0.013, 0.004, "leather_a")
	var flap := PackedVector3Array()
	for k in 9:
		var t := k / 8.0
		flap.append(torso_pt(lerpf(0.68 * H, 0.79 * H, t), lerpf(0.55, -0.35, t), 0.016))
	m("leather_a")
	cur.limb(flap, rads([0.005]), 5)
	studs(PackedVector3Array([flap[1], flap[3], flap[5], flap[7]]), 0.005, "gold")
	on("Spine", false)
	m("leather_b")
	torso_shell(y_waist - 0.03 * H, 0.69 * H, 5, 0.01, 30)
	# Короткий плащ-капюшон (пелерина) на плечах.
	on("Chest", false)
	m("cloth_c")
	var mant := [0.82 * H, 0.745 * H]
	torso_shell(mant[1], y_sh + 0.01 * H, 8, 0.03, 30, [0.75, TAU - 0.75], 0.02)
	trim_ring(mant[1], 0.05, 0.004, "gold", [0.75, TAU - 0.75])
	# Откинутый капюшон за шеей.
	m("cloth_c")
	var hc := Vector3(0, y_neck + 0.01 * H, -P["neck_r"] * 1.6 - 0.035)
	cur.loft([HMesh.ring(hc.y - 0.07, 0.11, 0.05, 0, hc.z - 0.01), HMesh.ring(hc.y - 0.02, 0.12, 0.065, 0, hc.z - 0.015),
		HMesh.ring(hc.y + 0.03, 0.1, 0.06, 0, hc.z - 0.012), HMesh.ring(hc.y + 0.05, 0.06, 0.04, 0, hc.z - 0.005)], 16, {"cap_top": true})
	# Перевязь колчана (Рэн) / ремень сумки (Юна) через грудь.
	m("leather_a")
	var strap := PackedVector3Array()
	for k in 25:
		var th := lerpf(-2.6, 0.75, k / 24.0)
		var y := lerpf(0.8 * H, 0.655 * H, k / 24.0)
		strap.append(torso_pt(y, th, 0.024 if absf(th) < PI * 0.75 else 0.045))
	cur.tube(strap, rads([0.017]), 6, {"flat": 0.22, "up": Vector3.UP})
	studs(PackedVector3Array([strap[16], strap[19]]), 0.006, "gold")
	# Пояса и сумки.
	belt(y_waist - 0.03 * H, 0.026 * H, 0.03, "leather_a", "Hips")
	on("Hips", false)
	m("gold")
	cur.box(torso_pt(y_waist - 0.03 * H, 0.0, 0.035), Vector3(0.036, 0.03, 0.008))
	belt(y_waist - 0.065 * H, 0.016 * H, 0.04, "leather_b", "Hips")
	on("Hips", false)
	for th in [0.95, -1.0, 2.4]:
		var pp := torso_pt(y_waist - 0.055 * H, th, 0.055)
		var bb := Basis(Vector3.UP, th)
		m("leather_b")
		cur.extrude(PackedVector2Array([Vector2(-0.045, -0.06), Vector2(0.045, -0.06), Vector2(0.05, 0.02), Vector2(-0.05, 0.02)]),
			0.035, Transform3D(bb, pp), 0.12)
		m("leather_a")
		cur.extrude(PackedVector2Array([Vector2(-0.05, -0.01), Vector2(0.05, -0.01), Vector2(0.052, 0.024), Vector2(-0.052, 0.024)]),
			0.04, Transform3D(bb, pp + bb * Vector3(0, 0, 0.004)), 0.1)
		m("gold")
		cur.ellipsoid(pp + bb * Vector3(0, -0.006, 0.024), Vector3(0.006, 0.006, 0.004), 6, 4)
	# Короткие полы куртки по бокам.
	for s in [1.0, -1.0]:
		side = s
		on(sb("Thigh"))
		m("leather_b")
		skirt(y_waist - 0.05 * H, y_hip - 0.08 * H, 0.9, 2.2, 0.035, 0.4, 4, 8)
		skirt_hem(y_waist - 0.05 * H, y_hip - 0.08 * H, 0.9, 2.2, 0.035, 0.4, 0.004, "leather_a")
	side = 1.0
	for s in [1.0, -1.0]:
		side = s
		_light_pauldron(2, "leather_a", "gold")
		_archer_bracer(s > 0)
		_archer_legs()
	side = 1.0
	# Ремень с подсумком на левом бедре.
	side = 1.0
	on("ThighL", false)
	var tr: float = P["thigh_r"]
	var tp := Vector3(leg_x, y_hip - 0.1 * H, 0)
	m("leather_a")
	cur.loft([HMesh.ring(tp.y - 0.012, tr * 1.05, tr * 1.05, tp.x, tp.z), HMesh.ring(tp.y + 0.012, tr * 1.05, tr * 1.05, tp.x, tp.z)], 18)
	m("leather_b")
	cur.extrude(PackedVector2Array([Vector2(-0.035, -0.05), Vector2(0.035, -0.05), Vector2(0.035, 0.02), Vector2(-0.035, 0.02)]), 0.03,
		Transform3D(Basis(Vector3.UP, PI * 0.5), tp + Vector3(tr * 1.15, 0, 0)), 0.1)
	_quiver(not fem)
	_longbow()


func _archer_bracer(left: bool) -> void:
	on(sb("Forearm"))
	var fr: float = P["fore_r"]
	var e := Vector3(sh_x, y_sh - l_upper, -0.01)
	var w := e + Vector3(0, -l_fore, 0)
	var y_top := w.y + l_fore * (0.85 if left else 0.55)
	m("leather_a")
	cur.loft([HMesh.ring(w.y + 0.012, fr * 0.84, fr * 0.74, w.x, w.z), HMesh.ring(lerpf(w.y, y_top, 0.5), fr * 1.1, fr * 1.0, w.x, w.z),
		HMesh.ring(y_top, fr * 1.2, fr * 1.1, w.x, w.z)], 18)
	m("gold")
	for yy in [w.y + 0.02, y_top - 0.008]:
		var rr: float = fr * (0.92 if yy < y_top - 0.01 else 1.22)
		var path := PackedVector3Array()
		for j in 19:
			var th := TAU * j / 18.0
			path.append(Vector3(w.x + rr * sin(th), yy, w.z + rr * 0.92 * cos(th)))
		cur.tube(path, rads([0.0025]), 4, {"caps": false})
	if left:
		# Защитная пластина на внутренней стороне (от тетивы) с гравировкой.
		m("leather_b")
		cur.loft([HMesh.ring(w.y + 0.02, fr * 1.13, fr * 1.05, w.x, w.z), HMesh.ring(y_top - 0.02, fr * 1.24, fr * 1.15, w.x, w.z)], 14,
			{"arc": [PI * 0.9, PI * 1.9]})
		rune(Vector3(w.x - fr * 1.2, lerpf(w.y, y_top, 0.5), w.z), Basis(Vector3.UP, -PI * 0.5), 0.028, 23)
	# Шнуровка.
	m("string")
	for k in 4:
		var y := lerpf(w.y + 0.03, y_top - 0.02, k / 3.0)
		var a := Vector3(w.x + fr * 1.15 * sin(PI * 0.82), y, w.z + fr * 1.05 * cos(PI * 0.82))
		var b := Vector3(w.x + fr * 1.15 * sin(PI * 1.18), y + 0.012, w.z + fr * 1.05 * cos(PI * 1.18))
		cur.limb(PackedVector3Array([a, b]), rads([0.0015]), 4)


func _archer_legs() -> void:
	var cr: float = P["calf_r"]
	var knee := Vector3(leg_x, y_knee, 0.005)
	on(sb("Shin"))
	# Наколенник и щитки голени (кожа + тёмный металл).
	m("steel_dark")
	cur.ellipsoid(knee + Vector3(0, -0.01, cr * 0.72), Vector3(cr * 0.95, cr * 1.05, cr * 0.55), 12, 8)
	m("leather_a")
	var top: float = P.get("boot_top", 0.25) * H
	cur.loft([HMesh.ring(top - 0.01, cr * 1.18, cr * 1.2, knee.x, knee.z - 0.008), HMesh.ring(knee.y - 0.04 * H, cr * 1.13, cr * 1.15, knee.x, knee.z - 0.006)],
		14, {"arc": [-1.2, 1.2]})
	m("gold")
	cur.ellipsoid(knee + Vector3(0, -0.012, cr * 1.28), Vector3(0.009, 0.009, 0.005), 6, 4)
	# Отворот сапога и ремешки.
	m("leather_a")
	cur.loft([HMesh.ring(top - 0.035, cr * 1.22, cr * 1.24, knee.x, knee.z - 0.008), HMesh.ring(top + 0.012, cr * 1.26, cr * 1.28, knee.x, knee.z - 0.008)], 18)
	on(sb("Foot"))
	m("leather_a")
	var ank := Vector3(leg_x, y_ankle, -0.01)
	var path := PackedVector3Array()
	for j in 19:
		var th := TAU * j / 18.0
		path.append(Vector3(ank.x + cr * 0.85 * sin(th), ank.y + 0.012 + 0.012 * cos(th), ank.z + cr * 0.95 * cos(th)))
	cur.tube(path, rads([0.006]), 5, {"caps": false, "flat": 0.4})
	m("gold")
	cur.box(Vector3(ank.x + cr * 0.86, ank.y + 0.012, ank.z), Vector3(0.006, 0.016, 0.014))


func _arrow(base: Vector3, dir: Vector3, length: float, head: int) -> void:
	var tip := base + dir * length
	m("wood")
	cur.limb(PackedVector3Array([base, tip - dir * 0.03]), rads([0.0042]), 6)
	# Оперение.
	m("feather")
	var up := Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT
	for k in 3:
		var a := TAU * k / 3.0
		var sv := dir.cross(up).normalized().rotated(dir, a)
		cur.quad(base + dir * 0.02, base + dir * 0.13, base + dir * 0.11 + sv * 0.014, base + dir * 0.025 + sv * 0.018)
		cur.quad(base + dir * 0.025 + sv * 0.018, base + dir * 0.11 + sv * 0.014, base + dir * 0.13, base + dir * 0.02)
	# Наконечники разных форм: широкий, гранёный (бронебойный), магический.
	match head:
		0:
			m("steel")
			var sv := dir.cross(up).normalized()
			cur.extrude(PackedVector2Array([Vector2(-0.012, 0), Vector2(0.012, 0), Vector2(0.0, 0.05)]), 0.003,
				Transform3D(Basis(sv, dir, sv.cross(dir)), tip - dir * 0.035), 0.0)
		1:
			m("steel_dark")
			cur.limb(PackedVector3Array([tip - dir * 0.035, tip]), rads([0.0055, 0.0005]), 6)
		2:
			m("rune")
			cur.limb(PackedVector3Array([tip - dir * 0.04, tip]), rads([0.007, 0.0006]), 6)


func _quiver(on_back: bool) -> void:
	var bone := "Chest" if on_back else "Hips"
	on(bone, false)
	var c: Vector3
	var dirv: Vector3
	if on_back:
		c = torso_pt(0.69 * H, PI, 0.09) + Vector3(0.04, 0, -0.01)
		dirv = Vector3(-0.38, 1.0, -0.12).normalized()
	else:
		c = torso_pt(y_hip - 0.02 * H, -2.0, 0.08)
		dirv = Vector3(-0.15, 0.6, -0.8).normalized()
	# Ось Y базиса b = dirv.
	var b := Basis(dirv.cross(Vector3.FORWARD).normalized(), dirv, dirv.cross(dirv.cross(Vector3.FORWARD)).normalized() * -1.0)
	var ql := 0.5
	cur.push(Transform3D(b, c - dirv * ql * 0.45))
	m("leather_b")
	cur.loft([HMesh.ring(0, 0.04, 0.032, 0, 0, 2.4), HMesh.ring(0.05, 0.046, 0.036, 0, 0, 2.4), HMesh.ring(ql, 0.052, 0.04, 0, 0, 2.4)], 16,
		{"cap_bottom": true})
	m("gold")
	for y in [0.06, ql - 0.015]:
		cur.loft([HMesh.ring(y - 0.008, 0.049 + y * 0.01, 0.038 + y * 0.01, 0, 0, 2.4), HMesh.ring(y + 0.008, 0.049 + y * 0.01, 0.038 + y * 0.01, 0, 0, 2.4)], 16)
	m("leather_a")
	cur.extrude(PackedVector2Array([Vector2(-0.02, 0.1), Vector2(0.02, 0.1), Vector2(0.02, 0.4), Vector2(-0.02, 0.4)]), 0.006,
		Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.04)), 0.0)
	rune(Vector3(0, 0.25, 0.046), Basis.IDENTITY, 0.03, 31)
	cur.pop()
	# Стрелы (разные наконечники) торчат оперением вверх.
	var k := 0
	for ix in 3:
		for iz in 3:
			var off := b * Vector3((ix - 1) * 0.022, 0, (iz - 1) * 0.018)
			var base := c + dirv * (ql * 0.55 + 0.1 + 0.01 * ((ix + iz) % 2)) + off
			_arrow(base, -dirv, 0.75, k % 3)
			k += 1


func _longbow() -> void:
	side = 1.0
	on("WeaponL", false)
	var g := grip_l
	var L := 1.55 if not fem else 1.45
	# Лук в левой руке: плечи вдоль ±Y модели (вертикально), спинка смотрит вперёд (+Z) — поворачивается анимацией.
	var pts_u := PackedVector3Array()
	var pts_d := PackedVector3Array()
	var radu := PackedFloat32Array()
	var n := 12
	for k in n + 1:
		var t := float(k) / n
		var y := t * L * 0.5
		# Изгиб плеча назад к лучнику и загиб кончика вперёд (рекурв).
		var z := -0.09 * pow(t, 1.6) + 0.06 * pow(maxf(0.0, (t - 0.82) / 0.18), 2.0)
		pts_u.append(g + Vector3(0, y, z + 0.02))
		pts_d.append(g + Vector3(0, -y, z + 0.02))
		radu.append(lerpf(0.016, 0.006, pow(t, 0.8)))
	m("wood")
	cur.tube(pts_u, radu, 8, {"flat": 0.55, "up": Vector3.RIGHT})
	cur.tube(pts_d, radu, 8, {"flat": 0.55, "up": Vector3.RIGHT})
	# Рукоять: обмотка, металлические накладки, гравировка-руны.
	m("wrap")
	cur.loft([HMesh.ring(g.y - 0.06, 0.017, 0.02, g.x, g.z + 0.02), HMesh.ring(g.y + 0.06, 0.017, 0.02, g.x, g.z + 0.02)], 12)
	m("gold")
	for y in [g.y - 0.065, g.y + 0.065]:
		cur.loft([HMesh.ring(y - 0.008, 0.0185, 0.0215, g.x, g.z + 0.02), HMesh.ring(y + 0.008, 0.0185, 0.0215, g.x, g.z + 0.02)], 12)
	m("steel")
	for pts_arr in [pts_u, pts_d]:
		var tipv: Vector3 = pts_arr[n]
		cur.ellipsoid(tipv, Vector3(0.007, 0.022, 0.009), 8, 6)
		var mid: Vector3 = pts_arr[3]
		cur.ellipsoid(mid, Vector3(0.012, 0.03, 0.011), 8, 6)
	m("rune")
	for s in [1.0, -1.0]:
		for k in 3:
			var p: Vector3 = (pts_u if s > 0 else pts_d)[2 + k]
			cur.box(p + Vector3(0.0, 0, 0.012), Vector3(0.004, 0.022, 0.002), Basis(Vector3.FORWARD, 0.4 * (k % 2 * 2 - 1)))
	# Тетива — отдельная кость BowString: во время натяжения её заменяет живая тетива до руки.
	var su: Vector3 = pts_u[n] + Vector3(0, -0.01, -0.006)
	var sd: Vector3 = pts_d[n] + Vector3(0, 0.01, -0.006)
	ensure_bone("BowString", "WeaponL", g)
	on("BowString", false)
	m("string")
	cur.limb(PackedVector3Array([su, sd]), rads([0.0016]), 4)
	bow_tips = [su - g, sd - g]

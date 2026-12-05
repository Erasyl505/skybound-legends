extends RefCounted
## Тело героя: пропорции, скелет из шарниров (Node3D), торс, руки, кисти, ноги,
## голова с лицом (глаза, брови, нос, губы, уши) и причёски из прядей.
## Всё моделируется в «пространстве модели» в позе покоя (смотрит в +Z, стоит на y = 0),
## каждая деталь привязывается к кости; при сборке вершины переводятся в локальные координаты кости.

const HMesh := preload("res://Characters/Heroes/tools/hero_mesh.gd")

var P: Dictionary
var H := 1.78
var hh := 0.23
var fem := false
var side := 1.0
var bones := {}
var bone_order: Array[String] = []
var meshes := {}
var cur: HMesh
var rng := RandomNumberGenerator.new()

# Ориентиры по высоте.
var y_ankle := 0.0
var y_knee := 0.0
var y_hip := 0.0
var y_crotch := 0.0
var y_waist := 0.0
var y_chest := 0.0
var y_sh := 0.0
var y_neck := 0.0
var y_chin := 0.0
var sh_x := 0.19
var leg_x := 0.09
var l_upper := 0.33
var l_fore := 0.26
var head_z := 0.0


# ---------------------------------------------------------------- инфраструктура

func setup_body(p: Dictionary) -> void:
	P = p
	H = P["height"]
	fem = P["female"]
	rng.seed = P.get("seed", 7)
	hh = H * (0.131 if fem else 0.127)
	y_ankle = 0.045 * H
	y_knee = 0.285 * H
	y_hip = (0.525 if fem else 0.53) * H
	y_crotch = y_hip - 0.055 * H
	y_waist = (0.618 if fem else 0.61) * H
	y_chest = 0.72 * H
	y_sh = 0.815 * H
	y_neck = 0.835 * H
	y_chin = H - hh
	sh_x = P["shoulder"]
	leg_x = P["hip_w"] * 0.52
	l_upper = 0.188 * H
	l_fore = 0.148 * H
	head_z = 0.012 * H

	add_bone("Hips", "", Vector3(0, y_hip, 0))
	add_bone("Spine", "Hips", Vector3(0, y_waist - 0.01 * H, 0))
	add_bone("Chest", "Spine", Vector3(0, 0.69 * H, -0.005))
	add_bone("Neck", "Chest", Vector3(0, y_neck, -0.01))
	add_bone("Head", "Neck", Vector3(0, y_chin + 0.22 * hh, head_z - 0.05 * hh))
	for s in [1.0, -1.0]:
		var n := "L" if s > 0 else "R"
		add_bone("UpperArm" + n, "Chest", Vector3(sh_x * s, y_sh, -0.01))
		add_bone("Forearm" + n, "UpperArm" + n, Vector3(sh_x * s, y_sh - l_upper, -0.01))
		add_bone("Hand" + n, "Forearm" + n, Vector3(sh_x * s, y_sh - l_upper - l_fore, -0.01))
		add_bone("Thigh" + n, "Hips", Vector3(leg_x * s, y_hip, 0))
		add_bone("Shin" + n, "Thigh" + n, Vector3(leg_x * s, y_knee, 0.005))
		add_bone("Foot" + n, "Shin" + n, Vector3(leg_x * s, y_ankle, -0.01))


func add_bone(n: String, parent: String, origin: Vector3) -> void:
	bones[n] = {"parent": parent, "origin": origin}
	bone_order.append(n)


func ensure_bone(n: String, parent: String, o: Vector3) -> void:
	if not bones.has(n):
		add_bone(n, parent, o)


func origin(n: String) -> Vector3:
	return bones[n]["origin"]


## Выбрать кость (и сбросить преобразование с учётом текущей стороны side).
func on(bone: String, mirror: bool = true) -> HMesh:
	if not meshes.has(bone):
		meshes[bone] = HMesh.new()
	if bone == "Ponytail":
		ensure_bone("Ponytail", "Head", hpt(hsurf(0.85, PI)))
	cur = meshes[bone]
	cur.xf = Transform3D(Basis.from_scale(Vector3(side if mirror else 1.0, 1, 1)), Vector3.ZERO)
	return cur


func m(key: String) -> void:
	cur.mat = key


func sb(n: String) -> String:
	return n + ("L" if side > 0 else "R")


static func g(v: float, s: float) -> float:
	return exp(-(v / s) * (v / s))


func pts(arr: Array) -> PackedVector3Array:
	return PackedVector3Array(arr)


func rads(arr: Array) -> PackedFloat32Array:
	return PackedFloat32Array(arr)


# ---------------------------------------------------------------- торс

## Профиль торса на высоте y: [полуширина, глубина спереди, глубина сзади, квадратность, смещение z].
func torso_prof(y: float) -> Array:
	var hw: float = P["hip_w"]
	var hd: float = P["hip_d"]
	var ww: float = P["waist_w"]
	var wd: float = P["waist_d"]
	var cw: float = P["chest_w"]
	var cf: float = P["chest_df"]
	var cb: float = P["chest_db"]
	var nr: float = P["neck_r"]
	var keys := [
		[y_crotch - 0.01 * H, hw * 0.72, hd * 0.75, hd * 0.85, 2.4, 0.0],
		[y_crotch + 0.02 * H, hw * 0.92, hd * 0.9, hd * 1.1, 2.5, -0.005],
		[y_hip, hw, hd, hd * 1.12, 2.6, -0.005],
		[y_hip + 0.035 * H, lerpf(hw, ww, 0.5), lerpf(hd, wd, 0.5), hd * 1.0, 2.6, 0.0],
		[y_waist, ww, wd, wd * 0.95, 2.6, 0.0],
		[0.665 * H, lerpf(ww, cw, 0.6), lerpf(wd, cf, 0.6), lerpf(wd, cb, 0.6), 2.7, 0.0],
		[y_chest, cw, cf, cb, 2.8, 0.0],
		[0.765 * H, cw * 1.03, cf * 0.95, cb * 1.0, 2.9, -0.005],
		[0.795 * H, sh_x * 0.98, cf * 0.78, cb * 0.85, 3.0, -0.01],
		[y_sh + 0.006 * H, sh_x * 0.8, cf * 0.6, cb * 0.68, 2.6, -0.012],
		[y_neck, nr * 2.0, nr * 1.15, nr * 1.25, 2.2, -0.014],
		[y_neck + 0.012 * H, nr * 1.2, nr * 1.0, nr * 1.05, 2.0, -0.014],
	]
	if y <= keys[0][0]:
		return keys[0].slice(1)
	for i in keys.size() - 1:
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if y <= b[0]:
			var t := smoothstep(0.0, 1.0, (y - a[0]) / (b[0] - a[0]))
			var r := []
			for k in range(1, 6):
				r.append(lerpf(a[k], b[k], t))
			return r
	return keys[keys.size() - 1].slice(1)


## Точка поверхности торса (с объёмом груди/мышц), scale — раздувание для одежды/брони.
func torso_pt(y: float, th: float, grow: float = 0.0) -> Vector3:
	var pr := torso_prof(y)
	var s := sin(th)
	var c := cos(th)
	var x: float = (pr[0] + grow) * HMesh.se(s, pr[3])
	var z: float = (pr[1] + grow) * HMesh.se(c, pr[3]) if c >= 0.0 else (pr[2] + grow) * HMesh.se(c, pr[3])
	z += pr[4]
	# Грудные мышцы / грудь — мягкий объём спереди.
	if c > 0.0:
		var bump: float = P.get("chest_bump", 0.012)
		var bx: float = absf(x) - pr[0] * 0.45
		z += bump * g(bx, pr[0] * 0.33) * g(y - (y_chest + 0.015 * H), 0.045 * H) * c
		# Пресс / лопатки — лёгкий рельеф.
	else:
		z -= 0.006 * g(absf(x) - pr[0] * 0.5, pr[0] * 0.3) * g(y - 0.765 * H, 0.04 * H) * -c
	return Vector3(x, y, z)


## Лофт торса между y0 и y1 (n колец), grow — отступ от тела. arc — открытая часть.
func torso_shell(y0: float, y1: float, n: int, grow: float, sides: int = 28, arc: Array = [], flare: float = 0.0) -> void:
	var closed := arc.is_empty()
	var cnt := sides if closed else sides + 1
	var rows: Array = []
	for i in n + 1:
		var t := float(i) / n
		var y := lerpf(y0, y1, t)
		var row := PackedVector3Array()
		for j in cnt:
			var th: float = (TAU * j / sides) if closed else lerpf(arc[0], arc[1], float(j) / sides)
			row.append(torso_pt(y, th, grow + flare * (1.0 - t)))
		rows.append(row)
	cur.grid(rows, closed)


func build_torso() -> void:
	side = 1.0
	var mat: String = P["torso_mat"]
	on("Hips")
	m(mat)
	torso_shell(y_crotch - 0.012 * H, y_waist - 0.01 * H, 10, 0.0)
	# Промежность — закрываем низ.
	cur.ellipsoid(Vector3(0, y_crotch - 0.005 * H, -0.005), Vector3(P["hip_w"] * 0.6, 0.03 * H, P["hip_d"] * 0.8), 16, 8)
	on("Spine")
	m(mat)
	torso_shell(y_waist - 0.025 * H, 0.69 * H, 8, -0.002)
	on("Chest")
	m(mat)
	torso_shell(0.675 * H, y_neck + 0.012 * H, 14, 0.0)
	# Шея.
	on("Neck")
	m("skin")
	var nr: float = P["neck_r"]
	cur.loft([HMesh.ring(y_neck - 0.02 * H, nr * 1.05, nr * 1.0, 0, -0.012),
		HMesh.ring(y_neck + 0.02 * H, nr, nr * 0.95, 0, -0.01),
		HMesh.ring(y_chin + 0.18 * hh, nr * 0.95, nr * 0.95, 0, head_z - 0.02 * hh),
		HMesh.ring(y_chin + 0.42 * hh, nr * 0.85, nr * 0.85, 0, head_z - 0.08 * hh)], 18)
	# Кадык / мышцы шеи у мужчин — лёгкий объём.
	if not fem:
		cur.ellipsoid(Vector3(0, y_chin - 0.02 * H, nr * 0.75), Vector3(nr * 0.28, nr * 0.4, nr * 0.3), 10, 6)


# ---------------------------------------------------------------- руки

func build_arm(s: float) -> void:
	side = s
	var ar: float = P["arm_r"]
	var fr: float = P["fore_r"]
	var top := Vector3(sh_x, y_sh, -0.01)
	var elbow := top + Vector3(0, -l_upper, 0)
	var wrist := elbow + Vector3(0, -l_fore, 0)
	var amat: String = P["arm_mat"]
	on(sb("UpperArm"))
	m(amat)
	# Плечо (дельта) + бицепс/трицепс.
	cur.loft([HMesh.ring(elbow.y - 0.01 * H, ar * 0.78, ar * 0.8, top.x, top.z),
		HMesh.ring(elbow.y + 0.04 * H, ar * 0.85, ar * 0.95, top.x, top.z + 0.002),
		HMesh.ring(top.y - l_upper * 0.45, ar, ar * 1.05, top.x, top.z),
		HMesh.ring(top.y - l_upper * 0.15, ar * 1.05, ar * 1.05, top.x - ar * 0.05, top.z),
		HMesh.ring(top.y + ar * 0.3, ar * 0.9, ar * 0.95, top.x - ar * 0.15, top.z),
		HMesh.ring(top.y + ar * 0.85, ar * 0.45, ar * 0.5, top.x - ar * 0.3, top.z)], 16, {"cap_top": true})
	cur.ellipsoid(top + Vector3(ar * 0.2, -ar * 1.0, 0), Vector3(ar * 0.9, ar * 1.35, ar * 0.98), 14, 8)
	cur.ellipsoid(elbow + Vector3(0, 0.005 * H, -0.002), Vector3(ar * 0.8, ar * 0.8, ar * 0.82), 12, 8)
	on(sb("Forearm"))
	m(amat)
	cur.loft([HMesh.ring(wrist.y - 0.006 * H, fr * 0.62, fr * 0.5, wrist.x, wrist.z),
		HMesh.ring(wrist.y + 0.04 * H, fr * 0.72, fr * 0.6, wrist.x, wrist.z),
		HMesh.ring(elbow.y - l_fore * 0.3, fr, fr * 0.88, elbow.x, elbow.z + 0.003),
		HMesh.ring(elbow.y - 0.012 * H, fr * 0.95, fr * 0.9, elbow.x, elbow.z),
		HMesh.ring(elbow.y + 0.012 * H, fr * 0.7, fr * 0.7, elbow.x, elbow.z)], 16, {"cap_top": true})
	build_hand(s)


func build_hand(s: float) -> void:
	side = s
	var o := Vector3(sh_x, y_sh - l_upper - l_fore, -0.01)
	var k: float = H / 1.78 * (0.93 if fem else 1.0) * P.get("hand_k", 1.0)
	var pl: float = 0.1 * k
	var pw: float = 0.084 * k * P.get("hand_w", 1.0)
	var pt: float = 0.03 * k
	var fr: float = 0.0085 * k
	var curl: float = P.get("curl_l" if s > 0 else "curl_r", 0.45)
	var pmat: String = P.get("palm_mat", "skin")
	var fmat: String = P.get("finger_mat_" + ("l" if s > 0 else "r"), P.get("finger_mat", "skin"))
	on(sb("Hand"))
	m(pmat)
	# Ладонь: ось -Y, ширина по Z, толщина по X. Ладонь смотрит к телу (-X), большой палец — вперёд (+Z).
	cur.loft([HMesh.ring(o.y + 0.012, pt * 0.55, pw * 0.36, o.x, o.z, 2.4),
		HMesh.ring(o.y - pl * 0.25, pt * 0.55, pw * 0.46, o.x - pt * 0.05, o.z, 3.0),
		HMesh.ring(o.y - pl * 0.7, pt * 0.5, pw * 0.5, o.x - pt * 0.05, o.z, 3.2),
		HMesh.ring(o.y - pl * 0.92, pt * 0.42, pw * 0.48, o.x - pt * 0.08, o.z - pw * 0.02, 3.0)], 16,
		{"cap_bottom": true, "cap_top": true})
	m(fmat)
	var lens := [0.078, 0.086, 0.081, 0.064]
	var zs := [0.36, 0.12, -0.12, -0.35]
	for f in 4:
		var L: float = lens[f] * k
		var base := Vector3(o.x - pt * 0.07, o.y - pl * 0.9, o.z + zs[f] * pw)
		var dir := Vector3(0, -1, 0)
		var path := PackedVector3Array([base])
		var radii := PackedFloat32Array([fr * (1.05 if f < 3 else 0.9)])
		var segs := [0.45, 0.3, 0.25]
		var ang := [65.0, 80.0, 45.0]
		var p := base
		for j in 3:
			dir = dir.rotated(Vector3(0, 0, 1), -deg_to_rad(ang[j] * curl))
			p += dir * L * segs[j]
			path.append(p)
			radii.append(fr * (0.95 - 0.12 * j) * (1.0 if f < 3 else 0.88))
		cur.limb(path, radii, 8, {"end_depth": 0.9})
	# Большой палец.
	var tb := Vector3(o.x - pt * 0.2, o.y - pl * 0.32, o.z + pw * 0.42)
	var td := Vector3(-0.35, -0.55, 0.75).normalized()
	var tpath := PackedVector3Array([tb])
	var tp := tb
	for j in 2:
		td = td.rotated(Vector3(0, 1, 0), deg_to_rad(-30.0 * curl)).rotated(Vector3(0, 0, 1), deg_to_rad(-25.0 * curl))
		tp += td * 0.034 * k
		tpath.append(tp)
	cur.limb(tpath, rads([fr * 1.35, fr * 1.15, fr * 1.0]), 8, {"end_depth": 0.9})


# ---------------------------------------------------------------- ноги

func build_leg(s: float) -> void:
	side = s
	var tr: float = P["thigh_r"]
	var cr: float = P["calf_r"]
	var hip := Vector3(leg_x, y_hip, 0)
	var knee := Vector3(leg_x, y_knee, 0.005)
	var ank := Vector3(leg_x, y_ankle, -0.01)
	var lmat: String = P["leg_mat"]
	on(sb("Thigh"))
	m(lmat)
	cur.loft([HMesh.ring(knee.y - 0.01 * H, cr * 0.95, cr * 0.95, knee.x, knee.z),
		HMesh.ring(knee.y + 0.03 * H, tr * 0.7, tr * 0.72, knee.x, knee.z),
		HMesh.ring(knee.y + 0.12 * H, tr * 0.86, tr * 0.9, knee.x + 0.002, knee.z + 0.005),
		HMesh.ring(hip.y - 0.08 * H, tr * 0.98, tr * 0.98, hip.x + 0.004, hip.z + 0.004),
		HMesh.ring(hip.y - 0.02 * H, tr, tr * 1.0, hip.x + 0.002, hip.z),
		HMesh.ring(hip.y + 0.03 * H, tr * 0.85, tr * 0.9, hip.x - 0.01, hip.z)], 18, {"cap_top": true})
	cur.ellipsoid(knee + Vector3(0, 0.005 * H, 0.005), Vector3(cr * 1.0, cr * 1.15, cr * 1.05), 12, 8)
	on(sb("Shin"))
	m(lmat)
	cur.loft([HMesh.ring(ank.y - 0.005 * H, cr * 0.5, cr * 0.55, ank.x, ank.z),
		HMesh.ring(ank.y + 0.04 * H, cr * 0.58, cr * 0.62, ank.x, ank.z),
		HMesh.ring(knee.y - 0.1 * H, cr * 0.95, cr * 1.0, knee.x, knee.z - 0.012),
		HMesh.ring(knee.y - 0.05 * H, cr, cr * 1.05, knee.x, knee.z - 0.01),
		HMesh.ring(knee.y - 0.008 * H, cr * 0.9, cr * 0.9, knee.x, knee.z)], 18, {"cap_top": true})
	build_boot(s)


## Базовый сапог (крой зависит от P["boot"]).
func build_boot(s: float) -> void:
	side = s
	var cr: float = P["calf_r"]
	var ank := Vector3(leg_x, y_ankle, -0.01)
	var fl := 0.15 * H * (0.97 if fem else 1.0)
	var fw: float = 0.048 * H * (0.92 if fem else 1.0) * P.get("foot_w", 1.0)
	var bmat: String = P["boot_mat"]
	on(sb("Foot"))
	m(bmat)
	# Стопа: лофт вдоль Z от пятки к носку (y — вверх). Строим кольцами в плоскости XY.
	var heel_z := ank.z - fl * 0.22
	var rows: Array = []
	var prof := [
		[0.0, 0.42, 0.55], [0.08, 0.5, 0.95], [0.3, 0.55, 1.0], [0.55, 0.6, 0.8],
		[0.75, 0.62, 0.5], [0.9, 0.55, 0.33], [1.0, 0.35, 0.2]]
	for pr in prof:
		var z: float = heel_z + fl * pr[0]
		var w: float = fw * pr[1]
		var hgt: float = 0.085 * H * pr[2] * 0.62
		var row := PackedVector3Array()
		for j in 20:
			var th := TAU * j / 20.0
			var x: float = ank.x + w * HMesh.se(sin(th), 3.0) + (fw * 0.08 if pr[0] > 0.5 else 0.0)
			var y := hgt * 0.5 + hgt * 0.5 * HMesh.se(cos(th), 3.0)
			row.append(Vector3(x, maxf(y, 0.0) + 0.002, z))
		rows.append(row)
	cur.grid(rows, true)
	cur._flat_end(rows[0], Vector3(0, 0, -1))
	cur._flat_end(rows[rows.size() - 1], Vector3(0, 0, 1))
	# Подошва.
	m(P.get("sole_mat", "leather_b"))
	cur.box(Vector3(ank.x + fw * 0.05, 0.008, heel_z + fl * 0.5), Vector3(fw * 1.12, 0.016, fl * 1.02))
	# Голенище.
	m(bmat)
	var top: float = P.get("boot_top", 0.25) * H
	cur.loft([HMesh.ring(0.03 * H, fw * 0.55, fl * 0.24, ank.x, ank.z - 0.008),
		HMesh.ring(ank.y + 0.02 * H, cr * 0.72, cr * 0.78, ank.x, ank.z),
		HMesh.ring(top * 0.55, cr * 1.0, cr * 1.05, ank.x, ank.z - 0.008),
		HMesh.ring(top, cr * 1.12, cr * 1.14, ank.x, ank.z - 0.004)], 18)
	# Голенище выше щиколотки висит на кости голени — переносим верхнюю часть.
	on(sb("Shin"))
	m(bmat)
	cur.loft([HMesh.ring(ank.y + 0.01 * H, cr * 0.68, cr * 0.74, ank.x, ank.z),
		HMesh.ring(ank.y + 0.06 * H, cr * 0.75, cr * 0.82, ank.x, ank.z - 0.004),
		HMesh.ring(top * 0.75, cr * 1.04, cr * 1.1, ank.x, ank.z - 0.01),
		HMesh.ring(top, cr * 1.1, cr * 1.13, ank.x, ank.z - 0.006),
		HMesh.ring(top + 0.012 * H, cr * 1.13, cr * 1.16, ank.x, ank.z - 0.006)], 18)


# ---------------------------------------------------------------- голова и лицо

## Профиль головы (доли hh): [y, полуширина, глубина спереди, глубина сзади].
func head_prof(yf: float) -> Array:
	var jaw: float = P["face"].get("jaw", 1.0)
	var keys := [
		[0.00, 0.06, 0.28, 0.02], [0.03, 0.12, 0.34, 0.06], [0.08, 0.21, 0.36, 0.14],
		[0.15, 0.275, 0.37, 0.24], [0.23, 0.31, 0.38, 0.33], [0.32, 0.32, 0.39, 0.40],
		[0.42, 0.335, 0.395, 0.45], [0.52, 0.34, 0.385, 0.48], [0.62, 0.34, 0.38, 0.50],
		[0.72, 0.33, 0.365, 0.50], [0.82, 0.305, 0.325, 0.47], [0.90, 0.26, 0.255, 0.41],
		[0.96, 0.175, 0.16, 0.29], [1.00, 0.02, 0.02, 0.03]]
	var a: Array = keys[0]
	var b: Array = keys[keys.size() - 1]
	for i in keys.size() - 1:
		if yf <= keys[i + 1][0]:
			a = keys[i]
			b = keys[i + 1]
			break
	var t := clampf((yf - a[0]) / maxf(b[0] - a[0], 0.0001), 0.0, 1.0)
	t = smoothstep(0.0, 1.0, t) * 0.6 + t * 0.4
	var w := lerpf(a[1], b[1], t)
	# Ширина челюсти (мужская — шире, женская — V-линия).
	var jf := clampf(1.0 - (yf - 0.06) / 0.3, 0.0, 1.0)
	w *= lerpf(1.0, jaw, jf)
	return [w * P["face"].get("width", 1.0), lerpf(a[2], b[2], t), lerpf(a[3], b[3], t)]


## Точка поверхности головы в пространстве головы (единицы hh, начало — низ подбородка).
func hsurf(yf: float, th: float) -> Vector3:
	var pr := head_prof(yf)
	var s := sin(th)
	var c := cos(th)
	var x: float = pr[0] * HMesh.se(s, 2.25)
	var z: float
	if c >= 0.0:
		z = pr[1] * pow(c, 0.72)
	else:
		z = pr[2] * c
	var F: Dictionary = P["face"]
	var ax := absf(x)
	var d := 0.0
	if c > 0.0:
		var ex: float = F.get("eye_x", 0.148)
		d -= 0.03 * g(ax - ex, 0.085) * g(yf - 0.515, 0.05)
		d += 0.012 * g(ax - 0.12, 0.1) * g(yf - 0.615, 0.035)
		d += F.get("cheek", 1.0) * 0.02 * g(ax - 0.215, 0.075) * g(yf - 0.44, 0.06)
		d += 0.022 * g(x, 0.13) * g(yf - 0.2, 0.08)
		d += F.get("chin", 1.0) * 0.016 * g(x, F.get("chin_w", 0.07)) * g(yf - 0.055, 0.045)
		d -= 0.01 * g(ax - 0.3, 0.05) * g(yf - 0.62, 0.08)
		d *= pow(c, 0.5)
	z += d
	return Vector3(x, yf, z)


func head_origin() -> Vector3:
	return Vector3(0, y_chin, head_z)


func hpt(v: Vector3) -> Vector3:
	return head_origin() + v * hh


## Нормаль поверхности головы (численно).
func hnormal(yf: float, th: float) -> Vector3:
	var e := 0.01
	var a := hsurf(yf, th + e) - hsurf(yf, th - e)
	var b := hsurf(minf(yf + e, 1.0), th) - hsurf(maxf(yf - e, 0.0), th)
	var n := a.cross(b).normalized()
	var p := hsurf(yf, th)
	if n.dot(Vector3(p.x, 0, p.z - 0.05)) < 0.0:
		n = -n
	return n


## Найти угол th, при котором x поверхности = x (для передней половины).
func th_for_x(yf: float, x: float) -> float:
	var w: float = head_prof(yf)[0]
	var sx := clampf(x / w, -0.999, 0.999)
	# se(sin, 2.25) = x/w → sin = sign * |x/w|^(2.25/2)
	return asin(signf(sx) * pow(absf(sx), 2.25 / 2.0))


func face_pt(yf: float, x: float, out: float = 0.0) -> Vector3:
	var th := th_for_x(yf, x)
	var p := hsurf(yf, th) + hnormal(yf, th) * out
	return p


func build_head() -> void:
	side = 1.0
	on("Head", false)
	m("skin")
	var rows: Array = []
	var nr := 34
	var ns := 44
	for i in nr + 1:
		var yf := float(i) / nr
		var row := PackedVector3Array()
		for j in ns:
			row.append(hpt(hsurf(yf, TAU * j / ns)))
		rows.append(row)
	cur.grid(rows, true)
	cur._flat_end(rows[0], Vector3.DOWN)
	_build_nose()
	_build_lips()
	for s in [1.0, -1.0]:
		side = s
		on("Head")
		_build_eye()
		_build_brow()
		_build_ear()
	side = 1.0
	if P["face"].get("scar", false):
		on("Head")
		m("scar")
		var sp := PackedVector3Array()
		for k in 6:
			var t := k / 5.0
			sp.append(hpt(face_pt(lerpf(0.69, 0.4, t), lerpf(0.15, 0.22, t), 0.004)))
		cur.limb(sp, rads([0.002, 0.0035, 0.0035, 0.0035, 0.003, 0.0015]), 6)


func _build_nose() -> void:
	on("Head", false)
	m("skin")
	var F: Dictionary = P["face"]
	var nw: float = F.get("nose_w", 1.0)
	var proj: float = F.get("nose", 1.0)
	var bridge := PackedVector3Array()
	var rr := PackedFloat32Array()
	for k in 6:
		var t := k / 5.0
		var yf := lerpf(0.585, 0.385, t)
		var base := hsurf(yf, 0.0)
		bridge.append(hpt(base + Vector3(0, 0, lerpf(-0.012, 0.03 * proj, pow(t, 1.4)))))
		rr.append(lerpf(0.017, 0.03, t) * hh * nw)
	cur.limb(bridge, rr, 10, {"flat": 0.75, "up": Vector3(1, 0, 0)})
	var tip := hsurf(0.37, 0.0) + Vector3(0, 0, 0.034 * proj)
	cur.ellipsoid(hpt(tip), Vector3(0.038 * nw, 0.03, 0.028) * hh, 14, 10)
	for s in [1.0, -1.0]:
		var ala := hsurf(0.355, 0.0) + Vector3(0.042 * s * nw, 0.0, 0.016 * proj)
		cur.ellipsoid(hpt(ala), Vector3(0.026, 0.024, 0.026) * hh, 10, 8)
		m("mouth")
		cur.ellipsoid(hpt(ala + Vector3(-0.016 * s * nw, -0.016, 0.005)), Vector3(0.012, 0.005, 0.016) * hh, 8, 5)
		m("skin")


func _build_lips() -> void:
	on("Head", false)
	var F: Dictionary = P["face"]
	var mw: float = F.get("mouth_w", 0.1) * 1.12
	var lip: float = F.get("lip", 1.0) * 1.2
	var ym := 0.213
	m("lips")
	var up := PackedVector3Array()
	var ur := PackedFloat32Array()
	var lo := PackedVector3Array()
	var lr := PackedFloat32Array()
	for k in 11:
		var t := k / 10.0
		var x := lerpf(-mw, mw, t)
		var e := absf(t - 0.5) * 2.0
		# «Лук Купидона» верхней губы.
		var bow := 0.012 * (1.0 - e * e) - 0.006 * g(t - 0.5, 0.07)
		var py := ym + 0.004 + bow * lip
		up.append(hpt(face_pt(py, x, 0.0) + Vector3(0, 0, -0.002 + 0.012 * (1.0 - e * e))))
		ur.append(hh * (0.004 + 0.012 * (1.0 - pow(e, 2.2))) * lip)
		var ly := ym - 0.012 - 0.01 * (1.0 - e * e) * lip
		lo.append(hpt(face_pt(ly, x * 0.92, 0.0) + Vector3(0, 0, -0.002 + 0.012 * (1.0 - e * e))))
		lr.append(hh * (0.004 + 0.016 * (1.0 - pow(e, 2.0))) * lip)
	cur.limb(up, ur, 8, {"flat": 0.7})
	cur.limb(lo, lr, 8, {"flat": 0.75})
	m("mouth")
	var ml := PackedVector3Array()
	for k in 7:
		var t := k / 6.0
		var x := lerpf(-mw * 0.92, mw * 0.92, t)
		ml.append(hpt(face_pt(ym - 0.002, x, 0.0) + Vector3(0, 0, 0.004)))
	cur.limb(ml, rads([0.0015 * hh]), 6)


func _build_eye() -> void:
	m("eye_white")
	var F: Dictionary = P["face"]
	var ex: float = F.get("eye_x", 0.148)
	var ey := 0.515
	var e: float = F.get("eye_w", 0.125) * 1.22
	var op: float = F.get("eye_open", 1.0) * 1.12
	var tilt: float = F.get("eye_tilt", 0.08)
	var c := face_pt(ey, ex, -0.012)
	var th := th_for_x(ey, ex)
	var b := Basis(Vector3.UP, th * 0.55)
	var up_h := 0.19 * e * op
	var lo_h := 0.12 * e * op
	# Контур миндалевидного глаза (x — к виску, y — вверх).
	var N := 18
	var outline: Array[Vector2] = []
	for k in N:
		var a := TAU * k / N
		var x := cos(a) * 0.5 * e
		var t := (x / (0.5 * e) + 1.0) * 0.5
		var yo := tilt * e * (t - 0.4)
		var hgt := up_h if sin(a) > 0.0 else lo_h
		# Верхняя дуга смещена к внутреннему углу, нижняя — к внешнему.
		var shape := sin(a) * hgt * (1.0 + 0.25 * (0.5 - t) * signf(sin(a)))
		outline.append(Vector2(x, shape + yo))
	var to3 := func(v: Vector2, z: float) -> Vector3:
		return hpt(c + b * Vector3(v.x, v.y, z))
	# Глазное яблоко — выпуклая линза.
	var rows: Array = []
	for r in 4:
		var f := 1.0 - r / 3.0
		var row := PackedVector3Array()
		for k in N:
			var v: Vector2 = outline[k] * maxf(f, 0.02)
			row.append(to3.call(v, 0.014 * (1.0 - f * f)))
		rows.append(row)
	rows.reverse()
	cur.grid(rows, true)
	# Радужка, обрезанная по контуру век.
	var ic := Vector2(0.03 * e, 0.0)
	var ir := 0.25 * e
	for layer in [["iris", ir, 0.0155], ["pupil", ir * 0.45, 0.0162]]:
		m(layer[0])
		var poly := PackedVector2Array()
		for k in 20:
			var a := TAU * k / 20.0
			var v := ic + Vector2(cos(a), sin(a)) * float(layer[1])
			var t := (v.x / (0.5 * e) + 1.0) * 0.5
			var yo := tilt * e * (t - 0.4)
			var lim_u := yo + up_h * sqrt(maxf(0.0, 1.0 - pow(v.x / (0.5 * e), 2))) * 0.92
			var lim_d := yo - lo_h * sqrt(maxf(0.0, 1.0 - pow(v.x / (0.5 * e), 2))) * 0.92
			v.y = clampf(v.y, lim_d, lim_u)
			poly.append(v)
		var cen := hpt(c + b * Vector3(ic.x, ic.y, float(layer[2])))
		var ci := cur.vtx(cen)
		var ids: Array[int] = []
		for v in poly:
			ids.append(cur.vtx(to3.call(v, float(layer[2]) - 0.001)))
		for k in ids.size():
			cur.tri_i(ci, ids[k], ids[(k + 1) % ids.size()])
	# Блик.
	m("eye_hi")
	cur.ellipsoid(to3.call(ic + Vector2(0.06 * e, 0.07 * e), 0.0175), Vector3(0.035, 0.035, 0.01) * e * hh, 6, 4, b)
	# Верхнее веко с ресницами и «стрелкой» к виску, нижняя линия ресниц.
	m("lash")
	var lash := PackedVector3Array([to3.call(outline[0] + Vector2(0.1 * e, 0.07 * e), 0.01)])
	var lr := PackedFloat32Array([e * hh * 0.01])
	for k in range(N / 2 + 1):
		var v: Vector2 = outline[k]
		lash.append(to3.call(v * 1.04 + Vector2(0, 0.012 * e), 0.016))
		var t := float(k) / (N / 2)
		lr.append(e * hh * (0.022 + 0.03 * (1.0 - t)) * F.get("lash", 1.0))
	cur.limb(lash, lr, 6, {"flat": 0.55})
	var lo_l := PackedVector3Array()
	for k in range(N / 2 + 2, N):
		lo_l.append(to3.call(outline[k] * 1.02, 0.014))
	cur.limb(lo_l, rads([e * hh * 0.008, e * hh * 0.014, e * hh * 0.008]), 5)
	# Кожа века над глазом (объём, тень).
	m("skin")
	var lid := PackedVector3Array()
	for k in range(1, N / 2):
		var v: Vector2 = outline[k]
		lid.append(to3.call(v * 1.02 + Vector2(0, 0.05 * e), 0.006))
	lid.reverse()
	cur.limb(lid, rads([e * hh * 0.04, e * hh * 0.07, e * hh * 0.07, e * hh * 0.05]), 8, {"flat": 0.5})
	if F.get("crease", false):
		m("scar")
		var cr := PackedVector3Array()
		for k in range(2, N / 2 - 1):
			var v: Vector2 = outline[k]
			cr.append(to3.call(v * 0.95 + Vector2(0.03 * e, 0.17 * e), 0.0))
		cur.limb(cr, rads([e * hh * 0.006]), 5)


func _build_brow() -> void:
	m("brow")
	var F: Dictionary = P["face"]
	var bt: float = F.get("brow", 1.0)
	var arch: float = F.get("brow_arch", 0.5)
	var p := PackedVector3Array()
	var r := PackedFloat32Array()
	for k in 7:
		var t := k / 6.0
		var x := lerpf(0.055, 0.225, t)
		var y := 0.618 + 0.022 * arch * sin(t * PI * 0.85) + 0.012 * t - (0.012 * t * t)
		p.append(hpt(face_pt(y, x, 0.006)))
		r.append(hh * (0.0145 - 0.009 * t) * bt)
	cur.limb(p, r, 6, {"flat": 0.4})


func _build_ear() -> void:
	m("skin")
	var p := hsurf(0.47, PI * 0.5)
	var c := hpt(p + Vector3(0.005, 0, -0.07))
	var b := Basis(Vector3.UP, -0.25) * Basis(Vector3.FORWARD, 0.06)
	cur.ellipsoid(c, Vector3(0.028, 0.125, 0.07) * hh, 12, 8, b)
	cur.ellipsoid(c + b * Vector3(0.018, 0.01, 0.005) * hh, Vector3(0.012, 0.085, 0.045) * hh, 10, 6, b)


# ---------------------------------------------------------------- волосы

func hairline(th: float) -> float:
	var a := absf(wrapf(th, -PI, PI))
	var front: float = P["hair"].get("line", 0.8)
	var keys := [[0.0, front], [0.6, front - 0.03], [1.0, front - 0.08], [1.5, 0.52], [2.2, 0.42], [PI, 0.3]]
	for i in keys.size() - 1:
		if a <= keys[i + 1][0]:
			var t: float = (a - keys[i][0]) / (keys[i + 1][0] - keys[i][0])
			return lerpf(keys[i][1], keys[i + 1][1], smoothstep(0.0, 1.0, t))
	return 0.3


## Шапка волос по форме черепа.
func hair_cap(vol: float) -> void:
	m("hair")
	var rows: Array = []
	var ns := 40
	var nr := 12
	for i in nr + 1:
		var t := float(i) / nr
		var row := PackedVector3Array()
		for j in ns:
			var th := TAU * j / ns
			var y0 := hairline(th)
			var yf := lerpf(y0, 0.999, pow(t, 0.85))
			var thick := lerpf(0.012, vol, smoothstep(0.0, 0.5, t))
			row.append(hpt(hsurf(yf, th) + hnormal(yf, th) * thick))
		rows.append(row)
	cur.grid(rows, true)
	# Подложка у края — закрывает щель.
	var edge := PackedVector3Array()
	var inner := PackedVector3Array()
	for j in ns:
		var th := TAU * j / ns
		var y0 := hairline(th)
		edge.append(hpt(hsurf(y0, th) + hnormal(y0, th) * 0.012))
		inner.append(hpt(hsurf(y0 + 0.01, th) - hnormal(y0, th) * 0.01))
	cur.grid([inner, edge], true)


## Точка на шапке волос (в координатах модели) и нормаль.
func cap_pt(yf: float, th: float, vol: float) -> Array:
	var n := hnormal(yf, th)
	return [hpt(hsurf(yf, th) + n * vol), n]


## Огибающая черепа для прядей (в координатах головы, единицы hh).
func _skull_push(p: Vector3, off: float) -> Vector3:
	var c := Vector3(0, 0.56, 0.0)
	var r := Vector3(0.355, 0.46, 0.47) + Vector3.ONE * off
	var d := p - c
	var q := Vector3(d.x / r.x, d.y / r.y, d.z / r.z)
	var l := q.length()
	if l < 1.0 and p.y > 0.25:
		return c + Vector3(q.x * r.x, q.y * r.y, q.z * r.z) / maxf(l, 0.001)
	return p


## Прядь: старт (yf, th) на шапке, длина (м), направление, ширина/толщина у корня, «гравитация».
func lock(yf: float, th: float, length: float, o: Dictionary = {}) -> void:
	var vol: float = o.get("vol", 0.04)
	var start: Array = cap_pt(yf, th, vol * 0.6)
	var n: Vector3 = start[1]
	var p: Vector3 = start[0]
	var dirh: Vector3 = o.get("dir", Vector3.ZERO)
	var down := Vector3(0, -1, 0)
	var tangent := (down - n * down.dot(n)).normalized()
	if tangent.length_squared() < 0.01:
		tangent = Vector3(0, 0, -1)
	var dir := (tangent + dirh).normalized() if dirh != Vector3.ZERO else tangent
	var grav: float = o.get("grav", 0.25)
	var out: float = o.get("out", 0.0)
	var w: float = o.get("w", 0.035) * hh
	var flat: float = o.get("flat", 0.35)
	var segs: int = o.get("segs", 8)
	var curl: float = o.get("curl", 0.0)
	var free_y: float = o.get("free_y", -1.0)
	var path := PackedVector3Array([p - n * 0.01])
	var radii := PackedFloat32Array([w * 0.7])
	var step := length / segs
	var hoff: float = o.get("hoff", vol * 0.8)
	var side_v := n.cross(dir).normalized()
	for k in segs:
		var t := float(k + 1) / segs
		dir = (dir + Vector3(0, -grav * 0.7, 0) + n * out * 0.3).normalized()
		if curl != 0.0:
			dir = dir.rotated(side_v, curl * 0.3)
		var prev := p
		p += dir * step
		# Не даём пряди уйти внутрь головы — она скользит по черепу.
		var hp := (p - head_origin()) / hh
		if hp.y > free_y:
			var pushed := _skull_push(hp, hoff)
			p = head_origin() + pushed * hh
			dir = (p - prev).normalized()
		path.append(p)
		radii.append(w * (1.0 - pow(t, 1.6) * 0.92))
	cur.tube(path, radii, 7, {"flat": flat, "up": side_v, "caps": false})


## Хвост/коса: свободная прядь по заданной траектории (координаты модели).
func strand(path: PackedVector3Array, w0: float, flat: float = 0.5, up: Vector3 = Vector3(1, 0, 0), taper: float = 0.9) -> void:
	var r := PackedFloat32Array()
	for k in path.size():
		var t := float(k) / (path.size() - 1)
		r.append(w0 * (1.0 - pow(t, 1.8) * taper))
	cur.tube(path, r, 7, {"flat": flat, "up": up, "caps": false})


func curve(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in n + 1:
		var t := float(k) / n
		var u := 1.0 - t
		out.append(a * u * u * u + b * 3.0 * u * u * t + c * 3.0 * u * t * t + d * t * t * t)
	return out


## Пряди, стянутые от линии роста волос к точке (хвост, пучок).
func pulled_locks(target_yf: float, target_th: float, count: int, vol: float, skip_front: bool = false) -> void:
	var tgt: Array = cap_pt(target_yf, target_th, vol)
	for k in count:
		var th := TAU * k / count + rng.randf_range(-0.05, 0.05)
		if skip_front and absf(wrapf(th, -PI, PI)) < 0.5:
			continue
		var y0 := hairline(th) + 0.01
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		var steps := 9
		var thg := target_th
		for s in steps + 1:
			var t := float(s) / steps
			var yf := lerpf(y0, target_yf, t)
			var tth := lerp_angle(th, thg, t * t)
			var bulge := sin(t * PI) * 0.018
			var pt: Array = cap_pt(minf(yf, 0.995), tth, vol * (0.5 + 0.5 * t) + bulge)
			path.append(pt[0])
			radii.append(hh * 0.06 * (1.0 - t * 0.6))
		var nn := hnormal(y0, th)
		cur.tube(path, radii, 6, {"flat": 0.28, "up": nn.cross(Vector3.UP).normalized() if absf(nn.y) < 0.9 else Vector3.RIGHT, "caps": false})


func band(center: Vector3, axis: Vector3, r: float, w: float, mat: String) -> void:
	m(mat)
	var b := Basis.looking_at(axis, Vector3.UP if absf(axis.y) < 0.9 else Vector3.FORWARD)
	var rows: Array = []
	for k in 2:
		var row := PackedVector3Array()
		for j in 14:
			var a := TAU * j / 14.0
			row.append(center + b * Vector3(cos(a) * r, sin(a) * r, -w * 0.5 + w * k))
		rows.append(row)
	cur._grid_outward(rows, center)
	m("hair")


func build_hair() -> void:
	side = 1.0
	on("Head", false)
	var style: String = P["hair"]["style"]
	m("hair")
	match style:
		"kai":
			_hair_kai()
		"mei":
			_hair_mei()
		"ryujin":
			_hair_ryujin()
		"hana":
			_hair_hana()
		"ren":
			_hair_ren()
		"yuna":
			_hair_yuna()


func _bangs(count: int, from_th: float, to_th: float, length: float, sweep: float, o: Dictionary = {}) -> void:
	for k in count:
		var t := (float(k) + 0.5) / count
		var th := lerpf(from_th, to_th, t) + rng.randf_range(-0.04, 0.04)
		var oo := o.duplicate()
		oo["dir"] = Vector3(sweep + rng.randf_range(-0.15, 0.15), 0, 0.35)
		oo["w"] = o.get("w", 0.05) * rng.randf_range(0.85, 1.15)
		oo["grav"] = o.get("grav", 0.15)
		lock(o.get("yf", 0.93) + rng.randf_range(-0.02, 0.02), th, length * rng.randf_range(0.85, 1.1), oo)


func _layers(count: int, th0: float, th1: float, yf: float, length: float, o: Dictionary = {}) -> void:
	for k in count:
		var t := (float(k) + 0.5) / count
		var th := lerpf(th0, th1, t) + rng.randf_range(-0.08, 0.08)
		var oo := o.duplicate()
		oo["w"] = o.get("w", 0.07) * rng.randf_range(0.8, 1.2)
		oo["curl"] = o.get("curl", 0.0) + rng.randf_range(-0.1, 0.1)
		lock(yf + rng.randf_range(-0.04, 0.04), th, length * rng.randf_range(0.85, 1.15), oo)


func _hair_kai() -> void:
	hair_cap(0.05)
	# Многослойная средняя длина, слегка растрёпанная, плюс маленький хвостик сзади.
	_layers(22, PI * 0.42, PI * 1.58, 0.97, 0.19, {"w": 0.15, "out": 0.05, "grav": 0.45, "vol": 0.05})
	_layers(12, PI * 0.55, PI * 1.45, 0.8, 0.14, {"w": 0.14, "out": 0.05, "grav": 0.5, "vol": 0.04})
	_bangs(9, -0.8, 0.8, 0.13, 0.25, {"w": 0.11, "vol": 0.05, "grav": 0.35})
	for s in [1.0, -1.0]:
		lock(0.82, 1.05 * s, 0.14, {"w": 0.1, "grav": 0.5, "dir": Vector3(0, 0, 0.3), "vol": 0.04})
		lock(0.86, 1.3 * s, 0.12, {"w": 0.12, "grav": 0.5, "vol": 0.04})
	var tie: Array = cap_pt(0.6, PI, 0.045)
	band(tie[0], Vector3(0, -0.4, -1).normalized(), 0.012, 0.012, "wrap")
	for k in 3:
		var o := Vector3(0.008 * (k - 1), 0, 0)
		strand(curve(tie[0] + o, tie[0] + o + Vector3(0, -0.02, -0.03), tie[0] + o + Vector3(0, -0.06, -0.03),
			tie[0] + o + Vector3(0.01 * (k - 1), -0.11, -0.02), 6), 0.011, 0.6)


func _hair_mei() -> void:
	hair_cap(0.035)
	var tie: Array = cap_pt(0.9, PI, 0.04)
	pulled_locks(0.9, PI, 26, 0.035, true)
	# Чёлка набок и пряди, обрамляющие лицо.
	_bangs(8, -0.75, 0.6, 0.12, 0.5, {"w": 0.09, "vol": 0.04, "grav": 0.35})
	for s in [1.0, -1.0]:
		lock(0.84, 1.0 * s, 0.18, {"w": 0.075, "grav": 0.6, "dir": Vector3(0, 0, 0.35), "vol": 0.035, "flat": 0.3})
	band(tie[0], Vector3(0, 0.3, -1).normalized(), 0.022, 0.02, "cloth_c")
	_ponytail(tie[0], 0.5, 9, 0.022)


func _ponytail(root: Vector3, length: float, count: int, w: float) -> void:
	var save := cur
	on("Ponytail", false)
	m("hair")
	for k in count:
		var a := TAU * k / count
		var o := Vector3(cos(a) * 0.012, sin(a) * 0.01, 0)
		var sway := rng.randf_range(-0.03, 0.03)
		var L := length * rng.randf_range(0.82, 1.05)
		var p := curve(root + o, root + o + Vector3(sway, 0.05, -0.09), root + o * 2.0 + Vector3(sway * 2.0, -L * 0.35, -0.16),
			root + o * 1.5 + Vector3(sway * 3.0, -L, -0.1 + rng.randf_range(-0.02, 0.03)), 10)
		strand(p, w * rng.randf_range(0.85, 1.15), 0.45, Vector3(cos(a + PI * 0.5), 0, 0).normalized() if absf(cos(a)) > 0.1 else Vector3.RIGHT)
	cur = save
	on("Head", false)


func _hair_ryujin() -> void:
	hair_cap(0.03)
	pulled_locks(0.97, PI * 0.88, 28, 0.03)
	var knot: Array = cap_pt(0.97, PI * 0.85, 0.05)
	var kc: Vector3 = knot[0] + Vector3(0, 0.025, -0.012)
	cur.ellipsoid(kc, Vector3(0.032, 0.03, 0.036), 14, 10)
	band(kc + Vector3(0, -0.018, 0.008), Vector3(0, 1, 0.3).normalized(), 0.022, 0.012, "gold")
	for k in 4:
		var o := Vector3(0.008 * (k - 1.5), 0, 0)
		strand(curve(kc + o, kc + o + Vector3(0, 0.03, -0.04), kc + o + Vector3(0, 0.0, -0.09),
			kc + o + Vector3(0.012 * (k - 1.5), -0.05, -0.1), 6), 0.01, 0.6)
	for s in [1.0, -1.0]:
		lock(0.78, 1.15 * s, 0.07, {"w": 0.09, "grav": 0.4, "vol": 0.03, "flat": 0.3})


func _hair_hana() -> void:
	hair_cap(0.035)
	var tie: Array = cap_pt(0.88, PI, 0.04)
	pulled_locks(0.88, PI, 26, 0.035)
	for s in [1.0, -1.0]:
		lock(0.83, 0.9 * s, 0.13, {"w": 0.07, "grav": 0.6, "dir": Vector3(0, 0, 0.35), "vol": 0.035, "flat": 0.3})
	band(tie[0], Vector3(0, 0.3, -1).normalized(), 0.024, 0.024, "gold")
	var save := cur
	on("Ponytail", false)
	m("hair")
	# Коса: цепочка чередующихся звеньев вдоль кривой.
	var path := curve(tie[0], tie[0] + Vector3(0, 0.04, -0.08), tie[0] + Vector3(0.0, -0.18, -0.15), tie[0] + Vector3(0.0, -0.5, -0.1), 30)
	for k in range(1, path.size()):
		var t := float(k) / (path.size() - 1)
		var d := (path[k] - path[k - 1]).normalized()
		var sgn := 1.0 if k % 2 == 0 else -1.0
		var b := Basis.looking_at(d, Vector3.RIGHT if absf(d.x) < 0.9 else Vector3.UP) * Basis(Vector3.FORWARD, 0.55 * sgn)
		var r := 0.024 * (1.0 - t * 0.55)
		cur.ellipsoid(path[k] + b.x * r * 0.35 * sgn, Vector3(r * 0.85, r * 0.55, r * 1.5), 10, 6, b)
	var end := path[path.size() - 1]
	band(end, (end - path[path.size() - 3]).normalized(), 0.011, 0.012, "gold")
	for k in 4:
		var o := Vector3(0.006 * (k - 1.5), 0, 0)
		strand(curve(end + o, end + o + Vector3(0, -0.02, 0), end + o * 2.0 + Vector3(0, -0.05, 0.005), end + o * 3.0 + Vector3(0, -0.08, 0.01), 5), 0.008, 0.6)
	cur = save
	on("Head", false)


func _hair_ren() -> void:
	hair_cap(0.045)
	_layers(22, PI * 0.45, PI * 1.55, 0.96, 0.17, {"w": 0.15, "out": 0.04, "grav": 0.5, "vol": 0.045})
	_layers(10, PI * 0.6, PI * 1.4, 0.78, 0.12, {"w": 0.14, "out": 0.04, "grav": 0.55, "vol": 0.035})
	_bangs(8, -0.8, 0.65, 0.13, -0.55, {"w": 0.11, "vol": 0.05, "grav": 0.35})
	for s in [1.0, -1.0]:
		lock(0.85, 1.2 * s, 0.11, {"w": 0.12, "grav": 0.5, "vol": 0.04})
		lock(0.8, 1.45 * s, 0.1, {"w": 0.12, "grav": 0.5, "vol": 0.04})


func _hair_yuna() -> void:
	hair_cap(0.04)
	# Длинные распущенные слоистые волосы + тонкая коса от виска.
	_bangs(4, -0.65, -0.05, 0.16, -0.45, {"w": 0.1, "vol": 0.045, "grav": 0.4})
	_bangs(4, 0.05, 0.65, 0.16, 0.45, {"w": 0.1, "vol": 0.045, "grav": 0.4})
	for s in [1.0, -1.0]:
		lock(0.86, 0.95 * s, 0.21, {"w": 0.085, "grav": 0.7, "dir": Vector3(0, 0, 0.4), "vol": 0.04, "flat": 0.3})
	_layers(18, PI * 0.5, PI * 1.5, 0.95, 0.17, {"w": 0.15, "grav": 0.5, "vol": 0.045, "out": 0.03})
	var save := cur
	on("Ponytail", false)
	m("hair")
	for k in 15:
		var t := (k + 0.5) / 15.0
		var th := lerpf(PI * 0.62, PI * 1.38, t)
		var st: Array = cap_pt(0.72 + rng.randf_range(-0.05, 0.05), th, 0.045)
		var p0: Vector3 = st[0]
		var outv := Vector3(p0.x - 0.0, 0, p0.z - head_z).normalized()
		var L := rng.randf_range(0.38, 0.46)
		var p := curve(p0, p0 + outv * 0.04 + Vector3(0, -0.06, 0), p0 + outv * 0.07 + Vector3(0, -L * 0.5, -0.04),
			p0 + outv * 0.06 + Vector3(rng.randf_range(-0.02, 0.02), -L, -0.05), 10)
		strand(p, hh * 0.15 * rng.randf_range(0.85, 1.15), 0.28, outv.cross(Vector3.UP).normalized())
	cur = save
	on("Head", false)
	# Тонкая декоративная коса от левого виска к затылку.
	var a: Array = cap_pt(0.78, 1.25, 0.045)
	var b: Array = cap_pt(0.7, PI * 0.95, 0.05)
	var path := PackedVector3Array()
	for k in 16:
		var t := k / 15.0
		var th := lerpf(1.25, PI * 0.95, t)
		var yf := lerpf(0.78, 0.7, t)
		var cp: Array = cap_pt(yf, th, 0.05 + 0.012 * sin(t * PI))
		path.append(cp[0])
	for k in range(1, path.size()):
		var d := (path[k] - path[k - 1]).normalized()
		var sgn := 1.0 if k % 2 == 0 else -1.0
		var bb := Basis.looking_at(d, Vector3.UP) * Basis(Vector3.FORWARD, 0.6 * sgn)
		cur.ellipsoid(path[k], Vector3(0.008, 0.006, 0.014), 8, 5, bb)
	band(b[0], Vector3(0, 0, -1), 0.008, 0.008, "gold")


# ---------------------------------------------------------------- сборка тела

func build_body() -> void:
	build_torso()
	for s in [1.0, -1.0]:
		build_arm(s)
		build_leg(s)
	build_head()
	build_hair()
	side = 1.0

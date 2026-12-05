extends "res://Buildings/VillageHouses/tools/village_builder.gd"
## Огненный остров — основа: материалы, рельеф (карта высот), лавовые реки, дороги, днище острова.
## Оси: +Z — юг, -Z — север (там вулкан). Центр деревни и портал — в начале координат.

const FDIR := "res://Worlds/FireIsland/"
const CELL := 2.0
const HALF := 500.0
const NV := 501
const CHUNK := 50

const VILLAGE_H := 24.0
const VOLCANO := Vector2(0, -345)
const VOLCANO_R := 185.0
const CRATER_FLOOR := 178.0
const GATE_Z := -226.0
const COURT := Vector2(0, -203)
const COURT_H := 36.0
const WALL_R := 66.0
const MOAT_R := 30.0

## Зоны: центр и радиус.
const ZONES := {
	"burning_forest": [Vector2(-235, -15), 120.0],
	"griffin_highlands": [Vector2(250, -55), 95.0],
	"lizard_territory": [Vector2(175, 215), 78.0],
	"magma_fields": [Vector2(-170, 225), 88.0],
	"ashen_wasteland": [Vector2(5, 300), 85.0],
	"flame_caves": [Vector2(205, -245), 62.0],
	"ancient_ruins": [Vector2(-205, -255), 55.0],
}
## Столовые горы нагорья грифонов: центр, радиус, высота над равниной.
const MESAS := [[Vector2(225, -95), 32.0, 38.0], [Vector2(295, -30), 30.0, 50.0], [Vector2(215, -10), 24.0, 28.0],
	[Vector2(300, -120), 20.0, 64.0], [Vector2(262, 32), 22.0, 26.0], [Vector2(330, -75), 16.0, 44.0]]

## Лавовые реки: ломаные от кратера к краю острова (там — лавопады).
const RIVERS := [
	[Vector2(-34, -318), Vector2(-62, -268), Vector2(-96, -215), Vector2(-124, -160), Vector2(-138, -100), Vector2(-146, -42),
		Vector2(-136, 28), Vector2(-146, 95), Vector2(-170, 150), Vector2(-196, 205), Vector2(-222, 262), Vector2(-258, 322), Vector2(-300, 372), Vector2(-350, 420)],
	[Vector2(34, -318), Vector2(62, -268), Vector2(96, -222), Vector2(124, -168), Vector2(142, -105), Vector2(155, -35),
		Vector2(148, 38), Vector2(152, 110), Vector2(168, 165), Vector2(198, 228), Vector2(228, 292), Vector2(262, 352), Vector2(305, 412)],
	[Vector2(-40, -350), Vector2(-90, -372), Vector2(-150, -390), Vector2(-205, -412), Vector2(-255, -440), Vector2(-300, -475)],
	[Vector2(124, -168), Vector2(165, -200), Vector2(198, -232), Vector2(240, -258), Vector2(300, -292), Vector2(370, -330), Vector2(420, -360)],
	[Vector2(-196, 205), Vector2(-150, 236), Vector2(-118, 278), Vector2(-98, 335), Vector2(-96, 400), Vector2(-100, 460)],
]
const RIVER_W := [12.0, 12.0, 8.0, 7.0, 7.0]

## Лавовые озёра: центр, радиус.
const POOLS := [[Vector2(-180, 248), 14.0], [Vector2(-140, 200), 9.0], [Vector2(-210, 205), 8.0], [Vector2(-200, 285), 10.0],
	[Vector2(-130, 258), 7.0], [Vector2(150, 230), 11.0], [Vector2(200, 195), 8.0], [Vector2(175, 260), 7.0],
	[Vector2(215, 240), 6.0], [Vector2(-20, 330), 7.0], [Vector2(40, 290), 6.0], [Vector2(235, -225), 6.0],
	[Vector2(-250, 40), 6.0]]

var hgt := PackedFloat32Array()
var inside := PackedByteArray()
var vcol := PackedColorArray()
var lava_dist := PackedFloat32Array()
var path_f := PackedFloat32Array()
var river_pts: Array = []
var path_pts: Array = []
var pool_lvls: Array[float] = []
var bridges: Array = []
var n_base := FastNoiseLite.new()
var n_det := FastNoiseLite.new()
var n_edge := FastNoiseLite.new()
var n_ridge := FastNoiseLite.new()


func setup_fire() -> void:
	setup()
	var t := textures
	var rock := _volcanic_texture(256, 91)
	textures["volcanic"] = rock[0]
	textures["volcanic_n"] = rock[1]
	var terrain := Materials._m(Color(1, 1, 1), rock[0], rock[1], 0.95)
	terrain.uv1_triplanar = true
	terrain.uv1_world_triplanar = true
	terrain.uv1_scale = Vector3(0.11, 0.11, 0.11)
	terrain.uv1_triplanar_sharpness = 4.0
	mats["terrain"] = terrain
	var rk := Materials._m(Color(0.62, 0.58, 0.56), rock[0], rock[1], 0.92)
	rk.uv1_triplanar = true
	rk.uv1_scale = Vector3(0.25, 0.25, 0.25)
	mats["rock"] = rk
	var rk_big := rk.duplicate() as StandardMaterial3D
	rk_big.uv1_world_triplanar = true
	rk_big.uv1_scale = Vector3(0.06, 0.06, 0.06)
	mats["rock_world"] = rk_big
	mats["obsidian"] = Materials._m(Color(0.05, 0.04, 0.06), null, null, 0.08, 0.35)
	mats["crystal_glow"] = Materials._m(Color(1.0, 0.5, 0.15), null, null, 0.15, 0.0, Color(1.0, 0.42, 0.08), 3.0)
	mats["charcoal"] = Materials._m(Color(0.16, 0.12, 0.1), t["grain"], t["grain_n"], 1.0)
	mats["ember"] = Materials._m(Color(1.0, 0.4, 0.1), null, null, 0.6, 0.0, Color(1.0, 0.32, 0.05), 2.6)
	var grass := Materials._m(Color(0.32, 0.28, 0.25), null, null, 1.0)
	grass.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats["ash_grass"] = grass
	mats["stone_dark"] = Materials._m(Color(0.5, 0.47, 0.47), t["stone"], t["stone_n"], 0.95)
	mats["slate"] = Materials._m(Color(0.4, 0.4, 0.45), t["grain"], t["grain_n"], 0.8)
	mats["rune_glow"] = Materials._m(Color(1.0, 0.72, 0.3), null, null, 0.4, 0.0, Color(1.0, 0.62, 0.18), 4.5)
	# окна домов светятся тёплым светом изнутри
	mats["glass_dark"] = Materials._m(Color(1.0, 0.6, 0.25), null, null, 0.3, 0.0, Color(1.0, 0.5, 0.15), 1.6)
	var noise_tex := NoiseTexture2D.new()
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.012
	nz.fractal_octaves = 4
	noise_tex.noise = nz
	noise_tex.seamless = true
	noise_tex.width = 256
	noise_tex.height = 256
	mats["lava"] = _shader_mat("lava.gdshader", {"noise_tex": noise_tex})
	mats["lava_fall"] = _shader_mat("lava.gdshader", {"noise_tex": noise_tex, "flow_speed": 0.35, "crust_amount": 0.7, "uv_scale": Vector2(0.1, 0.05)})
	mats["portal"] = _shader_mat("portal.gdshader", {"noise_tex": noise_tex})
	mats["beam"] = _shader_mat("beam.gdshader", {"noise_tex": noise_tex})
	for k in mats:
		(mats[k] as Material).resource_name = k

	n_base.seed = 11
	n_base.frequency = 0.004
	n_base.fractal_octaves = 4
	n_det.seed = 12
	n_det.frequency = 0.05
	n_edge.seed = 13
	n_edge.frequency = 0.01
	n_ridge.seed = 14
	n_ridge.frequency = 0.012
	n_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n_ridge.fractal_octaves = 3


func _shader_mat(file: String, params: Dictionary) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load(FDIR + "shaders/" + file)
	for k in params:
		sm.set_shader_parameter(k, params[k])
	return sm


## Вулканическая порода: ячейки с трещинами (бесшовная диаграмма Вороного) + шум.
func _volcanic_texture(size: int, seed_value: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	var pts: Array[Vector2] = []
	var tints: Array[float] = []
	for i in 46:
		pts.append(Vector2(r.randf() * size, r.randf() * size))
		tints.append(r.randf_range(0.78, 1.08))
	var nz := FastNoiseLite.new()
	nz.seed = seed_value
	nz.frequency = 1.0
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var hm := Image.create(size, size, false, Image.FORMAT_RGB8)
	var s := float(size)
	for y in size:
		for x in size:
			var d1 := 1e9
			var d2 := 1e9
			var best := 0
			for i in pts.size():
				var dx := absf(x - pts[i].x)
				dx = minf(dx, s - dx)
				var dy := absf(y - pts[i].y)
				dy = minf(dy, s - dy)
				var dd := dx * dx + dy * dy
				if dd < d1:
					d2 = d1
					d1 = dd
					best = i
				elif dd < d2:
					d2 = dd
			var edge := sqrt(d2) - sqrt(d1)
			var g := Textures._tn(nz, x, y, s, 0.06, 0.06)
			var f := Textures._tn(nz, x + 300, y, s, 0.02, 0.02)
			var v := tints[best] * (0.8 + 0.13 * g + 0.1 * f)
			var h := 0.6 + 0.25 * g
			if edge < 1.6:
				v *= 0.38
				h = 0.05
			elif edge < 3.5:
				v *= 0.75
				h *= 0.6
			img.set_pixel(x, y, Color(0.74 * v, 0.7 * v, 0.68 * v))
			hm.set_pixel(x, y, Color(h, h, h))
	return [Textures._tex(img), Textures._normal_from(hm, 7.0)]


# ---------------------------------------------------------------- рельеф

static func zone_w(p: Vector2, zone: String) -> float:
	var z: Array = ZONES[zone]
	var c: Vector2 = z[0]
	var r: float = z[1]
	return smoothstep(r, r * 0.45, p.distance_to(c))


func island_r(a: float) -> float:
	var r := 432.0 + 36.0 * n_edge.get_noise_2d(cos(a) * 60.0, sin(a) * 60.0) + 12.0 * n_edge.get_noise_2d(cos(a) * 220.0, sin(a) * 220.0)
	return r + 78.0 * maxf(0.0, -sin(a))


func base_h(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var h := 16.0 + 7.0 * n_base.get_noise_2d(x, z) + 1.2 * n_det.get_noise_2d(x, z)
	h += 9.0 * zone_w(p, "burning_forest") * (0.4 + 0.6 * n_ridge.get_noise_2d(x * 1.6, z * 1.6))
	h = lerpf(h, 13.0 + 1.8 * sin(x * 0.05) * cos(z * 0.045) + 0.8 * n_det.get_noise_2d(x, z), zone_w(p, "ashen_wasteland") * 0.85)
	h = lerpf(h, 15.0 + 0.8 * n_det.get_noise_2d(x, z), zone_w(p, "magma_fields") * 0.9)
	var wl := zone_w(p, "lizard_territory")
	h -= 11.0 * wl
	h += 9.0 * wl * absf(n_ridge.get_noise_2d(x * 3.0, z * 3.0))
	var wh := zone_w(p, "griffin_highlands")
	h += 6.0 * wh * n_ridge.get_noise_2d(x * 2.0, z * 2.0)
	for ms in MESAS:
		var c: Vector2 = ms[0]
		var r: float = ms[1]
		var top: float = 17.0 + float(ms[2]) + 2.0 * n_det.get_noise_2d(x, z)
		var f := smoothstep(r + 7.0, r - 1.0, p.distance_to(c))
		h = maxf(h, lerpf(h, top, f))
	h += 16.0 * zone_w(p, "flame_caves") * absf(n_ridge.get_noise_2d(x * 2.5, z * 2.5))
	h += 5.0 * zone_w(p, "ancient_ruins")
	var dv := p.distance_to(VOLCANO)
	var k := clampf(1.0 - dv / VOLCANO_R, 0.0, 1.0)
	if k > 0.0:
		var cone := 240.0 * pow(k, 1.45)
		cone += (6.0 + cone * 0.07) * n_ridge.get_noise_2d(x * 2.2, z * 2.2) * clampf(cone / 25.0, 0.0, 1.0)
		h += cone
		if dv < 46.0:
			h = lerpf(CRATER_FLOOR, h, smoothstep(26.0, 46.0, dv))
	h = lerpf(h, COURT_H, smoothstep(36.0, 24.0, p.distance_to(COURT)))
	# дорога к подземелью врезана в склон
	if z < -60.0 and z > -205.0 and absf(x) < 14.0:
		var road_h := lerpf(VILLAGE_H + 2.0, COURT_H, clampf((-z - 70.0) / 130.0, 0.0, 1.0))
		h = lerpf(h, road_h, smoothstep(14.0, 8.0, absf(x)))
	h = lerpf(h, VILLAGE_H, smoothstep(100.0, 76.0, p.length()))
	var a := atan2(z, x)
	var e := clampf((island_r(a) - p.length()) / 45.0, 0.0, 1.0)
	h = lerpf(3.0 - 5.0 * absf(n_det.get_noise_2d(x * 2.0, z * 2.0)), h, smoothstep(0.0, 1.0, e))
	return h


func vi(i: int, j: int) -> int:
	return j * NV + i


func gx(i: int) -> float:
	return -HALF + i * CELL


func height_at(x: float, z: float) -> float:
	var fx := clampf((x + HALF) / CELL, 0.0, NV - 1.001)
	var fz := clampf((z + HALF) / CELL, 0.0, NV - 1.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var a := lerpf(hgt[vi(i, j)], hgt[vi(i + 1, j)], tx)
	var b := lerpf(hgt[vi(i, j + 1)], hgt[vi(i + 1, j + 1)], tx)
	return lerpf(a, b, tz)


func normal_at(x: float, z: float) -> Vector3:
	return Vector3(height_at(x - 1.5, z) - height_at(x + 1.5, z), 3.0, height_at(x, z - 1.5) - height_at(x, z + 1.5)).normalized()


func is_inside(x: float, z: float) -> bool:
	return Vector2(x, z).length() < island_r(atan2(z, x)) - 6.0


## Сглаженная ломаная (Катмулл-Ром) с шагом около step метров.
static func smooth_line(pts: Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pts.size() - 1:
		var p0: Vector2 = pts[maxi(i - 1, 0)]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[i + 1]
		var p3: Vector2 = pts[mini(i + 2, pts.size() - 1)]
		var n := maxi(1, int(p1.distance_to(p2) / step))
		for k in n:
			var t := float(k) / n
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(pts[pts.size() - 1])
	return out


## Обход клеток сетки рядом с отрезком: fn(index, расстояние, t).
func _raster(a: Vector2, b: Vector2, reach: float, fn: Callable) -> void:
	var i0 := maxi(0, int((minf(a.x, b.x) - reach + HALF) / CELL))
	var i1 := mini(NV - 1, int((maxf(a.x, b.x) + reach + HALF) / CELL) + 1)
	var j0 := maxi(0, int((minf(a.y, b.y) - reach + HALF) / CELL))
	var j1 := mini(NV - 1, int((maxf(a.y, b.y) + reach + HALF) / CELL) + 1)
	var ab := b - a
	var l2 := maxf(ab.length_squared(), 1e-6)
	for j in range(j0, j1 + 1):
		var z := gx(j)
		for i in range(i0, i1 + 1):
			var p := Vector2(gx(i), z)
			var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
			var d := p.distance_to(a + ab * t)
			if d < reach:
				fn.call(vi(i, j), d, t)


func build_heightfield() -> void:
	hgt.resize(NV * NV)
	inside.resize(NV * NV)
	lava_dist.resize(NV * NV)
	path_f.resize(NV * NV)
	lava_dist.fill(1e6)
	path_f.fill(0.0)
	for j in NV:
		for i in NV:
			var x := gx(i)
			var z := gx(j)
			hgt[vi(i, j)] = base_h(x, z)
			inside[vi(i, j)] = 1 if Vector2(x, z).length() <= island_r(atan2(z, x)) else 0
	_carve_rivers()
	_carve_pools()
	_carve_moat()
	_build_paths()


func _carve_rivers() -> void:
	river_pts = []
	for ri in RIVERS.size():
		var line := smooth_line(RIVERS[ri], 3.0)
		var ys := PackedFloat32Array()
		var ws := PackedFloat32Array()
		var prev := 1e9
		for k in line.size():
			var p := line[k]
			var y := base_h(p.x, p.y) - 1.2
			if ri == 3 or ri == 4:
				# притоки начинаются от уже проложенной реки
				y = minf(y, height_at(p.x, p.y) - 0.3) if k == 0 else y
			y = minf(y, prev - 0.04)
			prev = y
			ys.append(y)
			ws.append(lerpf(float(RIVER_W[ri]) * 0.55, float(RIVER_W[ri]), clampf(k / 40.0, 0.0, 1.0)))
		river_pts.append([line, ys, ws])
		for k in line.size() - 1:
			var a := line[k]
			var b := line[k + 1]
			var ya := ys[k]
			var yb := ys[k + 1]
			var w := ws[k] * 0.5
			var bank := 7.0 + w * 0.4
			_raster(a, b, w + bank + 16.0, func(id: int, d: float, t: float) -> void:
				var lvl := lerpf(ya, yb, t)
				lava_dist[id] = minf(lava_dist[id], maxf(0.0, d - w))
				if d < w + bank:
					var bed := lvl - 0.9
					var target := bed if d < w else lerpf(bed + 0.5, hgt[id], smoothstep(w, w + bank, d))
					hgt[id] = minf(hgt[id], target))


func _carve_pools() -> void:
	for pl in POOLS:
		var c: Vector2 = pl[0]
		var r: float = pl[1]
		var lvl := base_h(c.x, c.y) - 1.0
		pool_lvls.append(lvl)
		_raster(c, c, r + 20.0, func(id: int, d: float, _t: float) -> void:
			lava_dist[id] = minf(lava_dist[id], maxf(0.0, d - r))
			if d < r + 5.0:
				var bed := lvl - 1.0
				var target := bed if d < r else lerpf(bed + 0.6, hgt[id], smoothstep(r, r + 5.0, d))
				hgt[id] = minf(hgt[id], target))


func _carve_moat() -> void:
	_raster(Vector2.ZERO, Vector2.ZERO, MOAT_R + 16.0, func(id: int, d: float, _t: float) -> void:
		var dm := absf(d - MOAT_R)
		lava_dist[id] = minf(lava_dist[id], maxf(0.0, dm - 2.5))
		if dm < 3.2:
			hgt[id] = minf(hgt[id], lerpf(VILLAGE_H - 3.0, VILLAGE_H, smoothstep(2.4, 3.2, dm))))


## Дороги от ворот деревни к зонам. Над реками — мосты.
const PATHS := [
	[Vector2(0, -70), Vector2(0, -120), Vector2(0, -165), Vector2(0, -200)],
	[Vector2(-70, 0), Vector2(-110, -4), Vector2(-150, -12), Vector2(-195, -14), Vector2(-232, -12)],
	[Vector2(70, 0), Vector2(110, -4), Vector2(150, -10), Vector2(195, -28), Vector2(236, -48)],
	[Vector2(0, 70), Vector2(0, 125), Vector2(4, 195), Vector2(4, 265), Vector2(6, 298)],
	[Vector2(0, 120), Vector2(-55, 150), Vector2(-110, 185), Vector2(-150, 215)],
	[Vector2(0, 120), Vector2(55, 150), Vector2(110, 178), Vector2(160, 200)],
	[Vector2(110, -4), Vector2(130, -70), Vector2(160, -150), Vector2(185, -210), Vector2(200, -238)],
	[Vector2(-110, -4), Vector2(-125, -80), Vector2(-160, -165), Vector2(-185, -225), Vector2(-202, -250)],
]


func _river_level_near(p: Vector2) -> Array:
	var best := 1e9
	var lvl := 0.0
	var w := 0.0
	for r in river_pts:
		var line: PackedVector2Array = r[0]
		var ys: PackedFloat32Array = r[1]
		var ws: PackedFloat32Array = r[2]
		for k in line.size():
			var d := p.distance_to(line[k])
			if d < best:
				best = d
				lvl = ys[k]
				w = ws[k]
	return [best, lvl, w]


func _build_paths() -> void:
	path_pts = []
	bridges = []
	for pp in PATHS:
		var line := smooth_line(pp, 3.0)
		var ys := PackedFloat32Array()
		for p in line:
			ys.append(height_at(p.x, p.y))
		# сглаживание высоты дороги
		for pass_i in 4:
			var tmp := ys.duplicate()
			for k in range(1, ys.size() - 1):
				tmp[k] = (ys[k - 1] + ys[k] * 2.0 + ys[k + 1]) * 0.25
			ys = tmp
		# мосты над лавой
		var on_bridge := PackedByteArray()
		on_bridge.resize(line.size())
		for k in line.size():
			var rl := _river_level_near(line[k])
			if float(rl[0]) < float(rl[2]) * 0.5 + 5.0:
				on_bridge[k] = 1
				ys[k] = maxf(ys[k], float(rl[1]) + 3.0)
		var q := 0
		while q < line.size():
			if on_bridge[q] == 1:
				var k0 := q
				while q < line.size() and on_bridge[q] == 1:
					q += 1
				var k1 := mini(q, line.size() - 1)
				var a := line[maxi(k0 - 2, 0)]
				var b := line[mini(k1 + 1, line.size() - 1)]
				bridges.append([a, b, maxf(ys[maxi(k0 - 2, 0)], ys[mini(k1 + 1, line.size() - 1)])])
			q += 1
		path_pts.append([line, ys, on_bridge])
		for s in line.size() - 1:
			if on_bridge[s] == 1 or on_bridge[s + 1] == 1:
				continue
			var a := line[s]
			var b := line[s + 1]
			var ya := ys[s]
			var yb := ys[s + 1]
			_raster(a, b, 7.0, func(id: int, d: float, t: float) -> void:
				var f := smoothstep(6.5, 3.0, d)
				path_f[id] = maxf(path_f[id], smoothstep(4.5, 2.0, d))
				if lava_dist[id] > 3.0:
					hgt[id] = lerpf(hgt[id], lerpf(ya, yb, t), f * 0.9))


# ---------------------------------------------------------------- сетка рельефа

func terrain_color(x: float, z: float, id: int, nrm: Vector3) -> Color:
	var p := Vector2(x, z)
	var h := hgt[id]
	var c := Color(0.42, 0.31, 0.25)
	c = c.lerp(Color(0.2, 0.16, 0.14), zone_w(p, "burning_forest"))
	c = c.lerp(Color(0.7, 0.68, 0.65), zone_w(p, "ashen_wasteland"))
	c = c.lerp(Color(0.48, 0.24, 0.16), zone_w(p, "magma_fields"))
	c = c.lerp(Color(0.3, 0.17, 0.13), zone_w(p, "lizard_territory"))
	c = c.lerp(Color(0.55, 0.45, 0.38), zone_w(p, "griffin_highlands"))
	c = c.lerp(Color(0.27, 0.23, 0.23), zone_w(p, "flame_caves"))
	c = c.lerp(Color(0.5, 0.43, 0.37), zone_w(p, "ancient_ruins"))
	var dv := p.distance_to(VOLCANO)
	c = c.lerp(Color(0.2, 0.17, 0.16), smoothstep(200.0, 120.0, dv))
	c = c.lerp(Color(0.5, 0.47, 0.45), smoothstep(120.0, 190.0, h) * 0.7)
	c = c.lerp(Color(0.45, 0.42, 0.4), smoothstep(80.0, 70.0, p.length()))
	c = c.lerp(Color(0.18, 0.15, 0.14), smoothstep(0.35, 0.75, 1.0 - nrm.y))
	c = c.lerp(Color(0.56, 0.43, 0.32), path_f[id] * 0.85)
	var glow := smoothstep(16.0, 0.0, lava_dist[id])
	c = c.lerp(Color(0.95, 0.38, 0.12), glow * 0.55)
	var v := 0.88 + 0.22 * n_det.get_noise_2d(x * 0.7, z * 0.7)
	return Color(c.r * v, c.g * v, c.b * v)


func _grid_normal(i: int, j: int) -> Vector3:
	var hl := hgt[vi(maxi(i - 1, 0), j)]
	var hr := hgt[vi(mini(i + 1, NV - 1), j)]
	var hd := hgt[vi(i, maxi(j - 1, 0))]
	var hu := hgt[vi(i, mini(j + 1, NV - 1))]
	return Vector3(hl - hr, 2.0 * CELL, hd - hu).normalized()


## Куски рельефа 100×100 м: [ArrayMesh, начало куска]. Пустые куски пропускаются.
func build_terrain_chunks() -> Array:
	var out: Array = []
	var nch := (NV - 1) / CHUNK
	for cj in nch:
		for ci in nch:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var count := 0
			var base_i := ci * CHUNK
			var base_j := cj * CHUNK
			for lj in CHUNK + 1:
				for li in CHUNK + 1:
					var i := base_i + li
					var j := base_j + lj
					var id := vi(i, j)
					var n := _grid_normal(i, j)
					st.set_color(terrain_color(gx(i), gx(j), id, n))
					st.set_normal(n)
					st.add_vertex(Vector3(gx(i), hgt[id], gx(j)))
			for lj in CHUNK:
				for li in CHUNK:
					var i := base_i + li
					var j := base_j + lj
					if inside[vi(i, j)] == 0 or inside[vi(i + 1, j)] == 0 or inside[vi(i, j + 1)] == 0 or inside[vi(i + 1, j + 1)] == 0:
						continue
					var a := lj * (CHUNK + 1) + li
					var b := a + 1
					var c := a + CHUNK + 1
					var d := c + 1
					# по часовой стрелке, если смотреть сверху
					st.add_index(a)
					st.add_index(b)
					st.add_index(c)
					st.add_index(b)
					st.add_index(d)
					st.add_index(c)
					count += 1
			if count == 0:
				continue
			st.set_material(mats["terrain"])
			var mesh := st.commit()
			mesh.resource_name = "terrain_%d_%d" % [ci, cj]
			out.append([mesh, "Terrain_%02d_%02d" % [ci, cj]])
	return out


## Днище летающего острова: скалы, свисающие сталактиты, светящиеся лавовые жилы.
func draw_underside() -> void:
	var k := 150
	var levels := [[-330.0, 0.0], [-300.0, 0.16], [-255.0, 0.36], [-195.0, 0.56], [-135.0, 0.74], [-85.0, 0.87], [-42.0, 0.96], [-10.0, 1.0], [0.0, 0.985]]
	var rows: Array = []
	var r_noise := FastNoiseLite.new()
	r_noise.seed = 77
	r_noise.frequency = 0.02
	for li in levels.size():
		var y: float = levels[li][0]
		var f: float = levels[li][1]
		var row := PackedVector3Array()
		for j in k:
			var th := TAU * j / k
			var dir := Vector2(sin(th), cos(th))
			var a := atan2(dir.y, dir.x)
			var rr := island_r(a)
			var r := rr * f
			if li == levels.size() - 1:
				r = rr - 5.0
			elif li == levels.size() - 2:
				r = rr + 4.0
			var depth := -y
			var jit := r_noise.get_noise_2d(j * 7.0, li * 13.0)
			r += (5.0 + depth * 0.09) * jit * (0.0 if li >= levels.size() - 1 else 1.0)
			r = maxf(r, 0.0)
			var yy := y + (4.0 + depth * 0.03) * r_noise.get_noise_2d(j * 11.0 + 500.0, li * 5.0) * (0.0 if li == levels.size() - 1 else 1.0)
			row.append(Vector3(dir.x * r, yy, dir.y * r))
		rows.append(row)
	for li in rows.size() - 1:
		var r0: PackedVector3Array = rows[li]
		var r1: PackedVector3Array = rows[li + 1]
		for j in k:
			var j2 := (j + 1) % k
			m("rock_world").quad(r0[j], r0[j2], r1[j2], r1[j], rng.randf_range(0.55, 0.85))
	# сталактиты
	for s in 46:
		var li := rng.randi_range(1, 5)
		var j := rng.randi_range(0, k - 1)
		var base: Vector3 = (rows[li] as PackedVector3Array)[j]
		base = base * 0.93
		base.y += 6.0
		var length := rng.randf_range(30.0, 95.0) * (1.2 if li < 3 else 0.8)
		var rad := rng.randf_range(7.0, 16.0)
		var rings := []
		var steps := 5
		for q in steps + 1:
			var t := float(q) / steps
			var rq := rad * pow(1.0 - t, 1.3)
			var off := Vector2(rng.randf_range(-2.0, 2.0), rng.randf_range(-2.0, 2.0)) * t
			rings.append(rg(base.y - length * t, rq, rq * rng.randf_range(0.7, 1.0), base.x + off.x, base.z + off.y))
		rings.reverse()
		m("rock_world").loft(rings, 6, {"shade": rng.randf_range(0.5, 0.75), "phase": rng.randf() * TAU})
	# лавовые жилы на боках днища
	for v in 30:
		var j0 := rng.randi_range(0, k - 1)
		var pts := PackedVector3Array()
		var widths: Array[float] = []
		var jj := float(j0)
		for li in range(levels.size() - 2, 1, -1):
			var row: PackedVector3Array = rows[li]
			var jf := wrapi(int(round(jj)), 0, k)
			var p := row[jf]
			pts.append(p * 1.006 + Vector3(0, 0, 0))
			widths.append(rng.randf_range(0.8, 2.4))
			jj += rng.randf_range(-1.5, 1.5)
		var grid: Array = []
		var left := PackedVector3Array()
		var right := PackedVector3Array()
		for q in pts.size():
			var p := pts[q]
			var tang := Vector3(p.z, 0, -p.x).normalized()
			left.append(p - tang * widths[q])
			right.append(p + tang * widths[q])
		grid.append(left)
		grid.append(right)
		var g2: Array = []
		for q in pts.size():
			g2.append(PackedVector3Array([left[q], right[q]]))
		m("ember").sheet(g2)


## Лента лавы: точки (x,z), высоты, ширины → сетка с UV в метрах (V — вдоль течения).
func lava_ribbon(line: PackedVector2Array, ys: PackedFloat32Array, ws: PackedFloat32Array, extra: float = 1.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := 0.0
	var n := line.size()
	var verts := 0
	for k in n:
		if k > 0:
			along += line[k].distance_to(line[k - 1])
		var dir := (line[mini(k + 1, n - 1)] - line[maxi(k - 1, 0)]).normalized()
		var side := Vector2(-dir.y, dir.x)
		var hw := ws[k] * 0.5 + extra
		for s in [-1.0, 1.0]:
			var p: Vector2 = line[k] + side * hw * s
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(hw * (s + 1.0), along))
			st.add_vertex(Vector3(p.x, ys[k], p.y))
			verts += 1
	for k in n - 1:
		var a := k * 2
		st.add_index(a)
		st.add_index(a + 2)
		st.add_index(a + 1)
		st.add_index(a + 1)
		st.add_index(a + 2)
		st.add_index(a + 3)
	st.set_material(mats["lava"])
	return st.commit()


## Лавопад с края острова: начинается в точке p, падает вниз и немного наружу.
func lava_fall(p: Vector3, outward: Vector2, width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := Vector2(-outward.y, outward.x)
	var steps := 26
	var along := 0.0
	var prev := p
	for q in steps + 1:
		var t := float(q) / steps
		var drop := t * 320.0
		var out := 6.0 + sqrt(t) * 26.0
		var c := Vector3(p.x + outward.x * out, p.y - drop, p.z + outward.y * out)
		along += c.distance_to(prev)
		prev = c
		var w := width * (0.5 + 0.5 * (1.0 - t)) + 2.0 * t
		for s in [-1.0, 1.0]:
			st.set_normal(Vector3(outward.x, 0, outward.y))
			st.set_uv(Vector2(w * (s + 1.0), along))
			st.add_vertex(c + Vector3(side.x, 0, side.y) * w * 0.5 * s)
	for q in steps:
		var a := q * 2
		st.add_index(a)
		st.add_index(a + 2)
		st.add_index(a + 1)
		st.add_index(a + 1)
		st.add_index(a + 2)
		st.add_index(a + 3)
	st.set_material(mats["lava_fall"])
	return st.commit()


## Диск/кольцо лавы (озеро, ров, кратер).
func lava_disc(c: Vector3, r_out: float, r_in: float = 0.0, segs: int = 40) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in segs:
		var a0 := TAU * q / segs
		var a1 := TAU * (q + 1) / segs
		var w0 := 1.0 + 0.08 * sin(q * 2.7)
		var w1 := 1.0 + 0.08 * sin((q + 1) * 2.7)
		var o0 := Vector3(cos(a0), 0, sin(a0)) * r_out * (w0 if r_in == 0.0 else 1.0)
		var o1 := Vector3(cos(a1), 0, sin(a1)) * r_out * (w1 if r_in == 0.0 else 1.0)
		var i0 := Vector3(cos(a0), 0, sin(a0)) * r_in
		var i1 := Vector3(cos(a1), 0, sin(a1)) * r_in
		for v in [i0, o1, o0, i0, i1, o1]:
			var pv: Vector3 = v
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(pv.x + c.x, pv.z + c.z))
			st.add_vertex(c + pv)
	st.set_material(mats["lava"])
	return st.commit()

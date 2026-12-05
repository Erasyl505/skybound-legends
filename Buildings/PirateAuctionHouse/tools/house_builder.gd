extends "res://Buildings/PirateAuctionHouse/tools/house_props.gd"
## Собирает аукционный дом пиратского торговца из модулей.
## Оси: +Z — фасад (к гавани), +Y — вверх, земля на y = 0, пол первого этажа на y ≈ 0.52.

const Textures := preload("res://Buildings/PirateAuctionHouse/tools/house_textures.gd")
const Materials := preload("res://Buildings/PirateAuctionHouse/tools/house_materials.gd")

const ROOF_TAN := 0.625
const RIDGE_Y := 9.51
const EAVE_X := 5.2

var textures: Dictionary = {}
var meshes: Dictionary = {}
var _colliders: Array = []
var _lights: Array = []
var _building: Node3D
## Материал стен для _wall (у аукционного дома — доски).
var wall_mat := "planks"


func build() -> Node3D:
	rng.seed = 4242
	textures = Textures.create_all()
	mats = Materials.create_all(textures)
	for k in mats:
		(mats[k] as Material).resource_name = k

	var root := Node3D.new()
	root.name = "PirateAuctionHouse"
	_building = Node3D.new()
	_building.name = "Building"
	root.add_child(_building)

	var structure := _group(_building, "Structure")
	_module(structure, "Foundation", _build_foundation)
	_module(structure, "WallsGround", _build_walls_ground)
	_module(structure, "FrameGround", _build_frame_ground)
	_module(structure, "WallsUpper", _build_walls_upper)
	_module(structure, "Gables", _build_gables)
	_module(structure, "Roof", _build_roof)
	_module(structure, "Doors", _build_doors)
	_module(structure, "Shutters", _build_shutters)
	_module(structure, "Balcony", _build_balcony)

	var deco := _group(_building, "Decor")
	_module(deco, "Sign", _build_sign)
	_module(deco, "PirateFlag", _build_flag)
	_module(deco, "SailAwnings", _build_awnings)
	_module(deco, "Bunting", _build_bunting)
	_module(deco, "FishingNet", _build_net)
	_module(deco, "Ropes", _build_ropes)
	_module(deco, "LanternMounts", _build_lantern_mounts)

	_build_props(_group(_building, "Props"))
	_build_interior(_group(_building, "Interior"))
	_build_lanterns(_group(_building, "Lanterns"))

	# Отражения внутри зала берутся из самого зала, а не с неба.
	var probe := ReflectionProbe.new()
	probe.name = "InteriorReflection"
	probe.position = Vector3(0, 2.25, 0)
	probe.size = Vector3(8.6, 3.5, 6.6)
	probe.interior = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.42, 0.3, 0.2)
	probe.ambient_color_energy = 0.55
	root.add_child(probe)

	var body := StaticBody3D.new()
	body.name = "Collision"
	root.add_child(body)
	var i := 0
	for c in _colliders:
		var cs := CollisionShape3D.new()
		cs.name = "Box%02d" % i
		var shape := BoxShape3D.new()
		shape.size = c[1]
		cs.shape = shape
		cs.transform = c[0]
		body.add_child(cs)
		i += 1
	return root


# ---------------------------------------------------------------- утилиты сцены

func _group(parent: Node, name: String) -> Node3D:
	var n := Node3D.new()
	n.name = name
	parent.add_child(n)
	return n


func _module(parent: Node3D, name: String, fn: Callable) -> MeshInstance3D:
	begin()
	fn.call()
	var mesh := finish(name)
	meshes[name] = mesh
	return _inst(parent, name, mesh, Transform3D.IDENTITY)


func _inst(parent: Node3D, name: String, mesh: ArrayMesh, t: Transform3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.transform = t
	parent.add_child(mi)
	return mi


func _shared(name: String, fn: Callable) -> ArrayMesh:
	if not meshes.has(name):
		# Готовая модель может понадобиться посреди сборки другой детали — сохраняем её состояние.
		var saved_acc := _acc
		var saved_order := _order
		var saved_xf := xf
		var saved_stack := _stack
		begin()
		meshes[name] = fn.call()
		_acc = saved_acc
		_order = saved_order
		xf = saved_xf
		_stack = saved_stack
	return meshes[name]


func _col(center: Vector3, size: Vector3, basis: Basis = Basis.IDENTITY) -> void:
	_colliders.append([Transform3D(basis, center), size])


## Стена с проёмами. along_x — стена параллельна X (стоит на z = pos), иначе параллельна Z (на x = pos).
## holes: [[центр, ширина, низ, верх], ...]
func _wall(along_x: bool, pos: float, a0: float, a1: float, y0: float, y1: float, t: float, holes: Array) -> void:
	var hs := holes.duplicate()
	hs.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	var cur := a0
	for h in hs:
		var hc: float = h[0]
		var hw: float = h[1]
		var hb: float = h[2]
		var ht: float = h[3]
		_wall_piece(along_x, pos, cur, hc - hw * 0.5, y0, y1, t)
		_wall_piece(along_x, pos, hc - hw * 0.5, hc + hw * 0.5, y0, hb, t)
		_wall_piece(along_x, pos, hc - hw * 0.5, hc + hw * 0.5, ht, y1, t)
		cur = hc + hw * 0.5
	_wall_piece(along_x, pos, cur, a1, y0, y1, t)


func _wall_piece(along_x: bool, pos: float, a: float, b: float, y0: float, y1: float, t: float) -> void:
	if b - a < 0.01 or y1 - y0 < 0.01:
		return
	var c := (a + b) * 0.5
	var center := Vector3(c, (y0 + y1) * 0.5, pos) if along_x else Vector3(pos, (y0 + y1) * 0.5, c)
	var size := Vector3(b - a, y1 - y0, t) if along_x else Vector3(t, y1 - y0, b - a)
	mw(wall_mat).box(center, size, Vector3.ZERO, 1.0, 0 if along_x else 2)
	_col(center, size)


## Створка (дверь, ставня): петля в hinge, полотно уходит вдоль локальной +X после поворота yaw.
## handle: +1/-1 — сторона ручки и накладок, 0 — без ручки.
func _panel(hinge: Vector3, yaw: float, w: float, h: float, handle: int) -> void:
	push(Transform3D(Basis(Vector3.UP, yaw), hinge))
	var n := maxi(2, int(round(w / 0.2)))
	var pw := w / n
	for i in n:
		m("wood").box(Vector3(pw * (i + 0.5), h * 0.5 - rng.randf_range(0.0, 0.015), 0), Vector3(pw - 0.012, h - rng.randf_range(0.0, 0.03), 0.06),
			Vector3.ZERO, rng.randf_range(0.86, 1.0), 1)
	var side := float(handle if handle != 0 else 1)
	var straps := [h * 0.15, h * 0.85]
	if h > 2.0:
		straps.append(h * 0.5)
	for y in straps:
		m("iron").box(Vector3(w * 0.45, y, 0.036 * side), Vector3(w * 0.9, 0.06, 0.014))
		m("iron").box(Vector3(0.02, y, 0), Vector3(0.05, 0.08, 0.09))
	m("beam").box(Vector3(w * 0.5, h * 0.12, -0.045 * side), Vector3(w * 0.92, 0.12, 0.03))
	m("beam").box(Vector3(w * 0.5, h * 0.88, -0.045 * side), Vector3(w * 0.92, 0.12, 0.03))
	m("beam").strut(Vector3(w * 0.08, h * 0.16, -0.045 * side), Vector3(w * 0.92, h * 0.84, -0.045 * side), 0.03, 0.11)
	if handle != 0:
		var c := Vector3(w - 0.16, h * 0.45, 0.055 * side)
		m("iron").box(c + Vector3(0, 0.05, -0.012 * side), Vector3(0.07, 0.09, 0.012))
		ring_tube("iron", c, Vector3.RIGHT, Vector3.UP, 0.055, 0.011, 10, 5)
	pop()


## Окно со стеклом (второй этаж): переплёт и рама на фасаде. normal — наружу.
func _glass_window(center: Vector3, w: float, h: float, normal: Vector3) -> void:
	var yaw := atan2(normal.x, normal.z)
	push(Transform3D(Basis(Vector3.UP, yaw), center))
	m("glass_dark").box(Vector3(0, 0, 0.0), Vector3(w, h, 0.04))
	m("beam").box(Vector3(0, 0, 0.04), Vector3(0.05, h, 0.04))
	m("beam").box(Vector3(0, 0, 0.04), Vector3(w, 0.05, 0.04))
	m("beam").box(Vector3(0, h * 0.5 + 0.05, 0.11), Vector3(w + 0.26, 0.1, 0.1))
	m("beam").box(Vector3(0, -h * 0.5 - 0.04, 0.13), Vector3(w + 0.3, 0.07, 0.16))
	for sx in [-1.0, 1.0]:
		m("beam").box(Vector3(sx * (w * 0.5 + 0.05), 0, 0.11), Vector3(0.1, h + 0.1, 0.1))
	pop()


# ---------------------------------------------------------------- фундамент и крыльцо

func _build_foundation() -> void:
	mw("stone").box(Vector3(0, 0.25, -0.05), Vector3(9.4, 0.5, 7.3))
	_col(Vector3(0, 0.25, -0.05), Vector3(9.4, 0.5, 7.3))
	mw("floor").box(Vector3(0, 0.5, 0), Vector3(8.6, 0.05, 6.6), Vector3.ZERO, 1.0, 0)
	mw("floor").box(Vector3(0, 0.44, 4.35), Vector3(9.4, 0.12, 1.7), Vector3.ZERO, 1.0, 0)
	_col(Vector3(0, 0.44, 4.35), Vector3(9.4, 0.12, 1.7))
	m("beam").box(Vector3(0, 0.33, 5.22), Vector3(9.5, 0.16, 0.1))
	for x in [-4.6, -2.6, 2.6, 4.6]:
		m("beam").box(Vector3(x, 0.0, 5.12), Vector3(0.18, 0.9, 0.18))
	for x in [-4.6, -1.25, 1.25, 4.6]:
		m("beam").cyl(Vector3(x, 0.38, 5.12), Vector3(x, 1.35, 5.12), 0.075, 0.07, 8)
		m("beam").loft([rg(1.35, 0.07, -1, x, 5.12), rg(1.4, 0.04, -1, x, 5.12)], 8, {"cap_top": true})
		m("iron").cyl(Vector3(x, 1.18, 5.12), Vector3(x, 1.22, 5.12), 0.08, 0.08, 8, false)
		_col(Vector3(x, 0.9, 5.12), Vector3(0.16, 1.0, 0.16))
	mw("floor").box(Vector3(0, 0.27, 5.45), Vector3(2.2, 0.12, 0.5), Vector3.ZERO, 1.0, 0)
	mw("floor").box(Vector3(0, 0.11, 5.95), Vector3(2.2, 0.12, 0.5), Vector3.ZERO, 1.0, 0)
	for sx in [-1.0, 1.0]:
		m("beam").box(Vector3(sx * 1.13, 0.17, 5.7), Vector3(0.08, 0.34, 1.0))
	_col(Vector3(0, 0.27, 5.45), Vector3(2.2, 0.12, 0.5))
	_col(Vector3(0, 0.11, 5.95), Vector3(2.2, 0.12, 0.5))
	_col(Vector3(0, 0.5, 0), Vector3(8.6, 0.05, 6.6))


# ---------------------------------------------------------------- первый этаж

func _build_walls_ground() -> void:
	_wall(true, 3.4, -4.3, 4.3, 0.5, 4.0, 0.2, [[0.0, 2.0, 0.5, 3.3], [-2.75, 2.2, 1.6, 3.2], [2.75, 2.2, 1.6, 3.2]])
	_wall(true, -3.4, -4.3, 4.3, 0.5, 4.0, 0.2, [])
	_wall(false, -4.4, -3.5, 3.5, 0.5, 4.0, 0.2, [[0.0, 1.4, 1.8, 3.1]])
	_wall(false, 4.4, -3.5, 3.5, 0.5, 4.0, 0.2, [[0.0, 1.4, 1.8, 3.1]])


func _build_frame_ground() -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			m("beam").box(Vector3(sx * 4.42, 2.25, sz * 3.42), Vector3(0.32, 3.5, 0.32))
	# нижние брусья
	m("beam").box(Vector3(-2.68, 0.6, 3.52), Vector3(3.3, 0.2, 0.08))
	m("beam").box(Vector3(2.68, 0.6, 3.52), Vector3(3.3, 0.2, 0.08))
	m("beam").box(Vector3(0, 0.6, -3.52), Vector3(8.7, 0.2, 0.08))
	for sx in [-1.0, 1.0]:
		m("beam").box(Vector3(sx * 4.52, 0.6, 0), Vector3(0.08, 0.2, 6.7))
	# пояс перекрытия
	m("beam").box(Vector3(0, 3.9, -3.53), Vector3(9.1, 0.22, 0.1))
	for sx in [-1.0, 1.0]:
		m("beam").box(Vector3(sx * 4.53, 3.9, 0.2), Vector3(0.1, 0.22, 7.4))
	# балки потолка — концы выходят наружу под выступающим вторым этажом
	for x in [-3.6, -2.4, -1.2, 0.0, 1.2, 2.4, 3.6]:
		m("beam").box(Vector3(x, 3.88, 0.3), Vector3(0.2, 0.24, 7.55))
	mw("floor").box(Vector3(0, 4.075, 0.2), Vector3(9.0, 0.15, 7.4), Vector3.ZERO, 1.0, 0)
	_col(Vector3(0, 4.075, 0.2), Vector3(9.0, 0.15, 7.4))
	m("beam").box(Vector3(0, 4.085, 3.93), Vector3(9.1, 0.17, 0.06))
	# дверной проём
	for sx in [-1.0, 1.0]:
		m("beam").box(Vector3(sx * 1.08, 1.9, 3.4), Vector3(0.18, 2.8, 0.32))
	m("beam").box(Vector3(0, 3.42, 3.4), Vector3(2.5, 0.26, 0.34))
	# широкие окна аукциона с прилавком-подоконником
	for c in [-2.75, 2.75]:
		for sx in [-1.0, 1.0]:
			m("beam").box(Vector3(c + sx * 1.17, 2.4, 3.4), Vector3(0.14, 1.7, 0.3))
			m("beam").strut(Vector3(c + sx * 0.9, 1.12, 3.52), Vector3(c + sx * 0.9, 1.5, 3.8), 0.07)
		m("beam").box(Vector3(c, 3.3, 3.4), Vector3(2.6, 0.2, 0.32))
		m("wood").box(Vector3(c, 1.56, 3.45), Vector3(2.6, 0.08, 0.75), Vector3.ZERO, 1.0, 0)
	# боковые окна
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			m("beam").box(Vector3(sx * 4.4, 2.45, sz * 0.77), Vector3(0.3, 1.45, 0.14))
		m("beam").box(Vector3(sx * 4.4, 3.2, 0), Vector3(0.32, 0.18, 1.8))
		m("wood").box(Vector3(sx * 4.45, 1.76, 0), Vector3(0.48, 0.07, 1.7), Vector3.ZERO, 1.0, 2)


# ---------------------------------------------------------------- второй этаж и фронтоны

func _build_walls_upper() -> void:
	_wall(true, 3.75, -4.3, 4.3, 4.15, 6.7, 0.2, [[0.0, 1.3, 4.15, 6.35], [-2.8, 1.0, 5.0, 6.0], [2.8, 1.0, 5.0, 6.0]])
	_wall(true, -3.4, -4.3, 4.3, 4.15, 6.7, 0.2, [[0.0, 1.0, 5.0, 6.0]])
	_wall(false, -4.4, -3.5, 3.85, 4.15, 6.7, 0.2, [[0.0, 1.0, 5.0, 6.0]])
	_wall(false, 4.4, -3.5, 3.85, 4.15, 6.7, 0.2, [[0.0, 1.0, 5.0, 6.0]])
	for sx in [-1.0, 1.0]:
		m("beam").box(Vector3(sx * 4.42, 5.425, 3.77), Vector3(0.3, 2.55, 0.3))
		m("beam").box(Vector3(sx * 4.42, 5.425, -3.42), Vector3(0.3, 2.55, 0.3))
		m("beam").box(Vector3(sx * 4.43, 6.7, 0.17), Vector3(0.3, 0.18, 7.6))
		# раскосы на боковых стенах
		var x: float = sx * 4.53
		m("beam").strut(Vector3(x, 4.25, 3.6), Vector3(x, 6.55, 1.3), 0.08, 0.16)
		m("beam").strut(Vector3(x, 4.25, -3.3), Vector3(x, 6.55, -1.0), 0.08, 0.16)
	m("beam").box(Vector3(0, 6.7, 3.77), Vector3(9.1, 0.18, 0.3))
	m("beam").box(Vector3(0, 6.7, -3.42), Vector3(9.1, 0.18, 0.3))
	# рама балконной двери
	for sx in [-1.0, 1.0]:
		m("beam").box(Vector3(sx * 0.72, 5.25, 3.78), Vector3(0.14, 2.2, 0.3))
	m("beam").box(Vector3(0, 6.42, 3.78), Vector3(1.6, 0.16, 0.32))
	_glass_window(Vector3(-2.8, 5.5, 3.75), 1.0, 1.0, Vector3.BACK)
	_glass_window(Vector3(2.8, 5.5, 3.75), 1.0, 1.0, Vector3.BACK)
	_glass_window(Vector3(0, 5.5, -3.4), 1.0, 1.0, Vector3.FORWARD)
	_glass_window(Vector3(4.4, 5.5, 0), 1.0, 1.0, Vector3.RIGHT)
	_glass_window(Vector3(-4.4, 5.5, 0), 1.0, 1.0, Vector3.LEFT)


func _build_gables() -> void:
	var apex := RIDGE_Y
	for zz in [[3.65, 3.85], [-3.5, -3.3]]:
		var z0: float = zz[0]
		var z1: float = zz[1]
		var a0 := Vector3(-4.5, 6.7, z0)
		var b0 := Vector3(4.5, 6.7, z0)
		var c0 := Vector3(0, apex, z0)
		var a1 := Vector3(-4.5, 6.7, z1)
		var b1 := Vector3(4.5, 6.7, z1)
		var c1 := Vector3(0, apex, z1)
		var pl := mw("planks")
		pl.grain = 0
		pl.tri(a1, b1, c1)
		pl.tri(a0, c0, b0)
		pl.quad(b0, c0, c1, b1)
		pl.quad(c0, a0, a1, c1)
		var zc := z1 + 0.02 if z0 > 0 else z0 - 0.02
		var dz := 1.0 if z0 > 0 else -1.0
		# круглое (восьмиугольное) окно фронтона
		m("beam").cyl(Vector3(0, 7.75, zc - dz * 0.04), Vector3(0, 7.75, zc + dz * 0.05), 0.47, 0.47, 8)
		m("glass_dark").cyl(Vector3(0, 7.75, zc + dz * 0.04), Vector3(0, 7.75, zc + dz * 0.07), 0.37, 0.37, 8)
		m("beam").box(Vector3(0, 7.75, zc + dz * 0.08), Vector3(0.06, 0.76, 0.04))
		m("beam").box(Vector3(0, 7.75, zc + dz * 0.08), Vector3(0.76, 0.06, 0.04))
		# вертикальные доски-нащельники
		for x in [-3.0, -1.5, 1.5, 3.0]:
			var top: float = apex - ROOF_TAN * absf(x) - 0.1
			m("beam").box(Vector3(x, (6.8 + top) * 0.5, zc + dz * 0.01), Vector3(0.12, top - 6.8, 0.05))


func _build_roof() -> void:
	var a := atan(ROOF_TAN)
	var ca := cos(a)
	var sa := sin(a)
	var top_y := RIDGE_Y + 0.12 / ca
	var z0 := -3.95
	var z1 := 4.4
	var zc := (z0 + z1) * 0.5
	var zl := z1 - z0
	for s in [-1.0, 1.0]:
		var nrm := Vector3(s * sa, ca, 0)
		var center: Vector3 = Vector3(s * EAVE_X * 0.5, RIDGE_Y - ROOF_TAN * EAVE_X * 0.5, zc) + nrm * 0.06
		var rot := Vector3(0, 0, -s * a)
		m("planks").box(center, Vector3(EAVE_X / ca + 0.02, 0.12, zl), rot, 0.9, 0)
		_col(center, Vector3(EAVE_X / ca, 0.12, zl), Basis.from_euler(rot))
		# черепица рядами снизу вверх, ряды внахлёст и со сдвигом
		var row := 0
		var sd := 0.0
		while sd < EAVE_X / ca - 0.2:
			var along := sd + 0.27
			var xc := EAVE_X - along * ca
			var p := Vector3(s * xc, top_y - ROOF_TAN * xc, 0) + nrm * 0.035
			var zcur := z0 - 0.05 - (0.22 if row % 2 == 1 else 0.0)
			while zcur < z1:
				var w := rng.randf_range(0.36, 0.5)
				if zcur + w > z1 + 0.03:
					w = z1 + 0.03 - zcur
				if w > 0.12:
					var zz := maxf(zcur, z0 - 0.05)
					var ww := zcur + w - zz
					if ww > 0.12:
						m("shingle").box(Vector3(p.x, p.y, zz + ww * 0.5), Vector3(0.56, 0.045, ww - 0.025),
							Vector3(rng.randf_range(-0.025, 0.025), rng.randf_range(-0.04, 0.04), -s * (a - 0.07) + rng.randf_range(-0.02, 0.02)),
							rng.randf_range(0.8, 1.05), 2)
				zcur += w
			sd += 0.4
			row += 1
		# лобовая доска у свеса
		m("beam").box(Vector3(s * (EAVE_X + 0.02), RIDGE_Y - ROOF_TAN * EAVE_X + 0.02, zc), Vector3(0.08, 0.26, zl + 0.05))
		# ветровые доски по краям фронтонов
		for z in [z1 + 0.03, z0 - 0.08]:
			m("beam").box(Vector3(center.x, center.y + 0.04, z), Vector3(EAVE_X / ca + 0.05, 0.32, 0.07), rot)
	m("beam").box(Vector3(0, top_y + 0.02, zc), Vector3(0.3, 0.3, zl + 0.1), Vector3(0, 0, PI / 4.0))


# ---------------------------------------------------------------- двери, ставни, балкон

func _build_doors() -> void:
	_panel(Vector3(-1.0, 0.53, 3.5), deg_to_rad(-75.0), 1.0, 2.75, 1)
	_panel(Vector3(1.0, 0.53, 3.5), deg_to_rad(-105.0), 1.0, 2.75, -1)
	_panel(Vector3(-0.65, 4.16, 3.76), 0.0, 1.3, 2.18, 1)


func _build_shutters() -> void:
	for sx in [-1.0, 1.0]:
		var x: float = sx * 4.53
		var y_up := deg_to_rad(-75.0) if sx > 0 else deg_to_rad(-105.0)
		var y_dn := deg_to_rad(75.0) if sx > 0 else deg_to_rad(105.0)
		_panel(Vector3(x, 1.82, 0.7), y_up, 0.7, 1.26, 0)
		_panel(Vector3(x, 1.82, -0.7), y_dn, 0.7, 1.26, 0)
		_panel(Vector3(x, 5.0, 0.5), y_up, 0.5, 1.0, 0)
		_panel(Vector3(x, 5.0, -0.5), y_dn, 0.5, 1.0, 0)
	for c in [-2.8, 2.8]:
		_panel(Vector3(c + 0.5, 5.0, 3.88), deg_to_rad(-15.0), 0.5, 1.0, 0)
		_panel(Vector3(c - 0.5, 5.0, 3.88), deg_to_rad(-165.0), 0.5, 1.0, 0)
	_panel(Vector3(0.5, 5.0, -3.53), deg_to_rad(15.0), 0.5, 1.0, 0)
	_panel(Vector3(-0.5, 5.0, -3.53), deg_to_rad(165.0), 0.5, 1.0, 0)


func _build_balcony() -> void:
	mw("floor").box(Vector3(0, 4.09, 4.45), Vector3(4.4, 0.12, 1.2), Vector3.ZERO, 1.0, 0)
	_col(Vector3(0, 4.09, 4.45), Vector3(4.4, 0.12, 1.2))
	m("beam").box(Vector3(0, 4.07, 5.08), Vector3(4.5, 0.16, 0.08))
	for x in [-1.9, 0.0, 1.9]:
		m("beam").box(Vector3(x, 3.96, 4.45), Vector3(0.14, 0.14, 1.25))
	for sx in [-1.0, 1.0]:
		m("beam").strut(Vector3(sx * 1.9, 3.0, 3.55), Vector3(sx * 1.9, 3.93, 4.95), 0.12)
		m("iron").box(Vector3(sx * 1.9, 3.0, 3.53), Vector3(0.18, 0.18, 0.04))
	# перила
	for i in 7:
		var x := -2.15 + 4.3 * i / 6.0
		m("beam").box(Vector3(x, 4.67, 5.0), Vector3(0.1, 1.04, 0.1))
		m("beam").loft([rg(5.19, 0.05, -1, x, 5.0), rg(5.25, 0.0, -1, x, 5.0)], 4, {"phase": PI / 4.0})
	for sx in [-1.0, 1.0]:
		m("beam").box(Vector3(sx * 2.15, 4.67, 4.4), Vector3(0.1, 1.04, 0.1))
		m("beam").box(Vector3(sx * 2.15, 5.17, 4.45), Vector3(0.12, 0.08, 1.15))
		m("beam").box(Vector3(sx * 2.15, 4.3, 4.45), Vector3(0.08, 0.06, 1.15))
		var z := 3.98
		while z < 4.95:
			m("wood").box(Vector3(sx * 2.15, 4.73, z), Vector3(0.04, 0.82, 0.04))
			z += 0.19
	m("beam").box(Vector3(0, 5.17, 5.0), Vector3(4.42, 0.08, 0.13))
	m("beam").box(Vector3(0, 4.3, 5.0), Vector3(4.3, 0.06, 0.08))
	var bx := -2.05
	while bx < 2.1:
		m("wood").box(Vector3(bx, 4.73, 5.0), Vector3(0.04, 0.82, 0.04))
		bx += 0.18
	_col(Vector3(0, 4.67, 5.0), Vector3(4.4, 1.0, 0.12))
	# верёвка, намотанная на перила
	var pts := PackedVector3Array()
	for i in 60:
		var t := float(i) / 59.0
		var ang := t * TAU * 7.0
		pts.append(Vector3(1.2 + t * 0.45, 5.17 + cos(ang) * 0.075, 5.0 + sin(ang) * 0.085))
	m("rope").tube(pts, 0.018, 5)


# ---------------------------------------------------------------- вывеска с черепом и саблями

func _build_sign() -> void:
	for sx in [-1.0, 1.0]:
		chain(Vector3(sx * 0.72, 4.02, 4.92), Vector3(sx * 0.72, 3.77, 4.92), 0.07)
		m("iron").box(Vector3(sx * 0.72, 4.03, 4.92), Vector3(0.08, 0.03, 0.08))
	m("beam").box(Vector3(0, 3.38, 4.92), Vector3(1.9, 0.76, 0.07), Vector3.ZERO, 0.85, 0)
	for y in [3.74, 3.02]:
		m("wood").box(Vector3(0, y, 4.96), Vector3(1.96, 0.07, 0.05), Vector3.ZERO, 1.0, 0)
	for sx in [-1.0, 1.0]:
		m("wood").box(Vector3(sx * 0.95, 3.38, 4.96), Vector3(0.07, 0.78, 0.05), Vector3.ZERO, 1.0, 1)
		m("iron").box(Vector3(sx * 0.72, 3.74, 4.92), Vector3(0.06, 0.1, 0.1))
	push(Transform3D(Basis.IDENTITY.scaled(Vector3(1.15, 1.15, 1.15)), Vector3(0, 3.38, 4.975)))
	var length := 0.72
	var mid := (length - 0.21) * 0.5
	for ang in [deg_to_rad(32.0), deg_to_rad(148.0)]:
		var dir := Vector3(cos(ang), sin(ang), 0)
		var flip := Basis(Vector3.RIGHT, PI) if ang > PI * 0.5 else Basis.IDENTITY
		push(Transform3D(Basis(Vector3.BACK, ang) * flip, -dir * mid + Vector3(0, -0.03, -0.012)))
		sword("gold", "gold", "brass", length, 0.06)
		pop()
	push(Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0.02)))
	skull("gold", "dark")
	pop()
	pop()


# ---------------------------------------------------------------- флаг

func _flag_white(fx: float, fy: float) -> bool:
	var cx := 0.95
	var cy := 0.38
	var dx := fx - cx
	var dy := fy - cy
	for sx in [-1.0, 1.0]:
		var ex: float = dx - sx * 0.08
		if ex * ex + (dy - 0.01) * (dy - 0.01) < 0.055 * 0.055:
			return false
	if absf(dx) < 0.025 and dy > 0.08 and dy < 0.14:
		return false
	if dx * dx + (dy * 1.05) * (dy * 1.05) < 0.2 * 0.2:
		return true
	if absf(dx) < 0.12 and dy > 0.1 and dy < 0.27:
		return not (dy > 0.2 and absf(fmod(dx + 0.12, 0.06) - 0.03) < 0.008)
	var segs := [[Vector2(0.5, 0.62), Vector2(1.4, 0.98)], [Vector2(0.5, 0.98), Vector2(1.4, 0.62)]]
	var q := Vector2(fx, fy)
	for s in segs:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var t := clampf((q - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		if q.distance_to(a + (b - a) * t) < 0.04:
			return true
		if q.distance_to(a) < 0.06 or q.distance_to(b) < 0.06:
			return true
	return false


func _build_flag() -> void:
	var px := 0.0
	var pz := 4.52
	m("beam").cyl(Vector3(px, 9.2, pz), Vector3(px, 12.4, pz), 0.05, 0.04, 8)
	sphere("gold", Vector3(px, 12.46, pz), 0.08, 8, 4)
	for y in [9.45, 9.85]:
		m("iron").box(Vector3(px, y, pz - 0.08), Vector3(0.14, 0.06, 0.2))
	var cols := 48
	var rows := 26
	var fw := 1.9
	var fh := 1.05
	var grid: Array = []
	for i in rows + 1:
		var v := float(i) / rows
		var row := PackedVector3Array()
		for j in cols + 1:
			var u := float(j) / cols
			row.append(Vector3(px + 0.05 + u * fw, 12.3 - v * fh - 0.14 * u * u, pz + 0.13 * sin(u * 6.0 + v * 1.4) * u))
		grid.append(row)
	var paint := func(i: int, j: int) -> float:
		if j >= cols - 3 and (i * 31 + j * 17) % 5 == 0:
			return -1.0
		var fx := (j + 0.5) / cols * fw
		var fy := (i + 0.5) / rows * fh
		return 0.95 if _flag_white(fx, fy) else 0.09
	m("flag").sheet(grid, paint)
	ring_tube("iron", Vector3(px, 12.24, pz), Vector3.RIGHT, Vector3.BACK, 0.06, 0.01, 8, 4)
	ring_tube("iron", Vector3(px, 11.3, pz), Vector3.RIGHT, Vector3.BACK, 0.06, 0.01, 8, 4)


# ---------------------------------------------------------------- паруса-навесы, гирлянды, сеть, верёвки

func _build_awnings() -> void:
	for c in [-2.75, 2.75]:
		var grid: Array = []
		var nx := 8
		for i in 6:
			var row := PackedVector3Array()
			for j in nx + 1:
				var x: float = c - 1.3 + 2.6 * j / nx
				var t := minf(i, 4) / 4.0
				var z := 3.53 + 1.42 * t
				var y := 3.5 - 0.62 * t - 0.13 * sin(PI * j / nx) * sin(PI * t)
				if i == 5:
					y -= 0.26 if j % 2 == 1 else 0.06
				row.append(Vector3(x, y, z))
			grid.append(row)
		var shades: Array = []
		for k in 60:
			shades.append(rng.randf_range(0.86, 1.0))
		m("canvas").sheet(grid, func(i: int, j: int) -> float: return shades[(i * 9 + j) % 60])
		m("beam").box(Vector3(c, 3.52, 3.56), Vector3(2.7, 0.08, 0.08))
		for sx in [-1.0, 1.0]:
			var px: float = c + sx * 1.25
			m("beam").cyl(Vector3(px, 0.5, 4.98), Vector3(px, 2.97, 4.98), 0.045, 0.04, 7)
			m("iron").box(Vector3(px, 2.9, 4.98), Vector3(0.1, 0.05, 0.1))
			m("rope").tube(PackedVector3Array([Vector3(px, 2.85, 4.98), Vector3(px + sx * 0.25, 0.52, 5.16)]), 0.012, 4)
			_col(Vector3(px, 1.7, 4.98), Vector3(0.1, 2.4, 0.1))


func _build_bunting() -> void:
	var lines := [[Vector3(-4.5, 6.55, 3.95), Vector3(-2.15, 5.22, 5.0)], [Vector3(2.15, 5.22, 5.0), Vector3(4.5, 6.55, 3.95)],
		[Vector3(-2.15, 5.22, 5.0), Vector3(2.15, 5.22, 5.0)]]
	var colors := ["cloth_red", "cloth_black", "canvas"]
	var k := 0
	for l in lines:
		var a: Vector3 = l[0]
		var b: Vector3 = l[1]
		var sag := 0.3 if absf(a.y - b.y) > 0.5 else 0.12
		if absf(a.y - b.y) < 0.5:
			a.y += 0.6
			b.y += 0.6
		var pts := sag_line(a, b, sag, 24)
		m("rope").tube(pts, 0.01, 4)
		var dist := a.distance_to(b)
		var count := int(dist / 0.32)
		for i in count:
			var t := (i + 0.5) / count
			var idx := int(t * 24.0)
			var p := pts[idx].lerp(pts[mini(idx + 1, 24)], t * 24.0 - idx)
			var along := (b - a).normalized()
			var p0 := p - along * 0.1
			var p1 := p + along * 0.1
			var tip := p + Vector3(0, -0.24, 0) + Vector3(0, 0, 0.03 * sin(i * 1.7))
			var mat: String = colors[k % 3]
			m(mat).tri(p0, tip, p1)
			m(mat).tri(p0, p1, tip, 0.8)
			k += 1
	# стойки для гирлянды над балконом
	for sx in [-1.0, 1.0]:
		m("beam").cyl(Vector3(sx * 2.15, 5.2, 5.0), Vector3(sx * 2.15, 5.85, 5.0), 0.03, 0.025, 6)


func _net_point(u: float, v: float) -> Vector3:
	var ytop := 3.72 - 0.22 * sin(PI * u)
	var y := ytop - v * (2.0 + 0.15 * sin(u * 9.0))
	var x := -4.57 - 0.07 * sin(PI * v) * sin(PI * u)
	return Vector3(x, y, 1.6 + 1.7 * u)


func _build_net() -> void:
	for z in [1.6, 3.3]:
		m("beam").cyl(Vector3(-4.5, 3.72, z), Vector3(-4.68, 3.74, z), 0.03, 0.025, 6)
	var n := 11
	for k in range(-n + 1, n):
		var pts := PackedVector3Array()
		var u0 := maxf(0.0, float(k) / n)
		var u1 := minf(1.0, 1.0 + float(k) / n)
		for s in 13:
			var u := lerpf(u0, u1, s / 12.0)
			pts.append(_net_point(u, u - float(k) / n))
		m("net").tube(pts, 0.007, 3)
	for k in range(1, 2 * n):
		var pts := PackedVector3Array()
		var u0 := maxf(0.0, float(k) / n - 1.0)
		var u1 := minf(1.0, float(k) / n)
		for s in 13:
			var u := lerpf(u0, u1, s / 12.0)
			pts.append(_net_point(u, float(k) / n - u))
		m("net").tube(pts, 0.007, 3)
	var top := PackedVector3Array()
	for s in 13:
		top.append(_net_point(s / 12.0, 0.0))
	m("rope").tube(top, 0.014, 5)
	for f in [[0.3, 0.55], [0.72, 0.32], [0.55, 0.85]]:
		var c := _net_point(f[0], f[1]) + Vector3(-0.09, 0, 0)
		sphere("bottle", c, 0.1, 8, 5)
		ring_tube("rope", c, Vector3.FORWARD, Vector3.UP, 0.1, 0.01, 10, 4)


func _build_ropes() -> void:
	rope(Vector3(-4.6, 1.3, 5.12), Vector3(-1.25, 1.3, 5.12), 0.32, 0.024)
	rope(Vector3(1.25, 1.3, 5.12), Vector3(4.6, 1.3, 5.12), 0.32, 0.024)
	for x in [-4.6, -1.25, 1.25, 4.6]:
		ring_tube("rope", Vector3(x, 1.3, 5.12), Vector3.RIGHT, Vector3.BACK, 0.085, 0.022, 10, 5)
	# канат, свисающий с угла второго этажа
	rope(Vector3(4.6, 6.55, 3.9), Vector3(4.75, 4.0, 4.4), 0.1, 0.022)


# ---------------------------------------------------------------- фонари

func _build_lantern_mounts() -> void:
	for sx in [-1.0, 1.0]:
		var x: float = sx * 1.32
		m("iron").strut(Vector3(x, 3.0, 3.5), Vector3(x, 3.0, 3.9), 0.035)
		m("iron").strut(Vector3(x, 2.7, 3.5), Vector3(x, 2.98, 3.8), 0.025)
		m("iron").box(Vector3(x, 2.85, 3.52), Vector3(0.08, 0.4, 0.03))
		chain(Vector3(sx * 2.05, 4.03, 4.95), Vector3(sx * 2.05, 3.8, 4.95), 0.06)
	for p in [Vector3(-1.2, 3.76, 0.6), Vector3(1.2, 3.76, -0.8)]:
		chain(p, p + Vector3(0, -0.46, 0), 0.07)


func _build_lanterns(parent: Node3D) -> void:
	var lm := _shared("lantern", mesh_lantern)
	var spots := [
		["Lantern_DoorL", Vector3(-1.32, 2.97, 3.88), 1.3, 4.5, false],
		["Lantern_DoorR", Vector3(1.32, 2.97, 3.88), 1.3, 4.5, false],
		["Lantern_BalconyL", Vector3(-2.05, 3.79, 4.95), 1.1, 4.0, false],
		["Lantern_BalconyR", Vector3(2.05, 3.79, 4.95), 1.1, 4.0, false],
		["Lantern_HallA", Vector3(-1.2, 3.29, 0.6), 1.6, 6.5, true],
		["Lantern_HallB", Vector3(1.2, 3.29, -0.8), 1.6, 6.5, true],
		["Lantern_Counter", Vector3(3.7, 1.62 + 0.465, 2.45), 0.9, 3.5, false],
	]
	for s in spots:
		var pos: Vector3 = s[1]
		var node := _inst(parent, s[0], lm, Transform3D(Basis.IDENTITY, pos))
		_add_light(node, Vector3(0, -0.28, 0), Color(1.0, 0.64, 0.3), s[2], s[3], s[4])


func _add_light(parent: Node3D, pos: Vector3, color: Color, energy: float, light_range: float, shadow: bool) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = "Light"
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.omni_attenuation = 1.2
	l.shadow_enabled = shadow
	l.add_to_group("auction_house_lights", true)
	parent.add_child(l)
	_lights.append(l)
	return l


# ---------------------------------------------------------------- предметы снаружи

func _build_props(parent: Node3D) -> void:
	var barrel := _shared("barrel", mesh_barrel)
	var crate := _shared("crate", func() -> ArrayMesh: return mesh_crate(Vector3(0.8, 0.8, 0.8), "crate"))
	var crate_s := _shared("crate_small", func() -> ArrayMesh: return mesh_crate(Vector3(0.6, 0.55, 0.6), "crate_small"))
	var crate_l := _shared("crate_long", func() -> ArrayMesh: return mesh_crate(Vector3(1.2, 0.6, 0.65), "crate_long"))
	var chest_closed := _shared("chest_closed", func() -> ArrayMesh: return mesh_chest(false, false, false, "chest_closed"))
	var chest_open := _shared("chest_open_gold", func() -> ArrayMesh: return mesh_chest(true, false, true, "chest_open_gold"))
	var coil := _shared("rope_coil", mesh_rope_coil)

	_inst(parent, "Barrel_01", barrel, T(Vector3(-4.2, 0.5, 3.95), 0.3))
	_inst(parent, "Barrel_02", barrel, T(Vector3(-3.45, 0.5, 4.0), 1.1))
	_inst(parent, "Barrel_03", barrel, T(Vector3(-5.45, 0.0, 3.1), 2.0))
	_inst(parent, "Barrel_04_Lying", barrel, Transform3D(Basis(Vector3.UP, 0.25) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(-5.45, 0.375, 1.4)))
	_col(Vector3(-4.2, 1.0, 3.95), Vector3(0.7, 1.0, 0.7))
	_col(Vector3(-3.45, 1.0, 4.0), Vector3(0.7, 1.0, 0.7))
	_col(Vector3(-5.45, 0.5, 3.1), Vector3(0.7, 1.0, 0.7))
	_col(Vector3(-5.45, 0.375, 1.9), Vector3(0.75, 0.75, 1.0))

	_inst(parent, "Crate_01", crate, T(Vector3(4.15, 0.5, 3.95), 0.1))
	_inst(parent, "Crate_02_Small", crate_s, T(Vector3(4.1, 1.3, 3.95), -0.35))
	_inst(parent, "Crate_03_Long", crate_l, T(Vector3(5.45, 0.0, 2.2), 1.75))
	_inst(parent, "Crate_04", crate, T(Vector3(5.5, 0.0, 0.9), -0.2))
	_inst(parent, "Crate_05_Small", crate_s, T(Vector3(5.45, 0.6, 2.15), 1.4))
	_col(Vector3(4.15, 0.9, 3.95), Vector3(0.8, 0.8, 0.8))
	_col(Vector3(5.45, 0.3, 2.2), Vector3(0.65, 0.6, 1.2))
	_col(Vector3(5.5, 0.4, 0.9), Vector3(0.8, 0.8, 0.8))

	_inst(parent, "Chest_Closed", chest_closed, T(Vector3(-2.25, 0.5, 4.35), 0.18))
	_inst(parent, "Chest_OpenGold", chest_open, T(Vector3(2.25, 0.5, 4.35), -0.18))
	_col(Vector3(-2.25, 0.75, 4.35), Vector3(0.9, 0.5, 0.55))
	_col(Vector3(2.25, 0.75, 4.35), Vector3(0.9, 0.5, 0.55))
	_inst(parent, "RopeCoil_Porch", coil, T(Vector3(-3.2, 0.5, 4.72), 0.6))
	_inst(parent, "RopeCoil_Balcony", coil, T(Vector3(1.35, 4.15, 4.45), 2.2, 0.85))

	begin()
	for i in 22:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.1, 0.75)
		coin(Vector3(2.25 + cos(a) * d * 1.2, 0.505, 4.55 + sin(a) * d * 0.45 + 0.1), rng.randf_range(0.0, 0.15), rng.randf() * TAU)
	coin_pile(Vector3(1.55, 0.5, 4.55), 0.16, 0.1)
	coin_stack(Vector3(2.9, 0.5, 4.75), 7)
	coin_stack(Vector3(3.0, 0.5, 4.62), 4)
	gem("gem_red", Vector3(1.75, 0.5, 4.8), 0.04)
	gem("gem_green", Vector3(2.7, 0.5, 4.9), 0.035)
	meshes["coins_porch"] = finish("coins_porch")
	_inst(parent, "Coins_Porch", meshes["coins_porch"], Transform3D.IDENTITY)


# ---------------------------------------------------------------- интерьер

func _build_interior(parent: Node3D) -> void:
	_module(parent, "AuctionPlatform", _build_platform)
	_module(parent, "AuctionCounter", _build_counter)
	_module(parent, "Curtains", _build_curtains)

	var table := _shared("display_table", mesh_table)
	_inst(parent, "DisplayTable_Treasure", table, T(Vector3(-2.6, 0.525, 0.9), 0.08))
	_inst(parent, "DisplayTable_Weapons", table, T(Vector3(2.6, 0.525, 0.15), -0.06))
	_col(Vector3(-2.6, 0.95, 0.9), Vector3(1.6, 0.85, 0.9))
	_col(Vector3(2.6, 0.95, 0.15), Vector3(1.6, 0.85, 0.9))
	_module(parent, "Treasures_Table", _build_treasures)
	_module(parent, "Weapons_Table", _build_weapons)

	_inst(parent, "Pedestal_Orb", _shared("pedestal_orb", func() -> ArrayMesh: return mesh_pedestal("orb")), T(Vector3(-3.6, 0.525, -0.85)))
	_inst(parent, "Pedestal_Idol", _shared("pedestal_idol", func() -> ArrayMesh: return mesh_pedestal("idol")), T(Vector3(3.6, 0.525, -0.85), -0.5))
	_col(Vector3(-3.6, 1.0, -0.85), Vector3(0.5, 1.0, 0.5))
	_col(Vector3(3.6, 1.0, -0.85), Vector3(0.5, 1.0, 0.5))
	var orb_holder := parent.get_node("Pedestal_Orb") as Node3D
	_add_light(orb_holder, Vector3(0, 1.17, 0), Color(0.35, 0.9, 1.0), 1.2, 2.6, false)

	_inst(parent, "Shelf_Left", _shared("shelf_a", func() -> ArrayMesh: return mesh_shelf(7, "shelf_a")), T(Vector3(-4.08, 0.525, 2.0), PI * 0.5))
	_inst(parent, "Shelf_Right", _shared("shelf_b", func() -> ArrayMesh: return mesh_shelf(19, "shelf_b")), T(Vector3(4.08, 0.525, -2.1), -PI * 0.5))
	_col(Vector3(-4.08, 1.7, 2.0), Vector3(0.4, 2.4, 2.0))
	_col(Vector3(4.08, 1.7, -2.1), Vector3(0.4, 2.4, 2.0))

	var grand := _shared("chest_grand", func() -> ArrayMesh: return mesh_chest(true, true, true, "chest_grand"))
	var big := _inst(parent, "GrandTreasureChest", grand, T(Vector3(-2.2, 0.95, -2.3), 0.15, 1.4))
	_add_light(big, Vector3(0, 0.75, 0.1), Color(1.0, 0.78, 0.35), 0.7, 2.0, false)
	_col(Vector3(-2.2, 1.25, -2.3), Vector3(1.3, 0.6, 0.8))


func _build_platform() -> void:
	mw("floor").box(Vector3(0, 0.74, -2.4), Vector3(6.6, 0.42, 1.8), Vector3.ZERO, 1.0, 0)
	_col(Vector3(0, 0.74, -2.4), Vector3(6.6, 0.42, 1.8))
	m("beam").box(Vector3(0, 0.92, -1.48), Vector3(6.7, 0.08, 0.08))
	for i in 7:
		m("beam").box(Vector3(-3.25 + 6.5 * i / 6.0, 0.72, -1.49), Vector3(0.12, 0.42, 0.06))
	mw("floor").box(Vector3(0, 0.63, -1.32), Vector3(1.6, 0.2, 0.36), Vector3.ZERO, 1.0, 0)
	_col(Vector3(0, 0.63, -1.32), Vector3(1.6, 0.2, 0.36))
	# кафедра аукциониста с молотком
	m("wood").box(Vector3(0, 1.45, -2.2), Vector3(0.62, 1.0, 0.42))
	m("beam").box(Vector3(0, 0.98, -2.2), Vector3(0.72, 0.06, 0.5))
	m("wood").box(Vector3(0, 1.98, -2.16), Vector3(0.74, 0.05, 0.52), Vector3(0.28, 0, 0))
	m("gold").cyl(Vector3(0, 1.48, -1.99), Vector3(0, 1.48, -1.975), 0.13, 0.13, 10)
	m("dark").cyl(Vector3(0, 1.48, -1.975), Vector3(0, 1.48, -1.97), 0.08, 0.08, 10, false)
	m("wood").cyl(Vector3(0.15, 2.05, -2.12), Vector3(0.15, 2.07, -2.12), 0.06, 0.06, 8)
	m("wood").cyl(Vector3(-0.12, 2.06, -2.18), Vector3(0.1, 2.04, -2.08), 0.012, 0.014, 6)
	m("wood_red").cyl(Vector3(-0.15, 2.07, -2.26), Vector3(-0.1, 2.06, -2.1), 0.038, 0.038, 8)
	_col(Vector3(0, 1.45, -2.2), Vector3(0.7, 1.0, 0.5))
	# золото на правой стороне помоста
	coin_pile(Vector3(2.1, 0.95, -2.6), 0.32, 0.22)
	coin_pile(Vector3(2.6, 0.95, -2.2), 0.2, 0.12)
	gem("gem_blue", Vector3(2.05, 1.13, -2.55), 0.05)
	gem("gem_red", Vector3(2.5, 0.95, -1.9), 0.045)
	draw_gold_bars(Vector3(1.4, 0.95, -2.75), 0.3)
	push(Transform3D(Basis(Vector3.UP, -0.4).scaled(Vector3(0.6, 0.6, 0.6)), Vector3(2.9, 0.95, -2.75)))
	draw_chest(false, true, false)
	pop()
	# скрещённые сабли на задней стене
	for ang in [deg_to_rad(55.0), deg_to_rad(125.0)]:
		var dir := Vector3(cos(ang), sin(ang), 0)
		var flip := Basis(Vector3.RIGHT, PI) if ang > PI * 0.5 else Basis.IDENTITY
		push(Transform3D(Basis(Vector3.BACK, ang) * flip, Vector3(0, 2.75, -3.24) - dir * 0.3))
		sword("steel", "brass", "leather", 0.8)
		pop()
	m("wood_red").cyl(Vector3(0, 2.68, -3.3), Vector3(0, 2.68, -3.25), 0.2, 0.2, 10)
	m("gold").cyl(Vector3(0, 2.68, -3.25), Vector3(0, 2.68, -3.23), 0.07, 0.07, 10)


func _build_counter() -> void:
	var cx := 2.8
	var cz := 2.35
	mw("planks").box(Vector3(cx, 1.05, cz - 0.28), Vector3(2.6, 1.0, 0.06), Vector3.ZERO, 1.0, 0)
	m("wood").box(Vector3(cx, 1.05, cz + 0.05), Vector3(2.5, 1.0, 0.55))
	m("beam").box(Vector3(cx, 1.585, cz), Vector3(2.8, 0.07, 0.72))
	m("beam").box(Vector3(cx, 0.58, cz - 0.27), Vector3(2.7, 0.1, 0.1))
	for sx in [-1.0, 0.0, 1.0]:
		m("beam").box(Vector3(cx + sx * 1.25, 1.05, cz - 0.32), Vector3(0.1, 1.0, 0.06))
	for sx in [-0.62, 0.62]:
		m("gold").cyl(Vector3(cx + sx, 1.1, cz - 0.32), Vector3(cx + sx, 1.1, cz - 0.34), 0.1, 0.1, 10)
	_col(Vector3(cx, 1.05, cz), Vector3(2.8, 1.1, 0.72))
	var top := 1.62
	# весы для золота
	var sp := Vector3(2.15, top, cz)
	m("brass").cyl(sp, sp + Vector3(0, 0.03, 0), 0.08, 0.07, 8)
	m("brass").cyl(sp + Vector3(0, 0.03, 0), sp + Vector3(0, 0.42, 0), 0.012, 0.012, 6)
	m("brass").box(sp + Vector3(0, 0.42, 0), Vector3(0.44, 0.018, 0.018))
	for sx in [-1.0, 1.0]:
		var pan := sp + Vector3(sx * 0.21, 0.16, 0)
		m("brass").loft([rg(pan.y, 0.015, -1, pan.x, pan.z), rg(pan.y + 0.03, 0.075, -1, pan.x, pan.z)], 8, {"two_sided": true})
		for k in 3:
			var a := TAU * k / 3.0
			m("brass").cyl(pan + Vector3(cos(a) * 0.07, 0.03, sin(a) * 0.07), sp + Vector3(sx * 0.21, 0.42, 0), 0.003, 0.003, 3, false)
	coin_stack(sp + Vector3(-0.21, 0.19, 0), 3)
	# книга учёта лотов
	m("leather").box(Vector3(2.85, top + 0.025, cz - 0.05), Vector3(0.36, 0.05, 0.26), Vector3(0, 0.2, 0))
	m("parchment").box(Vector3(2.85, top + 0.03, cz - 0.05), Vector3(0.34, 0.05, 0.27), Vector3(0, 0.2, 0))
	coin_stack(Vector3(3.2, top, cz + 0.1), 8)
	coin_stack(Vector3(3.28, top, cz - 0.04), 5)
	coin_stack(Vector3(3.15, top, cz - 0.12), 3)


func _build_curtains() -> void:
	m("brass").cyl(Vector3(-3.5, 3.72, -3.18), Vector3(3.5, 3.72, -3.18), 0.025, 0.025, 6)
	for side in [-1.0, 1.0]:
		var outer: float = side * 3.3
		var inner: float = side * 1.3
		var grid: Array = []
		for i in 8:
			var y := 3.7 - (3.7 - 0.97) * i / 7.0
			var pinch := exp(-pow((y - 1.75) / 0.45, 2.0))
			var row := PackedVector3Array()
			for j in 17:
				var t := j / 16.0
				var x := outer + (inner - outer) * t * (1.0 - 0.55 * pinch * (0.6 + 0.4 * t))
				var z := -3.18 + 0.06 + 0.06 * sin(j * PI * 0.5)
				if side > 0:
					row.insert(0, Vector3(x, y, z))
				else:
					row.append(Vector3(x, y, z))
			grid.append(row)
		m("cloth_red").sheet(grid)
		ring_tube("gold", Vector3(outer + (inner - outer) * 0.25, 1.75, -3.1), Vector3.RIGHT, Vector3.BACK, 0.09, 0.015, 10, 4)


func _build_treasures() -> void:
	var c := Vector3(-2.6, 0.525 + 0.85, 0.9)
	push(Transform3D(Basis(Vector3.UP, 0.08), c))
	m("cloth_red").box(Vector3(0, 0.006, 0), Vector3(1.3, 0.012, 0.55))
	draw_gold_bars(Vector3(-0.45, 0.012, -0.05), 0.2)
	draw_goblet(Vector3(-0.05, 0.012, 0.12))
	draw_goblet(Vector3(0.12, 0.012, -0.12))
	draw_crown(Vector3(0.42, 0.012, 0.02))
	draw_necklace(Vector3(-0.1, 0.02, -0.18), 0.09)
	coin_stack(Vector3(-0.68, 0.0, 0.3), 6)
	coin_stack(Vector3(-0.6, 0.0, 0.34), 3)
	draw_compass(Vector3(0.6, 0.0, 0.3))
	draw_hourglass(Vector3(0.66, 0.0, -0.26))
	gem("gem_green", Vector3(0.25, 0.012, 0.25), 0.04)
	pop()


func _build_weapons() -> void:
	var c := Vector3(2.6, 0.525 + 0.85, 0.15)
	push(Transform3D(Basis(Vector3.UP, -0.06), c))
	m("cloth_black").box(Vector3(0, 0.006, 0), Vector3(1.35, 0.012, 0.6))
	draw_blade_flat(Vector3(-0.42, 0.012, -0.16), 0.05, 0.78)
	draw_blade_flat(Vector3(-0.38, 0.012, 0.08), -0.08, 0.72, "steel", "gold")
	draw_pistol(Vector3(0.2, 0.012, 0.2), 0.4)
	draw_blade_flat(Vector3(0.35, 0.012, -0.12), 2.6, 0.3)
	draw_spyglass(Vector3(-0.05, 0.045, 0.27), 0.1)
	pop()


# ---------------------------------------------------------------- сохранение и экспорт

func _save_res(res: Resource, path: String) -> Error:
	var err := ResourceSaver.save(res, path)
	if err == OK:
		res.take_over_path(path)
	return err


func save_all(root: Node3D, dir: String) -> Error:
	for sub in ["textures", "materials", "meshes"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir + sub))
	for k in textures:
		var err := _save_res(textures[k], dir + "textures/%s.res" % k)
		if err != OK:
			return err
	for k in mats:
		var err := _save_res(mats[k], dir + "materials/%s.tres" % k)
		if err != OK:
			return err
	for k in meshes:
		var err := _save_res(meshes[k], dir + "meshes/%s.res" % k)
		if err != OK:
			return err
	_set_owner(root, root)
	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err != OK:
		return err
	return ResourceSaver.save(ps, dir + "PirateAuctionHouse.tscn")


func _set_owner(n: Node, owner_node: Node) -> void:
	for c in n.get_children():
		c.owner = owner_node
		_set_owner(c, owner_node)


## Экспорт только здания (без коллизий) в .glb.
func export_glb(path: String) -> Error:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_scene(_building, state)
	if err != OK:
		return err
	return doc.write_to_filesystem(state, path)

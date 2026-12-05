extends RefCounted
## Основа сборщика: накопители по материалам для текущей детали, стек преобразований,
## общие мелкие формы (сфера, цепь, верёвка, камень, монета, череп, сабля).

const BMesh := preload("res://Buildings/PirateAuctionHouse/tools/bmesh.gd")

var mats: Dictionary = {}
var xf := Transform3D.IDENTITY
var rng := RandomNumberGenerator.new()
var _acc: Dictionary = {}
var _order: Array[String] = []
var _stack: Array[Transform3D] = []
var _seed := 100


func begin() -> void:
	_acc = {}
	_order = []
	_stack = []
	xf = Transform3D.IDENTITY


## Накопитель материала name (UV в локальных координатах детали).
func m(name: String) -> BMesh:
	if not _acc.has(name):
		_seed += 1
		_acc[name] = BMesh.new(_seed)
		_order.append(name)
	var b: BMesh = _acc[name]
	b.xf = xf
	b.world_uv = false
	return b


## То же, но UV по координатам всей модели — доски соседних кусков стены совпадают.
func mw(name: String) -> BMesh:
	var b := m(name)
	b.world_uv = true
	return b


func finish(mesh_name: String) -> ArrayMesh:
	var mesh: ArrayMesh = null
	for name in _order:
		var b: BMesh = _acc[name]
		if b.is_empty():
			continue
		if not mats.has(name):
			push_error("Нет материала: " + name)
			continue
		mesh = b.commit_to(mats[name], mesh)
	begin()
	if mesh != null:
		mesh.resource_name = mesh_name
	return mesh


func push(t: Transform3D) -> void:
	_stack.append(xf)
	xf = xf * t


func pop() -> void:
	xf = _stack.pop_back()


static func T(pos: Vector3, yaw: float = 0.0, s: float = 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s)), pos)


# ---------------------------------------------------------------- общие формы

## Кольцо лофта: высота, радиусы по X и Z, смещение центра.
static func rg(y: float, rx: float, rz: float = -1.0, ox: float = 0.0, oz: float = 0.0) -> Array:
	return BMesh.ring(y, rx, rz, ox, oz)


func sphere(mat: String, c: Vector3, r: float, sides: int = 8, bands: int = 5, sy: float = 1.0) -> void:
	var rings: Array = []
	for i in bands + 1:
		var a := PI * float(i) / bands - PI * 0.5
		rings.append(BMesh.ring(c.y + sin(a) * r * sy, cos(a) * r, -1.0, c.x, c.z))
	m(mat).loft(rings, sides)


## Провисающая линия между a и b (верёвка, гирлянда).
static func sag_line(a: Vector3, b: Vector3, sag: float, n: int = 10) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in n + 1:
		var t := float(i) / n
		var p := a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		pts.append(p)
	return pts


func rope(a: Vector3, b: Vector3, sag: float, r: float = 0.02, mat: String = "rope") -> void:
	m(mat).tube(sag_line(a, b, sag, 12), r, 6)


## Кольцо-тор в плоскости, заданной осями ax и ay.
func ring_tube(mat: String, c: Vector3, ax: Vector3, ay: Vector3, radius: float, thick: float, n: int = 10, sides: int = 5) -> void:
	var pts := PackedVector3Array()
	for i in n:
		var a := TAU * i / n
		pts.append(c + ax * cos(a) * radius + ay * sin(a) * radius)
	m(mat).tube(pts, thick, sides, true)


func chain(a: Vector3, b: Vector3, link: float = 0.07) -> void:
	var d := b - a
	var dist := d.length()
	var dir := d / dist
	var side := Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.FORWARD
	var side2 := dir.cross(side).normalized()
	var count := maxi(1, int(dist / (link * 0.8)))
	for i in count:
		var c := a + dir * (dist * (i + 0.5) / count)
		var other := side if i % 2 == 0 else side2
		var pts := PackedVector3Array()
		for k in 8:
			var t := TAU * k / 8
			pts.append(c + dir * cos(t) * link * 0.55 + other * sin(t) * link * 0.3)
		m("iron").tube(pts, 0.008, 4, true)


func coin(p: Vector3, tilt: float = 0.0, yaw: float = 0.0) -> void:
	var up := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt) * Vector3.UP
	m("gold").cyl(p, p + up * 0.01, 0.036, 0.036, 8)


func coin_stack(p: Vector3, count: int) -> void:
	for i in count:
		var o := Vector3(rng.randf_range(-0.005, 0.005), 0.011 * i, rng.randf_range(-0.005, 0.005))
		m("gold").cyl(p + o, p + o + Vector3(0, 0.011, 0), 0.036, 0.036, 8)


func coin_pile(p: Vector3, r: float, h: float) -> void:
	m("gold").loft([BMesh.ring(p.y, r, -1, p.x, p.z), BMesh.ring(p.y + h * 0.45, r * 0.7, -1, p.x, p.z),
		BMesh.ring(p.y + h * 0.85, r * 0.3, -1, p.x, p.z), BMesh.ring(p.y + h, 0.0, -1, p.x, p.z)], 9)
	for i in int(r * 60):
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * r
		var y := h * (1.0 - d / r) * 0.95
		coin(p + Vector3(cos(a) * d, y, sin(a) * d), rng.randf_range(0.1, 0.6), rng.randf() * TAU)


func gem(mat: String, p: Vector3, s: float) -> void:
	m(mat).loft([BMesh.ring(p.y, 0.0, -1, p.x, p.z), BMesh.ring(p.y + s * 0.6, s, -1, p.x, p.z),
		BMesh.ring(p.y + s * 0.95, s * 0.55, -1, p.x, p.z)], 6, {"cap_top": true})


## Череп, смотрит на +Z, центр — середина черепной коробки. Высота ~0.36.
func skull(mat: String, socket_mat: String) -> void:
	m(mat).loft([BMesh.ring(-0.07, 0.095, 0.085), BMesh.ring(-0.01, 0.125, 0.11), BMesh.ring(0.07, 0.13, 0.115),
		BMesh.ring(0.13, 0.11, 0.1), BMesh.ring(0.175, 0.065, 0.06), BMesh.ring(0.195, 0.0, 0.0)], 10, {"cap_bottom": true})
	m(mat).box(Vector3(0, -0.06, 0.05), Vector3(0.17, 0.08, 0.12))
	m(mat).box(Vector3(0, -0.13, 0.045), Vector3(0.13, 0.05, 0.1))
	for i in 4:
		m(socket_mat).box(Vector3(-0.045 + 0.03 * i, -0.112, 0.097), Vector3(0.008, 0.035, 0.008))
	for sx in [-1.0, 1.0]:
		m(socket_mat).cyl(Vector3(0.048 * sx, 0.02, 0.07), Vector3(0.05 * sx, 0.02, 0.124), 0.034, 0.037, 7)
	m(socket_mat).tri(Vector3(0, -0.02, 0.122), Vector3(-0.018, -0.06, 0.112), Vector3(0.018, -0.06, 0.112))


## Сабля вдоль +X: рукоять в начале координат, клинок до length. Плоскость клинка — XY.
func sword(blade: String, hilt: String, grip: String, length: float, curve: float = 0.12) -> void:
	var segs := 4
	var prev := Vector3(0.02, 0, 0)
	for i in segs:
		var t1 := float(i + 1) / segs
		var x1 := 0.02 + (length - 0.12) * t1
		var p1 := Vector3(x1, curve * t1 * t1, 0)
		var w := lerpf(0.055, 0.04, t1)
		m(blade).strut(prev, p1, 0.012, w)
		prev = p1
	var tip := Vector3(length, curve * 1.15, 0)
	for z in [0.006, -0.006]:
		var a := prev + Vector3(0, 0.022, z)
		var b := prev + Vector3(0, -0.022, z)
		if z > 0:
			m(blade).tri(b, tip, a)
		else:
			m(blade).tri(b, a, tip)
	m(blade).quad(prev + Vector3(0, 0.022, 0.006), tip, tip, prev + Vector3(0, 0.022, -0.006))
	m(hilt).box(Vector3(0, 0, 0), Vector3(0.03, 0.17, 0.035))
	m(grip).cyl(Vector3(-0.16, 0, 0), Vector3(0, 0, 0), 0.017, 0.019, 6)
	sphere(hilt, Vector3(-0.175, 0, 0), 0.028, 6, 3)
	var bow := PackedVector3Array()
	for i in 7:
		var t := float(i) / 6.0
		bow.append(Vector3(lerpf(-0.17, 0.0, t), -0.035 - sin(t * PI) * 0.045 - t * 0.04, 0))
	m(hilt).tube(bow, 0.008, 4)

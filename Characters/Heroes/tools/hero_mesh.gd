extends RefCounted
## Сглаженная геометрия для героев. Накапливает вершины по материалам (одна поверхность на материал).
## Все примитивы принимают треугольники «против часовой стрелки, если смотреть снаружи»;
## при записи порядок разворачивается под соглашение Godot.
## Вершины внутри одной сетки (loft/tube/ellipsoid) общие — нормали получаются гладкими.

var surfaces := {}
var mat := "skin"
var xf := Transform3D.IDENTITY
var _stack: Array[Transform3D] = []
var color := Color.WHITE


func push(t: Transform3D) -> void:
	_stack.append(xf)
	xf = xf * t


func pop() -> void:
	xf = _stack.pop_back()


func _s() -> Dictionary:
	if not surfaces.has(mat):
		surfaces[mat] = {"v": PackedVector3Array(), "i": PackedInt32Array(), "c": PackedColorArray(), "flat": PackedByteArray()}
	return surfaces[mat]


func _flip() -> bool:
	return xf.basis.determinant() < 0.0


## Добавить вершину, вернуть её индекс.
func vtx(p: Vector3, c: Color = color) -> int:
	var s := _s()
	s["v"].append(xf * p)
	s["c"].append(c)
	return s["v"].size() - 1


func tri_i(a: int, b: int, c: int) -> void:
	var s := _s()
	if _flip():
		s["i"].append_array([a, b, c])
	else:
		s["i"].append_array([a, c, b])


## Плоский треугольник со своими вершинами.
func tri(a: Vector3, b: Vector3, c: Vector3) -> void:
	tri_i(vtx(a), vtx(b), vtx(c))


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var ia := vtx(a)
	var ib := vtx(b)
	var ic := vtx(c)
	var id := vtx(d)
	tri_i(ia, ib, ic)
	tri_i(ia, ic, id)


## Сетка точек: rows — массив PackedVector3Array одинаковой длины.
## closed — ряды замкнуты в кольцо. Ряды идут «вверх», точки в ряду — по часовой, если смотреть сверху
## (против часовой, если смотреть снаружи на поверхность вдоль увеличения индекса).
func grid(rows: Array, closed: bool, colors: Array = []) -> void:
	if rows.size() < 2:
		return
	var n: int = (rows[0] as PackedVector3Array).size()
	var base: Array = []
	for i in rows.size():
		var r: PackedVector3Array = rows[i]
		var start := -1
		for j in n:
			var c := color
			if colors.size() > i:
				var cc = colors[i]
				c = cc[j] if cc is PackedColorArray else cc
			var k := vtx(r[j], c)
			if start < 0:
				start = k
		base.append(start)
	var cols := n if closed else n - 1
	for i in rows.size() - 1:
		for j in cols:
			var j2 := (j + 1) % n
			var a: int = base[i] + j
			var b: int = base[i] + j2
			var c2: int = base[i + 1] + j2
			var d: int = base[i + 1] + j
			tri_i(a, b, c2)
			tri_i(a, c2, d)


## Кольцо: [y, rx, rz, ox, oz, sq] — sq (необязательно) — «квадратность» (2 = эллипс, 4+ = скруглённый прямоугольник).
static func ring(y: float, rx: float, rz: float, ox: float = 0.0, oz: float = 0.0, sq: float = 2.0) -> Array:
	return [y, rx, rz, ox, oz, sq]


static func se(v: float, n: float) -> float:
	if n == 2.0:
		return v
	return signf(v) * pow(absf(v), 2.0 / n)


static func ring_point(r: Array, th: float) -> Vector3:
	var sq: float = r[5] if r.size() > 5 else 2.0
	return Vector3(float(r[3]) + float(r[1]) * se(sin(th), sq), float(r[0]), float(r[4]) + float(r[2]) * se(cos(th), sq))


## Лофт вдоль оси Y. Опции: sides, arc ([от, до] — открытая поверхность), cap_top, cap_bottom,
## deform (Callable(p: Vector3, th: float, i: int) -> Vector3), back (растяжение задней половины, как множитель rz).
func loft(rings: Array, sides: int, o: Dictionary = {}) -> void:
	var arc: Array = o.get("arc", [])
	var deform: Callable = o.get("deform", Callable())
	var back: float = o.get("back", 1.0)
	var closed := arc.is_empty()
	var cnt := sides if closed else sides + 1
	var rows: Array = []
	for i in rings.size():
		var r: Array = rings[i]
		var row := PackedVector3Array()
		for j in cnt:
			var th: float = (TAU * j / sides) if closed else lerpf(arc[0], arc[1], float(j) / sides)
			var p := ring_point(r, th)
			if back != 1.0 and cos(th) < 0.0:
				p.z = float(r[4]) + (p.z - float(r[4])) * back
			if deform.is_valid():
				p = deform.call(p, th, i)
			row.append(p)
		rows.append(row)
	grid(rows, closed)
	if closed:
		if o.get("cap_bottom", false):
			_cap(rows[0], true)
		if o.get("cap_top", false):
			_cap(rows[rows.size() - 1], false)


func _cap(row: PackedVector3Array, bottom: bool) -> void:
	var c := Vector3.ZERO
	for p in row:
		c += p
	c /= row.size()
	var ic := vtx(c)
	var idx: Array[int] = []
	for p in row:
		idx.append(vtx(p))
	for j in row.size():
		var j2 := (j + 1) % row.size()
		if bottom:
			tri_i(ic, idx[j2], idx[j])
		else:
			tri_i(ic, idx[j], idx[j2])


## Трубка вдоль ломаной. radii — радиусы в точках; flat — отношение толщины к ширине (1 = круг);
## up — направление «ширины» сечения; tw — дополнительный поворот сечения по длине (рад, массив или 0).
func tube(pts: PackedVector3Array, radii: PackedFloat32Array, sides: int = 8, o: Dictionary = {}) -> void:
	if pts.size() < 2:
		return
	var flat: float = o.get("flat", 1.0)
	var up: Vector3 = o.get("up", Vector3.ZERO)
	var caps: bool = o.get("caps", true)
	var rows: Array = []
	var prev_n := Vector3.ZERO
	for i in pts.size():
		var t: Vector3
		if i == 0:
			t = pts[1] - pts[0]
		elif i == pts.size() - 1:
			t = pts[i] - pts[i - 1]
		else:
			t = pts[i + 1] - pts[i - 1]
		t = t.normalized()
		var nrm: Vector3
		if i == 0:
			var hint := up if up != Vector3.ZERO else (Vector3.UP if absf(t.y) < 0.9 else Vector3.FORWARD)
			nrm = (hint - t * hint.dot(t)).normalized()
			if up == Vector3.ZERO:
				nrm = t.cross(nrm).normalized()
		else:
			nrm = (prev_n - t * prev_n.dot(t)).normalized()
		prev_n = nrm
		var bin := t.cross(nrm).normalized()
		var row := PackedVector3Array()
		var r := radii[mini(i, radii.size() - 1)]
		for j in sides:
			var th := TAU * j / sides
			row.append(pts[i] + nrm * cos(th) * r + bin * sin(th) * r * flat)
		rows.append(row)
	# Порядок обхода: проверяем, смотрит ли первая грань наружу.
	var r0: PackedVector3Array = rows[0]
	var r1: PackedVector3Array = rows[1]
	var fn := (r0[1] - r0[0]).cross(r1[0] - r0[0])
	var out := (r0[0] + r0[1]) * 0.5 - pts[0]
	if fn.dot(out) < 0.0:
		for i in rows.size():
			var rr: PackedVector3Array = rows[i]
			rr.reverse()
			rows[i] = rr
	grid(rows, true)
	if caps:
		_flat_end(rows[0], pts[0] - pts[1])
		_flat_end(rows[rows.size() - 1], pts[pts.size() - 1] - pts[pts.size() - 2])


## Плоская крышка кольца, нормаль смотрит в сторону out.
func _flat_end(row: PackedVector3Array, out: Vector3) -> void:
	var c := Vector3.ZERO
	for p in row:
		c += p
	c /= row.size()
	var ic := vtx(c)
	var idx: Array[int] = []
	for p in row:
		idx.append(vtx(p))
	var fn := (row[0] - c).cross(row[1] - c)
	var rev := fn.dot(out) < 0.0
	for j in row.size():
		var j2 := (j + 1) % row.size()
		if rev:
			tri_i(ic, idx[j2], idx[j])
		else:
			tri_i(ic, idx[j], idx[j2])


## Трубка с крышками, направленными наружу (обёртка над tube, вычисляющая направления крышек).
func limb(pts: PackedVector3Array, radii: PackedFloat32Array, sides: int = 10, o: Dictionary = {}) -> void:
	var caps: bool = o.get("caps", true)
	var oo := o.duplicate()
	oo["caps"] = false
	tube(pts, radii, sides, oo)
	if caps:
		_round_end(pts[0], (pts[0] - pts[1]).normalized(), radii[0], sides, o)
		_round_end(pts[pts.size() - 1], (pts[pts.size() - 1] - pts[pts.size() - 2]).normalized(),
			radii[radii.size() - 1], sides, o)


## Полусфера-заглушка на конце трубки.
func _round_end(p: Vector3, dir: Vector3, r: float, sides: int, o: Dictionary) -> void:
	if r < 0.0005:
		return
	var flat: float = o.get("flat", 1.0)
	var depth: float = o.get("end_depth", 0.6)
	var b := Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.FORWARD)
	# looking_at: -Z смотрит в dir.
	var rings_n := 3
	var rows: Array = []
	for k in rings_n + 1:
		var a := PI * 0.5 * float(k) / rings_n
		var rr := r * cos(a)
		var off := r * sin(a) * depth
		var row := PackedVector3Array()
		for j in sides:
			var th := TAU * j / sides
			var lp := Vector3(cos(th) * rr, sin(th) * rr * flat, -off)
			row.append(p + b * lp)
		rows.append(row)
	_grid_outward(rows, p - dir * r)


## Сетка с автоматическим выбором порядка обхода так, чтобы нормали смотрели от center.
func _grid_outward(rows: Array, center: Vector3) -> void:
	var r0: PackedVector3Array = rows[0]
	var r1: PackedVector3Array = rows[1]
	var fn := (r0[1] - r0[0]).cross(r1[0] - r0[0])
	if fn.length_squared() < 1e-16:
		fn = (r0[2] - r0[1]).cross(r1[1] - r0[1])
	if fn.dot(r0[0] - center) < 0.0:
		for i in rows.size():
			var rr: PackedVector3Array = rows[i]
			rr.reverse()
			rows[i] = rr
	grid(rows, true)


## Эллипсоид (центр, радиусы). deform — Callable(p_local_unit: Vector3) -> Vector3 (смещение в локальных единицах).
func ellipsoid(c: Vector3, r: Vector3, seg_u: int = 16, seg_v: int = 10, basis: Basis = Basis.IDENTITY) -> void:
	var rows: Array = []
	for i in seg_v + 1:
		var v := PI * float(i) / seg_v
		var row := PackedVector3Array()
		for j in seg_u:
			var th := TAU * j / seg_u
			var u := Vector3(sin(v) * sin(th), -cos(v), sin(v) * cos(th))
			row.append(c + basis * Vector3(u.x * r.x, u.y * r.y, u.z * r.z))
		rows.append(row)
	grid(rows, true)


## Параллелепипед с плоскими гранями (center, size, basis). bevel — доля скоса рёбер (0 = без).
func box(center: Vector3, size: Vector3, basis: Basis = Basis.IDENTITY) -> void:
	var h := size * 0.5
	var p := []
	for k in 8:
		var v := Vector3(h.x if k & 1 else -h.x, h.y if k & 2 else -h.y, h.z if k & 4 else -h.z)
		p.append(center + basis * v)
	# Грани CCW снаружи.
	quad(p[4], p[5], p[7], p[6])  # +Z
	quad(p[1], p[0], p[2], p[3])  # -Z
	quad(p[5], p[1], p[3], p[7])  # +X
	quad(p[0], p[4], p[6], p[2])  # -X
	quad(p[6], p[7], p[3], p[2])  # +Y
	quad(p[0], p[1], p[5], p[4])  # -Y


## Выдавливание плоского контура (в плоскости XY, CCW) на глубину depth вдоль Z, по центру.
## Боковые стенки плоские. bevel — фаска лицевых граней (сужение контура к поверхности), в долях.
func extrude(poly: PackedVector2Array, depth: float, t: Transform3D = Transform3D.IDENTITY, bevel: float = 0.0) -> void:
	push(t)
	var tris := Geometry2D.triangulate_polygon(poly)
	var hz := depth * 0.5
	var inner := poly
	if bevel > 0.0:
		var c := Vector2.ZERO
		for q in poly:
			c += q
		c /= poly.size()
		inner = PackedVector2Array()
		for q in poly:
			inner.append(c + (q - c) * (1.0 - bevel))
	# Лицевая и задняя грани.
	for k in range(0, tris.size(), 3):
		var a := inner[tris[k]]
		var b := inner[tris[k + 1]]
		var c2 := inner[tris[k + 2]]
		if (b - a).cross(c2 - a) < 0.0:
			var tmp := b
			b = c2
			c2 = tmp
		tri(Vector3(a.x, a.y, hz), Vector3(b.x, b.y, hz), Vector3(c2.x, c2.y, hz))
		tri(Vector3(a.x, a.y, -hz), Vector3(c2.x, c2.y, -hz), Vector3(b.x, b.y, -hz))
	var n := poly.size()
	for k in n:
		var a := poly[k]
		var b := poly[(k + 1) % n]
		var hm := hz * (1.0 - bevel * 2.0) if bevel > 0.0 else hz
		quad(Vector3(a.x, a.y, -hm), Vector3(b.x, b.y, -hm), Vector3(b.x, b.y, hm), Vector3(a.x, a.y, hm))
		if bevel > 0.0:
			var ai := inner[k]
			var bi := inner[(k + 1) % n]
			quad(Vector3(a.x, a.y, hm), Vector3(b.x, b.y, hm), Vector3(bi.x, bi.y, hz), Vector3(ai.x, ai.y, hz))
			quad(Vector3(ai.x, ai.y, -hz), Vector3(bi.x, bi.y, -hz), Vector3(b.x, b.y, -hm), Vector3(a.x, a.y, -hm))
	pop()


## Лента вдоль ломаной: points + полуширина-векторы. Односторонняя (для ткани используй материал без отсечения).
func ribbon(pts: PackedVector3Array, half: PackedVector3Array) -> void:
	var rows: Array = []
	var a := PackedVector3Array()
	var b := PackedVector3Array()
	for i in pts.size():
		a.append(pts[i] - half[i])
		b.append(pts[i] + half[i])
	# Строим как сетку из двух «рядов» по длине.
	var rows2: Array = []
	for i in pts.size():
		rows2.append(PackedVector3Array([a[i], b[i]]))
	grid(rows2, false)


func is_empty() -> bool:
	return surfaces.is_empty()


## Собрать ArrayMesh: по поверхности на материал, гладкие нормали по общим вершинам.
func commit(mats: Dictionary, offset: Vector3 = Vector3.ZERO, mesh: ArrayMesh = null) -> ArrayMesh:
	if mesh == null:
		mesh = ArrayMesh.new()
	var keys := surfaces.keys()
	keys.sort()
	for key in keys:
		var s: Dictionary = surfaces[key]
		var v: PackedVector3Array = s["v"]
		var idx: PackedInt32Array = s["i"]
		if idx.is_empty():
			continue
		var nrm := PackedVector3Array()
		nrm.resize(v.size())
		for k in range(0, idx.size(), 3):
			var a := v[idx[k]]
			var b := v[idx[k + 1]]
			var c := v[idx[k + 2]]
			# Индексы уже в порядке Godot (по часовой), наружная нормаль = (c-a)x(b-a).
			var fn := (c - a).cross(b - a)
			nrm[idx[k]] += fn
			nrm[idx[k + 1]] += fn
			nrm[idx[k + 2]] += fn
		var vv := PackedVector3Array()
		vv.resize(v.size())
		for k in v.size():
			vv[k] = v[k] - offset
			var n := nrm[k]
			nrm[k] = n.normalized() if n.length_squared() > 1e-20 else Vector3.UP
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = vv
		arr[Mesh.ARRAY_NORMAL] = nrm
		arr[Mesh.ARRAY_COLOR] = s["c"]
		arr[Mesh.ARRAY_INDEX] = idx
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var si := mesh.get_surface_count() - 1
		mesh.surface_set_name(si, key)
		if mats.has(key):
			mesh.surface_set_material(si, mats[key])
	return mesh


func tri_count() -> int:
	var n := 0
	for k in surfaces:
		n += (surfaces[k]["i"] as PackedInt32Array).size() / 3
	return n

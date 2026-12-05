extends RefCounted
## Накопитель треугольников одного материала для здания.
## Плоские нормали (low-poly), UV-проекция на куб (текстура повторяется по метрам),
## лёгкий разброс яркости граней в цвете вершин (в glTF это COLOR_0, он умножается на цвет материала).

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var uvs := PackedVector2Array()
var cols := PackedColorArray()
## Преобразование, применяемое ко всем точкам.
var xf := Transform3D.IDENTITY
## Повторов текстуры на 1 метр.
var uv_density := 0.5
## Ось волокон дерева (0 = X, 1 = Y, 2 = Z): вдоль неё идёт U текстуры.
var grain := 0
## true — UV считаются в координатах всей модели (доски соседних кусков стены совпадают).
var world_uv := false
var uv_offset := Vector2.ZERO
var jitter := 0.05
var rng := RandomNumberGenerator.new()


func _init(seed_value: int = 1) -> void:
	rng.seed = seed_value


func _uv(p: Vector3, n: Vector3) -> Vector2:
	var a := n.abs()
	var dom := 0
	if a.y >= a.x and a.y >= a.z:
		dom = 1
	elif a.z >= a.x and a.z >= a.y:
		dom = 2
	var ax0 := 1 if dom == 0 else 0
	var ax1 := 1 if dom == 2 else 2
	var u_ax := ax0
	var v_ax := ax1
	if grain == ax1:
		u_ax = ax1
		v_ax = ax0
	return Vector2(p[u_ax], p[v_ax]) * uv_density + uv_offset


## Треугольник: a, b, c против часовой стрелки, если смотреть снаружи.
func tri(a: Vector3, b: Vector3, c: Vector3, shade: float = 1.0) -> void:
	var ln := (b - a).cross(c - a)
	if ln.length_squared() < 1e-14:
		return
	ln = ln.normalized()
	var p := [xf * a, xf * b, xf * c]
	var q := [a, b, c]
	if xf.basis.determinant() < 0.0:
		p = [p[0], p[2], p[1]]
		q = [q[0], q[2], q[1]]
		ln = -ln
	var pa: Vector3 = p[0]
	var pb: Vector3 = p[1]
	var pc: Vector3 = p[2]
	var n := (pb - pa).cross(pc - pa).normalized()
	var s := clampf(shade * (1.0 + rng.randf_range(-jitter, jitter)), 0.0, 1.0)
	var col := Color(s, s, s, 1.0)
	# В Godot лицевая сторона — обход по часовой стрелке, поэтому порядок a, c, b.
	for i in [0, 2, 1]:
		var pv: Vector3 = p[i]
		verts.append(pv)
		norms.append(n)
		cols.append(col)
		if world_uv:
			uvs.append(_uv(pv, n))
		else:
			uvs.append(_uv(q[i], ln))


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, shade: float = 1.0) -> void:
	tri(a, b, c, shade)
	tri(a, c, d, shade)


## Параллелепипед: центр, размеры, поворот (углы Эйлера), ось волокон (-1 — по самой длинной стороне).
func box(center: Vector3, size: Vector3, rot: Vector3 = Vector3.ZERO, shade: float = 1.0, grain_axis: int = -1) -> void:
	var saved := xf
	var sg := grain
	var so := uv_offset
	xf = saved * Transform3D(Basis.from_euler(rot), center)
	if grain_axis >= 0:
		grain = grain_axis
	else:
		grain = 0
		if size.y > size.x and size.y >= size.z:
			grain = 1
		elif size.z > size.x and size.z > size.y:
			grain = 2
	if not world_uv:
		uv_offset = Vector2(rng.randf(), rng.randf())
	var h := size * 0.5
	var p := [
		Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z),
		Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	quad(p[4], p[7], p[6], p[5], shade)
	quad(p[0], p[1], p[2], p[3], shade * 0.78)
	quad(p[3], p[2], p[6], p[7], shade * 0.94)
	quad(p[1], p[0], p[4], p[5], shade * 0.9)
	quad(p[2], p[1], p[5], p[6], shade * 0.88)
	quad(p[0], p[3], p[7], p[4], shade * 0.92)
	xf = saved
	grain = sg
	uv_offset = so


## Брус между двумя точками (сечение w × h).
func strut(a: Vector3, b: Vector3, w: float, h: float = -1.0, shade: float = 1.0) -> void:
	if h < 0.0:
		h = w
	var d := b - a
	var x := d.normalized()
	var ref := Vector3.UP if absf(x.y) < 0.95 else Vector3.FORWARD
	var z := x.cross(ref).normalized()
	var y := z.cross(x)
	var saved := xf
	xf = saved * Transform3D(Basis(x, y, z), (a + b) * 0.5)
	box(Vector3.ZERO, Vector3(d.length(), h, w), Vector3.ZERO, shade, 0)
	xf = saved


static func ring(y: float, rx: float, rz: float = -1.0, ox: float = 0.0, oz: float = 0.0) -> Array:
	return [y, rx, rx if rz < 0.0 else rz, ox, oz]


## Лофт по кольцам снизу вверх (ось Y). Опции: phase, cap_bottom, cap_top, two_sided, shade.
func loft(rings: Array, sides: int, o: Dictionary = {}) -> void:
	var phase: float = o.get("phase", 0.0)
	var two_sided: bool = o.get("two_sided", false)
	var shade: float = o.get("shade", 1.0)
	var sg := grain
	grain = o.get("grain", 1)
	var pts: Array = []
	for r in rings:
		var row := PackedVector3Array()
		var ry: float = r[0]
		var rx: float = r[1]
		var rz: float = r[2]
		var ox: float = r[3]
		var oz: float = r[4]
		for j in sides:
			var th := phase + TAU * j / sides
			row.append(Vector3(ox + rx * sin(th), ry, oz + rz * cos(th)))
		pts.append(row)
	for i in rings.size() - 1:
		var r0: PackedVector3Array = pts[i]
		var r1: PackedVector3Array = pts[i + 1]
		var sh := shade * lerpf(0.86, 1.0, float(i) / maxf(1.0, rings.size() - 2))
		for j in sides:
			var j2 := (j + 1) % sides
			quad(r0[j], r0[j2], r1[j2], r1[j], sh)
			if two_sided:
				quad(r0[j], r1[j], r1[j2], r0[j2], sh * 0.7)
	if o.get("cap_bottom", false):
		var rb: Array = rings[0]
		var cb := Vector3(rb[3], rb[0], rb[4])
		var row_b: PackedVector3Array = pts[0]
		for j in sides:
			tri(cb, row_b[(j + 1) % sides], row_b[j], shade * 0.8)
	if o.get("cap_top", false):
		var rt: Array = rings[rings.size() - 1]
		var ct := Vector3(rt[3], rt[0], rt[4])
		var row_t: PackedVector3Array = pts[pts.size() - 1]
		for j in sides:
			tri(ct, row_t[j], row_t[(j + 1) % sides], shade)
	grain = sg


## Цилиндр (или конус) между двумя точками.
func cyl(a: Vector3, b: Vector3, r0: float, r1: float = -1.0, sides: int = 8, caps: bool = true, shade: float = 1.0) -> void:
	if r1 < 0.0:
		r1 = r0
	var d := b - a
	var y := d.normalized()
	var ref := Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT
	var x := ref.cross(y).normalized()
	var z := x.cross(y)
	var saved := xf
	xf = saved * Transform3D(Basis(x, y, z), a)
	loft([ring(0.0, r0), ring(d.length(), r1)], sides, {"cap_bottom": caps, "cap_top": caps, "shade": shade})
	xf = saved


## Трубка вдоль ломаной (верёвки, цепи, кольца).
func tube(points: PackedVector3Array, r: float, sides: int = 6, closed: bool = false, shade: float = 1.0) -> void:
	var n := points.size()
	if n < 2:
		return
	var rings: Array = []
	var prev_nrm := Vector3.ZERO
	for i in n:
		var t: Vector3
		if closed:
			t = (points[(i + 1) % n] - points[(i - 1 + n) % n]).normalized()
		elif i == 0:
			t = (points[1] - points[0]).normalized()
		elif i == n - 1:
			t = (points[n - 1] - points[n - 2]).normalized()
		else:
			t = (points[i + 1] - points[i - 1]).normalized()
		var nrm: Vector3
		if prev_nrm == Vector3.ZERO:
			var ref := Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT
			nrm = ref.cross(t).normalized()
		else:
			nrm = (prev_nrm - t * prev_nrm.dot(t)).normalized()
		prev_nrm = nrm
		var bn := t.cross(nrm)
		var row := PackedVector3Array()
		for j in sides:
			var th := TAU * j / sides
			row.append(points[i] + (nrm * cos(th) + bn * sin(th)) * r)
		rings.append(row)
	var segs := n if closed else n - 1
	for i in segs:
		var r0: PackedVector3Array = rings[i]
		var r1: PackedVector3Array = rings[(i + 1) % n]
		for j in sides:
			var j2 := (j + 1) % sides
			quad(r0[j], r0[j2], r1[j2], r1[j], shade)


## Двусторонний лист (парус, флаг, сеть): ряды точек одинаковой длины.
## cell_shade(i, j) -> float: яркость клетки; отрицательное значение — дырка.
func sheet(rows: Array, cell_shade: Callable = Callable(), shade: float = 1.0) -> void:
	for i in rows.size() - 1:
		var r0: PackedVector3Array = rows[i]
		var r1: PackedVector3Array = rows[i + 1]
		for j in r0.size() - 1:
			var s := shade
			if cell_shade.is_valid():
				s = cell_shade.call(i, j)
				if s < 0.0:
					continue
			quad(r0[j], r0[j + 1], r1[j + 1], r1[j], s)
			quad(r0[j], r1[j], r1[j + 1], r0[j + 1], s * 0.82)


func is_empty() -> bool:
	return verts.is_empty()


## Добавляет накопленное как поверхность в mesh (или создаёт новый).
func commit_to(mat: Material, mesh: ArrayMesh = null) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in verts.size():
		st.set_color(cols[i])
		st.set_uv(uvs[i])
		st.set_normal(norms[i])
		st.add_vertex(verts[i])
	st.generate_tangents()
	st.set_material(mat)
	if mesh == null:
		return st.commit()
	return st.commit(mesh)

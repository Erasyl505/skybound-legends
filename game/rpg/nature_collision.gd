extends Node3D
## Коллизии природы на островах: стволы деревьев и камни/валуны.
## Деревья и камни лежат в MultiMesh (десятки тысяч штук), поэтому коллизии собираются по ячейкам сетки
## только вокруг героя и убираются, когда он уходит. Крона и листва коллизий не получают:
##   • дерево — цилиндр только по стволу (радиус и центр считаются по вершинам коры у земли);
##   • камень — упрощённая выпуклая оболочка по сетке камня (без невидимых выступов коробки).
## Также сглаживает настил мостов (бруски «_deck_N» → один непрерывный трапецевидный настил).

const CELL := 24.0
const RADIUS := 2
const TREE_KEYS := ["tree", "pine"]
const ROCK_KEYS := ["rock", "boulder", "stump", "obsidian"]
const SKIP_KEYS := ["bush", "fern", "grass", "plant", "flower", "mushroom", "vine", "leaf", "clover", "pebble",
	"floating", "sky", "rune", "sanctuary", "bridge", "wall", "trim", "plug", "orbit"]

var _cells := {}      # Vector2i -> Array [[kind, Transform3D, data], ...]
var _active := {}     # Vector2i -> StaticBody3D
var _trunks := {}     # Mesh -> [Vector2 центр, радиус]
var _hulls := {}      # Mesh -> PackedVector3Array
var _t := 0.0
var count_trees := 0
var count_rocks := 0


func build(root: Node) -> void:
	name = "NatureCollision"
	var rock_centers := []
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or _under_body(mi):
			continue
		var kind := _classify(String(mi.name) + " " + String(mi.mesh.resource_name))
		if kind == "":
			continue
		var gb: AABB = mi.global_transform * mi.mesh.get_aabb()
		if not _add(kind, mi.mesh, mi.global_transform, gb):
			continue
		if kind == "rock":
			rock_centers.append(gb.get_center())
	for n in root.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm == null or mm.mesh == null or not mmi.is_visible_in_tree():
			continue
		if String(mmi.get_path()).contains("Underside"):
			continue
		var kind := _classify(String(mmi.name) + " " + String(mm.mesh.resource_name))
		if kind == "":
			continue
		var gt := mmi.global_transform
		var la := mm.mesh.get_aabb()
		for i in mm.instance_count:
			var t := gt * mm.get_instance_transform(i)
			if t.basis.get_scale().y < 0.01:
				continue  # спрятанные экземпляры (расчистка под постройки)
			_add(kind, mm.mesh, t, t * la)
	_replace_auto_collision(root, rock_centers)
	_smooth_bridges(root)
	print("[nature] trees: %d, rocks: %d, cells: %d" % [count_trees, count_rocks, _cells.size()])


func _classify(nm: String) -> String:
	var l := nm.to_lower()
	for k: String in SKIP_KEYS:
		if l.contains(k):
			return ""
	for k: String in TREE_KEYS:
		if l.contains(k):
			return "tree"
	for k: String in ROCK_KEYS:
		if l.contains(k):
			return "rock"
	return ""


func _under_body(n: Node) -> bool:
	var p := n.get_parent()
	for i in 3:
		if p == null:
			return false
		if p is CollisionObject3D:
			return true
		p = p.get_parent()
	return false


func _add(kind: String, mesh: Mesh, t: Transform3D, gb: AABB) -> bool:
	if kind == "tree":
		if gb.size.y < 3.0:
			return false
		count_trees += 1
	else:
		# низкие камни перешагиваются, огромные скалы — часть рельефа
		if gb.size.y < 0.35 or maxf(gb.size.x, gb.size.z) < 0.6 or maxf(gb.size.x, gb.size.z) > 14.0:
			return false
		count_rocks += 1
	var c := Vector2i(floori(t.origin.x / CELL), floori(t.origin.z / CELL))
	if not _cells.has(c):
		_cells[c] = []
	(_cells[c] as Array).append([kind, t, mesh])
	return true


## Ствол: центр и радиус по вершинам коры на высоте 0.4–1.8 м от основания модели.
func _trunk(mesh: Mesh) -> Array:
	if _trunks.has(mesh):
		return _trunks[mesh]
	var a := mesh.get_aabb()
	var y0 := a.position.y
	var surf: Array[int] = []
	for s in mesh.get_surface_count():
		var mat := mesh.surface_get_material(s)
		var nm := (String(mat.resource_name) if mat != null else "").to_lower()
		if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture != null:
			nm += " " + (mat as BaseMaterial3D).albedo_texture.resource_path.get_file().to_lower()
		if nm.contains("bark") or nm.contains("trunk") or nm.contains("wood"):
			surf.append(s)
	if surf.is_empty():
		for s in mesh.get_surface_count():
			surf.append(s)
	var xs: Array[float] = []
	var zs: Array[float] = []
	var pts: Array[Vector2] = []
	for s in surf:
		var arr := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for v in verts:
			if v.y > y0 + 0.4 and v.y < y0 + 1.8:
				pts.append(Vector2(v.x, v.z))
				xs.append(v.x)
				zs.append(v.z)
	var res := [Vector2.ZERO, 0.3]
	if pts.size() >= 6:
		xs.sort()
		zs.sort()
		var cen := Vector2(xs[xs.size() / 2], zs[zs.size() / 2])
		var ds: Array[float] = []
		for p in pts:
			ds.append(p.distance_to(cen))
		ds.sort()
		res = [cen, clampf(ds[int(ds.size() * 0.7)], 0.12, 1.4)]
	_trunks[mesh] = res
	return res


func _hull(mesh: Mesh) -> PackedVector3Array:
	var key: Variant = mesh.resource_name if String(mesh.resource_name) != "" else mesh
	if _hulls.has(key):
		return _hulls[key]
	var sh := mesh.create_convex_shape(true, true) as ConvexPolygonShape3D
	var pts := sh.points if sh != null else PackedVector3Array()
	_hulls[key] = pts
	return pts


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.3
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl == null:
		return
	update_around(pl.global_position)


## Включить ячейки вокруг точки, выключить дальние.
func update_around(p: Vector3) -> void:
	var c := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	for dx in range(-RADIUS, RADIUS + 1):
		for dz in range(-RADIUS, RADIUS + 1):
			var k := c + Vector2i(dx, dz)
			if not _active.has(k) and _cells.has(k):
				_active[k] = _make_cell(k)
	for k: Vector2i in _active.keys():
		if absi(k.x - c.x) > RADIUS + 1 or absi(k.y - c.y) > RADIUS + 1:
			(_active[k] as Node).queue_free()
			_active.erase(k)


func _make_cell(k: Vector2i) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = "Cell_%d_%d" % [k.x, k.y]
	b.collision_layer = 1
	b.collision_mask = 0
	add_child(b)
	for e: Array in _cells[k]:
		var t: Transform3D = e[1]
		var mesh: Mesh = e[2]
		var cs := CollisionShape3D.new()
		if e[0] == "tree":
			var tr := _trunk(mesh)
			var s := (t.basis.x.length() + t.basis.z.length()) * 0.5
			var cyl := CylinderShape3D.new()
			cyl.radius = clampf(float(tr[1]) * s, 0.15, 1.6)
			cyl.height = clampf(mesh.get_aabb().size.y * t.basis.y.length() * 0.45, 2.5, 6.0)
			cs.shape = cyl
			var cen: Vector2 = tr[0]
			var base := t * Vector3(cen.x, mesh.get_aabb().position.y, cen.y)
			cs.position = base + Vector3(0, cyl.height * 0.5 - 0.3, 0)
		else:
			var hull := _hull(mesh)
			if hull.is_empty():
				cs.free()
				continue
			var pts := PackedVector3Array()
			pts.resize(hull.size())
			for i in hull.size():
				pts[i] = t.basis * hull[i]
			var cv := ConvexPolygonShape3D.new()
			cv.points = pts
			cs.shape = cv
			cs.position = t.origin
		b.add_child(cs)
	return b


func active_cells() -> int:
	return _active.size()


## Старые грубые коллизии (цилиндры по всем деревьям, коробки на камнях) заменяются новыми.
func _replace_auto_collision(root: Node, rock_centers: Array) -> void:
	var ac := root.find_child("AutoCollision", true, false) as CollisionObject3D
	if ac == null:
		return
	var near := {}
	for p: Vector3 in rock_centers:
		near[Vector3i(roundi(p.x * 4.0), roundi(p.y * 4.0), roundi(p.z * 4.0))] = true
	# удалять 20 тыс. форм по одной из одного тела — квадратичное время; тело целиком убирается из физики,
	# а коробки реквизита (бочки, заборы, телеги…) переносятся в новое тело
	var props := StaticBody3D.new()
	props.name = "PropCollision"
	add_child(props)
	props.global_transform = (ac as Node3D).global_transform
	for c in ac.get_children():
		var cs := c as CollisionShape3D
		if cs == null or not (cs.shape is BoxShape3D):
			continue
		var p := cs.position
		if near.has(Vector3i(roundi(p.x * 4.0), roundi(p.y * 4.0), roundi(p.z * 4.0))):
			continue  # коробка на камне — заменена выпуклой оболочкой
		var n := CollisionShape3D.new()
		n.shape = cs.shape
		n.transform = cs.transform
		props.add_child(n)
	ac.disable_mode = CollisionObject3D.DISABLE_MODE_REMOVE
	ac.process_mode = Node.PROCESS_MODE_DISABLED


## Настил мостов из отдельных наклонных брусков даёт ступеньки на стыках — строим одну гладкую поверхность.
func _smooth_bridges(root: Node) -> void:
	var groups := {}
	for n in root.find_children("*_deck_*", "CollisionShape3D", true, false):
		var cs := n as CollisionShape3D
		if not (cs.shape is BoxShape3D):
			continue
		var nm := String(cs.name)
		var i := nm.rfind("_deck_")
		var key := String(cs.get_parent().get_path()) + "|" + nm.left(i)
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append([int(nm.substr(i + 6)), cs])
	for key: String in groups:
		var arr: Array = groups[key]
		arr.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		if arr.size() < 2:
			continue
		var body := (arr[0][1] as Node).get_parent() as Node3D
		var ends: Array = []  # [задний край, передний край, поперечный вектор, полуширина]
		for e: Array in arr:
			var cs := e[1] as CollisionShape3D
			var sz: Vector3 = (cs.shape as BoxShape3D).size
			var t := cs.transform
			var long_z := sz.z >= sz.x
			var ax := Vector3(0, 0, sz.z * 0.5) if long_z else Vector3(sz.x * 0.5, 0, 0)
			var lat := (t.basis.x if long_z else t.basis.z).normalized()
			var top := Vector3(0, sz.y * 0.5, 0)
			ends.append([t * (top - ax), t * (top + ax), lat, (sz.x if long_z else sz.z) * 0.5])
		# порядок краёв: «передний» край бруска i должен быть ближе к бруску i+1
		var c0: Vector3 = (ends[0][0] + ends[0][1]) * 0.5
		var c1: Vector3 = (ends[1][0] + ends[1][1]) * 0.5
		var dirv := (c1 - c0).normalized()
		var line: Array[Vector3] = []
		for i in ends.size():
			var a: Vector3 = ends[i][0]
			var b: Vector3 = ends[i][1]
			if (b - a).dot(dirv) < 0.0:
				var tmp := a
				a = b
				b = tmp
			if i == 0:
				line.append(a - dirv * 1.2 + Vector3(0, -0.35, 0))  # заход в рельеф
				line.append(a)
			else:
				line[line.size() - 1] = (line[line.size() - 1] + a) * 0.5
			line.append(b)
		line.append(line[line.size() - 1] + dirv * 1.2 + Vector3(0, -0.35, 0))
		var lat: Vector3 = ends[0][2]
		var hw: float = ends[0][3]
		var faces := PackedVector3Array()
		for i in line.size() - 1:
			var p0 := line[i]
			var p1 := line[i + 1]
			faces.append_array([p0 - lat * hw, p1 - lat * hw, p1 + lat * hw, p0 - lat * hw, p1 + lat * hw, p0 + lat * hw])
		var sh := ConcavePolygonShape3D.new()
		sh.set_faces(faces)
		sh.backface_collision = true
		var cs := CollisionShape3D.new()
		cs.name = "SmoothDeck"
		cs.shape = sh
		body.add_child(cs)
		for e: Array in arr:
			(e[1] as CollisionShape3D).disabled = true

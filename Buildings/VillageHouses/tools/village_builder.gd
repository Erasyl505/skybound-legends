extends "res://Buildings/PirateAuctionHouse/tools/house_builder.gd"
## Дома жителей деревни. Один параметрический сборщик и три настройки:
## хижина под соломенной крышей, двухэтажный дом с каменным низом и домик рыбака.
## Оси: +Z — фасад, земля на y = 0. Стены задаются по сторонам: front, back, left, right;
## координата s вдоль стены растёт вправо, если смотреть на стену снаружи.

const VDIR := "res://Buildings/VillageHouses/"
const WALL_N := {"front": Vector3(0, 0, 1), "back": Vector3(0, 0, -1), "right": Vector3(1, 0, 0), "left": Vector3(-1, 0, 0)}
const WALL_T := {"front": Vector3(1, 0, 0), "back": Vector3(-1, 0, 0), "right": Vector3(0, 0, -1), "left": Vector3(0, 0, 1)}

var prefix := ""
var cfg: Dictionary = {}
var _info: Array = []
var _hx := 0.0
var _hz := 0.0
var _fy0 := 0.0
var _fy1 := 0.0
var _decor_parent: Node3D
var _saved: Dictionary = {}


func setup() -> void:
	rng.seed = 777
	textures = Textures.create_all()
	mats = Materials.create_all(textures)
	var t := textures
	mats["plaster"] = Materials._m(Color(0.96, 0.91, 0.8), t["cloth"], null, 0.95)
	mats["thatch"] = Materials._m(Color(1.15, 0.92, 0.55), t["grain"], t["grain_n"], 1.0)
	mats["roof_red"] = Materials._m(Color(0.82, 0.42, 0.3), t["grain"], t["grain_n"], 0.85)
	mats["leaves"] = Materials._m(Color(0.32, 0.56, 0.22), t["cloth"], null, 0.9)
	mats["flower_red"] = Materials._m(Color(0.92, 0.2, 0.25), null, null, 0.7)
	mats["flower_yellow"] = Materials._m(Color(1.0, 0.82, 0.25), null, null, 0.7)
	mats["flower_violet"] = Materials._m(Color(0.62, 0.36, 0.86), null, null, 0.7)
	mats["soil"] = Materials._m(Color(0.27, 0.18, 0.12), t["stone"], null, 1.0)
	mats["cloth_blue"] = Materials._m(Color(0.27, 0.42, 0.66), t["cloth"], null, 0.9)
	for k in mats:
		(mats[k] as Material).resource_name = k


# ---------------------------------------------------------------- настройки домов

func config_cottage() -> Dictionary:
	return {
		"name": "VillageHouse_Cottage", "w": 6.0, "d": 4.6, "base": 0.4, "base_mat": "stone",
		"floors": [{"h": 2.8, "mat": "plaster", "frame": true, "jetty": 0.0}],
		"roof": {"ridge": "x", "tan": 0.85, "ov": 0.55, "gov": 0.35, "mat": "thatch", "style": "thatch", "gable": "plaster"},
		"openings": [
			{"floor": 0, "wall": "front", "c": 0.0, "y": 0.0, "w": 1.0, "h": 2.1, "kind": "door"},
			{"floor": 0, "wall": "front", "c": -1.8, "y": 0.9, "w": 0.9, "h": 0.95, "kind": "window", "box": true},
			{"floor": 0, "wall": "front", "c": 1.8, "y": 0.9, "w": 0.9, "h": 0.95, "kind": "window", "box": true},
			{"floor": 0, "wall": "back", "c": 0.0, "y": 0.9, "w": 0.9, "h": 0.95, "kind": "window"},
			{"floor": 0, "wall": "right", "c": 0.0, "y": 0.9, "w": 0.8, "h": 0.9, "kind": "window"},
		],
		"chimney": {"pos": Vector3(-3.35, 0.0, -0.4), "size": Vector3(0.75, 0, 0.95), "top": 6.1},
		"lamps": [["front", -0.85, 2.45]],
		"decor": _decor_cottage,
	}


func config_townhouse() -> Dictionary:
	return {
		"name": "VillageHouse_TwoStory", "w": 5.4, "d": 4.8, "base": 0.35, "base_mat": "stone",
		"floors": [{"h": 2.8, "mat": "stone", "frame": false, "jetty": 0.0},
			{"h": 2.5, "mat": "planks", "frame": true, "jetty": 0.35}],
		"roof": {"ridge": "z", "tan": 0.8, "ov": 0.45, "gov": 0.35, "mat": "roof_red", "style": "shingle", "gable": "planks"},
		"openings": [
			{"floor": 0, "wall": "front", "c": -1.1, "y": 0.0, "w": 1.0, "h": 2.15, "kind": "door"},
			{"floor": 0, "wall": "front", "c": 1.2, "y": 1.0, "w": 1.0, "h": 1.0, "kind": "window", "box": true},
			{"floor": 0, "wall": "left", "c": 0.0, "y": 1.1, "w": 0.8, "h": 0.9, "kind": "window"},
			{"floor": 0, "wall": "right", "c": 0.0, "y": 1.1, "w": 0.8, "h": 0.9, "kind": "window"},
			{"floor": 1, "wall": "front", "c": -1.3, "y": 0.75, "w": 0.9, "h": 1.0, "kind": "window", "box": true},
			{"floor": 1, "wall": "front", "c": 1.3, "y": 0.75, "w": 0.9, "h": 1.0, "kind": "window", "box": true},
			{"floor": 1, "wall": "back", "c": 0.0, "y": 0.75, "w": 0.9, "h": 1.0, "kind": "window"},
			{"floor": 1, "wall": "left", "c": 0.0, "y": 0.75, "w": 0.8, "h": 0.9, "kind": "window"},
			{"floor": 1, "wall": "right", "c": 0.0, "y": 0.75, "w": 0.8, "h": 0.9, "kind": "window"},
		],
		"chimney": {"pos": Vector3(1.35, 5.2, -1.3), "size": Vector3(0.6, 0, 0.6), "top": 8.85},
		"lamps": [["front", -0.25, 2.55]],
		"decor": _decor_townhouse,
	}


func config_fisher() -> Dictionary:
	return {
		"name": "VillageHouse_Fisher", "w": 4.4, "d": 3.6, "base": 0.45, "base_mat": "planks",
		"floors": [{"h": 2.5, "mat": "planks", "frame": false, "jetty": 0.0}],
		"roof": {"ridge": "x", "tan": 0.55, "ov": 0.5, "gov": 0.3, "mat": "shingle", "style": "shingle", "gable": "planks"},
		"openings": [
			{"floor": 0, "wall": "front", "c": 0.8, "y": 0.0, "w": 0.9, "h": 2.0, "kind": "door"},
			{"floor": 0, "wall": "front", "c": -1.1, "y": 1.0, "w": 0.8, "h": 0.75, "kind": "window"},
			{"floor": 0, "wall": "right", "c": 0.0, "y": 1.0, "w": 0.7, "h": 0.7, "kind": "window"},
			{"floor": 0, "wall": "back", "c": 0.5, "y": 1.0, "w": 0.8, "h": 0.7, "kind": "window"},
		],
		"lamps": [["front", 1.6, 2.35]],
		"decor": _decor_fisher,
	}


# ---------------------------------------------------------------- сборка одного дома

func build_house(c: Dictionary) -> Node3D:
	cfg = c
	prefix = String(c["name"]) + "_"
	_colliders = []
	_lights = []
	_info = []
	var y := float(c["base"])
	var w: float = c["w"]
	var d: float = c["d"]
	for f in c["floors"]:
		var h: float = f["h"]
		var j: float = f["jetty"]
		_info.append({"y0": y, "y1": y + h, "hx": w * 0.5, "hz": d * 0.5 + j, "mat": f["mat"], "frame": f["frame"], "jetty": j})
		y += h

	var root := Node3D.new()
	root.name = c["name"]
	_building = Node3D.new()
	_building.name = "Building"
	root.add_child(_building)
	var st := _group(_building, "Structure")
	_mod(st, "Foundation", _b_foundation)
	_mod(st, "Walls", _b_walls)
	_mod(st, "Frame", _b_frame)
	_mod(st, "Roof", _b_roof)
	_mod(st, "DoorsWindows", _b_openings)
	if c.has("chimney"):
		_mod(st, "Chimney", _b_chimney)
	_decor_parent = _group(_building, "Decor")
	_mod(_decor_parent, "Details", c["decor"])
	_mod(_decor_parent, "LanternMounts", _b_lamp_mounts)
	_b_lanterns(_group(_building, "Lanterns"))

	var body := StaticBody3D.new()
	body.name = "Collision"
	root.add_child(body)
	var i := 0
	for col in _colliders:
		var cs := CollisionShape3D.new()
		cs.name = "Box%02d" % i
		var shape := BoxShape3D.new()
		shape.size = col[1]
		cs.shape = shape
		cs.transform = col[0]
		body.add_child(cs)
		i += 1
	return root


func _mod(parent: Node3D, name: String, fn: Callable) -> MeshInstance3D:
	begin()
	fn.call()
	var mesh := finish(prefix + name)
	if mesh == null:
		return null
	meshes[prefix + name] = mesh
	return _inst(parent, name, mesh, Transform3D.IDENTITY)


func _set_floor(i: int) -> void:
	var f: Dictionary = _info[i]
	_hx = f["hx"]
	_hz = f["hz"]
	_fy0 = f["y0"]
	_fy1 = f["y1"]


func _wp(wall: String, s: float, y: float, out: float) -> Vector3:
	var n: Vector3 = WALL_N[wall]
	var t: Vector3 = WALL_T[wall]
	var half := _hz if n.z != 0.0 else _hx
	return n * (half + out) + t * s + Vector3(0, y, 0)


func _half(wall: String) -> float:
	return _hx if (WALL_N[wall] as Vector3).z != 0.0 else _hz


func _wyaw(wall: String) -> float:
	var n: Vector3 = WALL_N[wall]
	return atan2(n.x, n.z)


## Брус/доска на стене: size = (вдоль стены, высота, толщина наружу).
func _wbox(wall: String, s: float, y: float, out: float, size: Vector3, mat: String, grain: int = -1) -> void:
	push(Transform3D(Basis(Vector3.UP, _wyaw(wall)), _wp(wall, s, y, out)))
	m(mat).box(Vector3.ZERO, size, Vector3.ZERO, 1.0, grain)
	pop()


func _openings_on(i: int, wall: String) -> Array:
	var out: Array = []
	for o in cfg["openings"]:
		if int(o["floor"]) == i and String(o["wall"]) == wall:
			out.append(o)
	return out


func _free(ops: Array, a: float, b: float) -> bool:
	for o in ops:
		var c: float = o["c"]
		var w: float = o["w"]
		if absf(c - (a + b) * 0.5) < w * 0.5 + absf(b - a) * 0.5 + 0.15:
			return false
	return true


# ---------------------------------------------------------------- конструкция

func _b_foundation() -> void:
	var b: float = cfg["base"]
	var f: Dictionary = _info[0]
	var size := Vector3(float(f["hx"]) * 2 + 0.2, b, float(f["hz"]) * 2 + 0.2)
	if String(cfg["base_mat"]) == "planks":
		# домик на сваях: настил на столбах
		mw("floor").box(Vector3(0, b - 0.06, 0), Vector3(size.x, 0.12, size.z), Vector3.ZERO, 1.0, 0)
		for sx in [-1.0, 0.0, 1.0]:
			for sz in [-1.0, 1.0]:
				m("beam").box(Vector3(sx * (size.x * 0.5 - 0.15), (b - 0.12) * 0.5, sz * (size.z * 0.5 - 0.15)), Vector3(0.2, b - 0.12, 0.2))
		m("beam").box(Vector3(0, b - 0.18, size.z * 0.5 - 0.05), Vector3(size.x, 0.12, 0.1))
	else:
		mw("stone").box(Vector3(0, b * 0.5, 0), size)
	_col(Vector3(0, b * 0.5, 0), size)


func _b_walls() -> void:
	for i in _info.size():
		_set_floor(i)
		wall_mat = String(_info[i]["mat"])
		for wall in ["front", "back", "left", "right"]:
			var holes: Array = []
			for o in _openings_on(i, wall):
				var c: float = o["c"]
				if wall == "back" or wall == "right":
					c = -c
				var oy: float = o["y"]
				var oh: float = o["h"]
				holes.append([c, float(o["w"]), _fy0 + oy, _fy0 + oy + oh])
			if wall == "front" or wall == "back":
				var z: float = (_hz - 0.1) * (1.0 if wall == "front" else -1.0)
				_wall(true, z, -(_hx - 0.2), _hx - 0.2, _fy0, _fy1, 0.2, holes)
			else:
				var x: float = (_hx - 0.1) * (1.0 if wall == "right" else -1.0)
				_wall(false, x, -_hz, _hz, _fy0, _fy1, 0.2, holes)
		wall_mat = "planks"


func _b_frame() -> void:
	for i in _info.size():
		_set_floor(i)
		var f: Dictionary = _info[i]
		var h := _fy1 - _fy0
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				m("beam").box(Vector3(sx * (_hx - 0.1), (_fy0 + _fy1) * 0.5, sz * (_hz - 0.1)), Vector3(0.28, h, 0.28))
		for wall in ["front", "back", "left", "right"]:
			var half := _half(wall)
			var ops := _openings_on(i, wall)
			_wbox(wall, 0, _fy1 - 0.08, 0.03, Vector3(half * 2 + 0.1, 0.16, 0.08), "beam", 0)
			if bool(f["frame"]):
				_wbox(wall, 0, _fy0 + 0.08, 0.03, Vector3(half * 2 + 0.1, 0.16, 0.08), "beam", 0)
				for sgn in [-1.0, 1.0]:
					var s0: float = sgn * (half - 0.25)
					var s1: float = sgn * (half - 1.15)
					if _free(ops, minf(s0, s1), maxf(s0, s1)):
						m("beam").strut(_wp(wall, s0, _fy0 + 0.2, 0.03), _wp(wall, s1, _fy1 - 0.2, 0.03), 0.06, 0.13)
				var s := -half + 1.5
				while s < half - 1.4:
					if _free(ops, s - 0.06, s + 0.06):
						_wbox(wall, s, (_fy0 + _fy1) * 0.5, 0.02, Vector3(0.12, h - 0.2, 0.06), "beam", 1)
					s += 1.1
			for o in ops:
				if String(o["kind"]) != "door":
					continue
				var c: float = o["c"]
				var ow: float = o["w"]
				var oh: float = o["h"]
				var y0: float = _fy0 + float(o["y"])
				for sg in [-1.0, 1.0]:
					_wbox(wall, c + sg * (ow * 0.5 + 0.05), y0 + oh * 0.5, 0.03, Vector3(0.12, oh + 0.1, 0.1), "beam", 1)
				_wbox(wall, c, y0 + oh + 0.09, 0.04, Vector3(ow + 0.4, 0.18, 0.12), "beam", 0)
		var j: float = f["jetty"]
		if i > 0:
			_wbox("front", 0, _fy0 + 0.02, 0.04, Vector3(_hx * 2 + 0.1, 0.16, 0.08), "beam", 0)
		if j > 0.0:
			mw("floor").box(Vector3(0, _fy0 - 0.075, 0), Vector3(_hx * 2, 0.15, _hz * 2), Vector3.ZERO, 1.0, 0)
			var x := -_hx + 0.45
			while x < _hx - 0.3:
				m("beam").box(Vector3(x, _fy0 - 0.25, 0), Vector3(0.18, 0.2, _hz * 2 + 0.12))
				x += 0.9


func _b_openings() -> void:
	for i in _info.size():
		_set_floor(i)
		for wall in ["front", "back", "left", "right"]:
			var n: Vector3 = WALL_N[wall]
			var t: Vector3 = WALL_T[wall]
			for o in _openings_on(i, wall):
				var c: float = o["c"]
				var ow: float = o["w"]
				var oh: float = o["h"]
				var y0: float = _fy0 + float(o["y"])
				if String(o["kind"]) == "door":
					_panel(_wp(wall, c - ow * 0.5, y0, -0.06), _wyaw(wall), ow, oh, 1)
					if i == 0 and String(cfg["base_mat"]) != "planks":
						var b: float = cfg["base"]
						_wbox(wall, c, b * 0.5, 0.35, Vector3(ow + 0.5, b, 0.7), "stone")
						_col(_wp(wall, c, b * 0.5, 0.35), Vector3(ow + 0.5, b, 0.7) if n.z != 0.0 else Vector3(0.7, b, ow + 0.5))
				else:
					_glass_window(_wp(wall, c, y0 + oh * 0.5, -0.1), ow, oh, n)
					for side in [-1.0, 1.0]:
						var dir: Vector3 = t * side * cos(0.26) + n * sin(0.26)
						_panel(_wp(wall, c + side * (ow * 0.5 + 0.1), y0, 0.06), atan2(-dir.z, dir.x), ow * 0.5, oh, 0)
					if bool(o.get("box", false)):
						_flower_box(wall, c, y0, ow)


func _flower_box(wall: String, c: float, y0: float, w: float) -> void:
	push(Transform3D(Basis(Vector3.UP, _wyaw(wall)), _wp(wall, c, y0 - 0.16, 0.2)))
	m("wood").box(Vector3.ZERO, Vector3(w + 0.1, 0.2, 0.22), Vector3.ZERO, 1.0, 0)
	m("soil").box(Vector3(0, 0.095, 0), Vector3(w, 0.02, 0.18))
	for sx in [-1.0, 1.0]:
		m("beam").strut(Vector3(sx * w * 0.38, -0.1, 0.0), Vector3(sx * w * 0.38, -0.34, -0.12), 0.04)
	var n := maxi(3, int(w / 0.11))
	var flowers := ["flower_red", "flower_yellow", "flower_violet"]
	var pick := rng.randi_range(0, 2)
	for k in n:
		var x := -w * 0.5 + 0.06 + k * (w - 0.12) / (n - 1)
		var hgt := rng.randf_range(0.12, 0.26)
		var z := rng.randf_range(-0.05, 0.05)
		m("leaves").cyl(Vector3(x, 0.1, z), Vector3(x, 0.1 + hgt, z), 0.008, 0.006, 4)
		sphere("leaves", Vector3(x + 0.03, 0.1 + hgt * 0.45, z), 0.04, 5, 3)
		var fm: String = flowers[(pick + (k % 2)) % 3]
		sphere(fm, Vector3(x, 0.1 + hgt, z), 0.045, 6, 3)
	pop()


func _b_roof() -> void:
	var top: Dictionary = _info[_info.size() - 1]
	var r: Dictionary = cfg["roof"]
	var along_x := String(r["ridge"]) == "x"
	var hx: float = top["hx"]
	var hz: float = top["hz"]
	var span := hz if along_x else hx
	var length := (hx if along_x else hz) * 2.0
	var rb := Basis(Vector3.UP, PI * 0.5) if along_x else Basis.IDENTITY
	push(Transform3D(rb, Vector3.ZERO))
	_roof_local(span, length, float(top["y1"]), float(r["tan"]), float(r["ov"]), float(r["gov"]),
		String(r["mat"]), String(r["style"]) == "thatch", String(r["gable"]), rb)
	pop()


func _roof_local(span: float, length: float, wt: float, tn: float, ov: float, gov: float,
		mat: String, thatch: bool, gable_mat: String, rb: Basis) -> void:
	var a := atan(tn)
	var ca := cos(a)
	var sa := sin(a)
	var ridge := wt + tn * span
	var e := span + ov
	var top_y := ridge + 0.12 / ca
	var z0 := -length * 0.5 - gov
	var z1 := length * 0.5 + gov
	var zc := (z0 + z1) * 0.5
	var zl := z1 - z0
	var piece := 0.85 if thatch else 0.56
	var thick := 0.2 if thatch else 0.045
	var step := 0.42 if thatch else 0.4
	var tilt := 0.1 if thatch else 0.07
	var lift := 0.09 if thatch else 0.035
	for s in [-1.0, 1.0]:
		var nrm := Vector3(s * sa, ca, 0)
		var center: Vector3 = Vector3(s * e * 0.5, ridge - tn * e * 0.5, zc) + nrm * 0.06
		var rot := Vector3(0, 0, -s * a)
		m("planks").box(center, Vector3(e / ca + 0.02, 0.12, zl), rot, 0.9, 0)
		_col(rb * center, Vector3(e / ca, 0.12, zl), rb * Basis.from_euler(rot))
		var row := 0
		var sd := 0.0
		while sd < e / ca - 0.2:
			var xc := e - (sd + piece * 0.48) * ca
			var p := Vector3(s * xc, top_y - tn * xc, 0) + nrm * lift
			var zcur := z0 - 0.05 - (0.25 if row % 2 == 1 else 0.0)
			while zcur < z1:
				var w := rng.randf_range(0.9, 1.5) if thatch else rng.randf_range(0.36, 0.5)
				var zz := maxf(zcur, z0 - 0.05)
				var ww := minf(zcur + w, z1 + 0.03) - zz
				if ww > 0.12:
					var jit := 0.05 if thatch else 0.02
					m(mat).box(Vector3(p.x, p.y, zz + ww * 0.5), Vector3(piece, thick, ww + (0.06 if thatch else -0.025)),
						Vector3(rng.randf_range(-jit, jit), rng.randf_range(-0.04, 0.04), -s * (a - tilt) + rng.randf_range(-jit, jit)),
						rng.randf_range(0.82, 1.05), 0 if thatch else 2)
				zcur += w
			if thatch:
				# нижний край ряда соломы — округлый валик
				var xe := e - (sd - 0.02) * ca
				var pe := Vector3(s * xe, top_y - tn * xe, 0) + nrm * (lift - 0.02)
				m(mat).cyl(Vector3(pe.x, pe.y, z0 - 0.05), Vector3(pe.x, pe.y, z1 + 0.03), 0.11, 0.11, 7, true, rng.randf_range(0.85, 1.0))
			sd += step
			row += 1
		if not thatch:
			m("beam").box(Vector3(s * (e + 0.02), ridge - tn * e + 0.02, zc), Vector3(0.08, 0.26, zl + 0.05))
			for z in [z1 + 0.03, z0 - 0.03]:
				m("beam").box(Vector3(center.x, center.y + 0.04, z), Vector3(e / ca + 0.05, 0.3, 0.07), rot)
	if thatch:
		m(mat).cyl(Vector3(0, top_y + 0.02, z0 - 0.08), Vector3(0, top_y + 0.02, z1 + 0.08), 0.27, 0.27, 8)
		var z := z0 + 0.3
		while z < z1 - 0.2:
			ring_tube("rope", Vector3(0, top_y + 0.02, z), Vector3.UP, Vector3.RIGHT, 0.28, 0.02, 10, 4)
			z += 0.9
	else:
		m("beam").box(Vector3(0, top_y + 0.02, zc), Vector3(0.28, 0.28, zl + 0.1), Vector3(0, 0, PI / 4.0))
	# фронтоны
	for sz in [-1.0, 1.0]:
		var za: float = sz * (length * 0.5 - 0.2)
		var zb: float = sz * (length * 0.5)
		var a0 := Vector3(-span, wt, za)
		var b0 := Vector3(span, wt, za)
		var c0 := Vector3(0, ridge, za)
		var a1 := Vector3(-span, wt, zb)
		var b1 := Vector3(span, wt, zb)
		var c1 := Vector3(0, ridge, zb)
		var g := mw(gable_mat)
		g.grain = 0
		if sz > 0:
			g.tri(a1, b1, c1)
			g.tri(a0, c0, b0)
		else:
			g.tri(a0, c0, b0)
			g.tri(a1, b1, c1)
		g.quad(b0, c0, c1, b1)
		g.quad(c0, a0, a1, c1)
		var vy := wt + (ridge - wt) * 0.42
		var zo: float = zb + sz * 0.02
		m("beam").cyl(Vector3(0, vy, zo - sz * 0.04), Vector3(0, vy, zo + sz * 0.04), 0.3, 0.3, 8)
		m("glass_dark").cyl(Vector3(0, vy, zo + sz * 0.03), Vector3(0, vy, zo + sz * 0.06), 0.22, 0.22, 8)
		if gable_mat == "plaster":
			for x in [-span * 0.5, span * 0.5]:
				var ytop: float = ridge - tn * absf(x) - 0.08
				m("beam").box(Vector3(x, (wt + ytop) * 0.5, zo), Vector3(0.12, ytop - wt, 0.06))
			m("beam").box(Vector3(0, wt + 0.08, zo), Vector3(span * 2, 0.14, 0.06))


func _b_chimney() -> void:
	var c: Dictionary = cfg["chimney"]
	var p: Vector3 = c["pos"]
	var sz: Vector3 = c["size"]
	var top: float = c["top"]
	var size := Vector3(sz.x, top - p.y, sz.z)
	var center := Vector3(p.x, (p.y + top) * 0.5, p.z)
	mw("stone").box(center, size)
	_col(center, size)
	m("stone").box(Vector3(p.x, top + 0.06, p.z), Vector3(sz.x + 0.14, 0.12, sz.z + 0.14))
	for k in [-1.0, 1.0]:
		var q := Vector3(p.x, top + 0.12, p.z + k * sz.z * 0.22)
		m("clay").cyl(q, q + Vector3(0, 0.25, 0), 0.09, 0.075, 7)


# ---------------------------------------------------------------- фонари

func _lamp_spots() -> Array:
	var out: Array = []
	_set_floor(0)
	for l in cfg["lamps"]:
		out.append([String(l[0]), float(l[1]), float(l[2])])
	return out


func _b_lamp_mounts() -> void:
	for l in _lamp_spots():
		var wall: String = l[0]
		var s: float = l[1]
		var y: float = l[2]
		m("iron").strut(_wp(wall, s, y, 0.0), _wp(wall, s, y, 0.42), 0.035)
		m("iron").strut(_wp(wall, s, y - 0.3, 0.0), _wp(wall, s, y - 0.02, 0.32), 0.025)
		_wbox(wall, s, y - 0.15, 0.015, Vector3(0.08, 0.4, 0.03), "iron")


func _b_lanterns(parent: Node3D) -> void:
	var lm := _shared("lantern", mesh_lantern)
	var k := 0
	for l in _lamp_spots():
		var pos := _wp(l[0], l[1], float(l[2]) - 0.03, 0.4)
		var node := _inst(parent, "Lantern_%d" % k, lm, Transform3D(Basis.IDENTITY, pos))
		_add_light(node, Vector3(0, -0.28, 0), Color(1.0, 0.64, 0.3), 1.2, 4.5, false)
		k += 1


# ---------------------------------------------------------------- детали домов

func _log_pile(c: Vector3, rows: int, length: float) -> void:
	for r in rows:
		var count := rows + 1 - r
		for k in count:
			var x := c.x + (k - (count - 1) * 0.5) * 0.2
			var y := c.y + 0.1 + r * 0.17
			var off := rng.randf_range(-0.05, 0.05)
			m("wood").cyl(Vector3(x, y, c.z - length * 0.5 + off), Vector3(x, y, c.z + length * 0.5 + off), 0.095, 0.095, 7)


func _decor_cottage() -> void:
	_set_floor(0)
	var b: float = cfg["base"]
	# скамейка у двери
	var p := Vector3(1.75, 0.0, _hz + 0.5)
	m("wood").box(p + Vector3(0, 0.45, 0), Vector3(1.2, 0.06, 0.36), Vector3.ZERO, 1.0, 0)
	m("wood").box(p + Vector3(0, 0.75, -0.15), Vector3(1.2, 0.16, 0.05), Vector3(-0.15, 0, 0), 1.0, 0)
	for sx in [-1.0, 1.0]:
		m("beam").box(p + Vector3(sx * 0.5, 0.22, 0), Vector3(0.07, 0.44, 0.3))
		m("beam").box(p + Vector3(sx * 0.5, 0.6, -0.16), Vector3(0.06, 0.34, 0.05))
	_col(p + Vector3(0, 0.3, 0), Vector3(1.2, 0.6, 0.4))
	# поленница и колода с топором у правой стены
	_log_pile(Vector3(_hx + 0.55, 0.0, -0.9), 4, 0.6)
	_log_pile(Vector3(_hx + 0.55, 0.0, -0.25), 3, 0.6)
	m("beam").box(Vector3(_hx + 0.55, 0.9, -0.55), Vector3(1.1, 0.06, 1.6), Vector3(0, 0, -0.35))
	_col(Vector3(_hx + 0.55, 0.45, -0.55), Vector3(1.0, 0.9, 1.4))
	var cb := Vector3(_hx + 0.8, 0, 1.2)
	m("wood").cyl(cb, cb + Vector3(0, 0.45, 0), 0.22, 0.2, 9)
	m("wood").strut(cb + Vector3(-0.05, 0.47, 0.05), cb + Vector3(0.3, 0.78, 0.25), 0.03)
	m("steel").box(cb + Vector3(-0.04, 0.5, 0.02), Vector3(0.14, 0.08, 0.025), Vector3(0, 0.6, 0.7))
	_col(cb + Vector3(0, 0.22, 0), Vector3(0.44, 0.45, 0.44))
	_inst(_decor_parent, "RainBarrel", _shared("barrel", mesh_barrel), T(Vector3(-_hx + 0.15, 0, -_hz - 0.45), 0.4))
	_col(Vector3(-_hx + 0.15, 0.5, -_hz - 0.45), Vector3(0.7, 1.0, 0.7))
	# дорожка из плоских камней
	for k in 4:
		var q := Vector3(rng.randf_range(-0.15, 0.15), 0.02, _hz + 1.1 + k * 0.6)
		m("stone").cyl(q, q + Vector3(0, 0.04, 0), rng.randf_range(0.22, 0.28), -1.0, 7)


func _decor_townhouse() -> void:
	_set_floor(0)
	# верёвка для белья между стеной и столбом
	var post := Vector3(_hx + 2.4, 0, 0.6)
	m("beam").cyl(post, post + Vector3(0, 2.3, 0), 0.06, 0.05, 7)
	m("beam").box(post + Vector3(0, 2.2, 0), Vector3(0.08, 0.08, 0.5))
	_col(post + Vector3(0, 1.15, 0), Vector3(0.12, 2.3, 0.12))
	var a := Vector3(_hx + 0.05, 2.25, 0.6)
	var bpt := post + Vector3(0, 2.2, 0)
	var pts := sag_line(a, bpt, 0.18, 20)
	m("rope").tube(pts, 0.008, 4)
	var cloths := [["canvas", 0.12, 0.33, 0.7], ["cloth_red", 0.42, 0.6, 0.55], ["cloth_blue", 0.68, 0.9, 0.8]]
	for cl in cloths:
		var t0: float = cl[1]
		var t1: float = cl[2]
		var drop: float = cl[3]
		var grid: Array = []
		for i in 5:
			var row := PackedVector3Array()
			for k in 7:
				var t := lerpf(t0, t1, k / 6.0)
				var fi := t * 20.0
				var idx := mini(int(fi), 19)
				var q: Vector3 = pts[idx].lerp(pts[idx + 1], fi - idx)
				row.append(q + Vector3(0, -drop * i / 4.0, 0.03 * sin(k * 1.3 + i)))
			grid.append(row)
		m(String(cl[0])).sheet(grid)
		for k in [t0 + 0.01, t1 - 0.01]:
			var fi: float = k * 20.0
			var idx := mini(int(fi), 19)
			var q: Vector3 = pts[idx].lerp(pts[idx + 1], fi - idx)
			m("wood").box(q + Vector3(0, -0.02, 0), Vector3(0.02, 0.07, 0.03))
	# бочка и ящики
	_inst(_decor_parent, "Barrel", _shared("barrel", mesh_barrel), T(Vector3(-_hx + 0.5, 0.0, _hz + 0.55), 0.9))
	_col(Vector3(-_hx + 0.5, 0.5, _hz + 0.55), Vector3(0.7, 1.0, 0.7))
	_inst(_decor_parent, "Crate_01", _shared("crate", func() -> ArrayMesh: return mesh_crate(Vector3(0.8, 0.8, 0.8), "crate")), T(Vector3(_hx + 0.6, 0, -1.4), 0.3))
	_inst(_decor_parent, "Crate_02", _shared("crate_small", func() -> ArrayMesh: return mesh_crate(Vector3(0.6, 0.55, 0.6), "crate_small")), T(Vector3(_hx + 0.55, 0.8, -1.45), -0.2))
	_col(Vector3(_hx + 0.6, 0.65, -1.4), Vector3(0.85, 1.3, 0.85))
	# крыльцо: ступени уже есть, добавим коврик и горшок с цветами
	var b: float = cfg["base"]
	m("cloth_red").box(Vector3(-1.1, b + 0.006, _hz + 0.3), Vector3(0.8, 0.012, 0.45))
	var pot := Vector3(-0.2, 0, _hz + 0.4)
	m("clay").loft([rg(0, 0.14, -1, pot.x, pot.z), rg(0.3, 0.19, -1, pot.x, pot.z), rg(0.32, 0.17, -1, pot.x, pot.z)], 8, {"cap_bottom": true, "cap_top": true})
	for k in 5:
		var q := pot + Vector3(rng.randf_range(-0.1, 0.1), 0.35 + rng.randf_range(0.0, 0.15), rng.randf_range(-0.1, 0.1))
		sphere("leaves", q, 0.1, 6, 4)
	sphere("flower_yellow", pot + Vector3(0.03, 0.55, 0.06), 0.05, 6, 3)
	sphere("flower_red", pot + Vector3(-0.07, 0.5, -0.04), 0.05, 6, 3)


func _net_lattice(a: Vector3, b: Vector3, drop: float, out: Vector3) -> void:
	var f := func(u: float, v: float) -> Vector3:
		return a.lerp(b, u) + Vector3(0, -v * drop - 0.15 * sin(PI * u) * (1.0 - v * 0.5), 0) + out * sin(PI * v) * sin(PI * u)
	var n := 9
	for k in range(-n + 1, n):
		var line := PackedVector3Array()
		var u0 := maxf(0.0, float(k) / n)
		var u1 := minf(1.0, 1.0 + float(k) / n)
		for s in 11:
			var u := lerpf(u0, u1, s / 10.0)
			line.append(f.call(u, u - float(k) / n))
		m("net").tube(line, 0.007, 3)
	for k in range(1, 2 * n):
		var line := PackedVector3Array()
		var u0 := maxf(0.0, float(k) / n - 1.0)
		var u1 := minf(1.0, float(k) / n)
		for s in 11:
			var u := lerpf(u0, u1, s / 10.0)
			line.append(f.call(u, float(k) / n - u))
		m("net").tube(line, 0.007, 3)


func _decor_fisher() -> void:
	_set_floor(0)
	var b: float = cfg["base"]
	# крыльцо-настил перед домом
	mw("floor").box(Vector3(0, b - 0.06, _hz + 0.8), Vector3(_hx * 2 + 0.2, 0.12, 1.4), Vector3.ZERO, 1.0, 0)
	_col(Vector3(0, b - 0.06, _hz + 0.8), Vector3(_hx * 2 + 0.2, 0.12, 1.4))
	for sx in [-1.0, 1.0]:
		m("beam").box(Vector3(sx * (_hx - 0.05), (b - 0.12) * 0.5, _hz + 1.4), Vector3(0.18, b - 0.12, 0.18))
	# стойка для сушки сети
	var x := -_hx - 1.0
	for z in [-1.2, 1.2]:
		m("beam").cyl(Vector3(x, 0, z), Vector3(x, 2.2, z), 0.06, 0.05, 7)
		_col(Vector3(x, 1.1, z), Vector3(0.12, 2.2, 0.12))
	m("beam").cyl(Vector3(x, 2.12, -1.4), Vector3(x, 2.12, 1.4), 0.045, 0.045, 7)
	_net_lattice(Vector3(x + 0.04, 2.08, -1.15), Vector3(x + 0.04, 2.08, 1.15), 1.5, Vector3(0.12, 0, 0))
	for k in 5:
		var q := Vector3(x + 0.06, 2.0 - rng.randf_range(0.0, 0.08), -1.0 + k * 0.5)
		m("wood").cyl(q, q + Vector3(0, -0.12, 0), 0.04, 0.04, 6)
	# вёсла у стены
	for k in 2:
		var bot := Vector3(-1.85 + k * 0.28, b, _hz + 0.45)
		var tp := Vector3(-1.75 + k * 0.32, b + 2.25, _hz + 0.05)
		m("wood").cyl(bot, tp, 0.03, 0.03, 6)
		m("wood").strut(bot + (tp - bot) * 0.04, bot + (tp - bot) * 0.3, 0.03, 0.16)
	# поплавки на верёвке по правой стене
	var r0 := Vector3(_hx + 0.05, 2.3, 1.2)
	var r1 := Vector3(_hx + 0.05, 2.3, -1.2)
	var fpts := sag_line(r0, r1, 0.4, 12)
	m("rope").tube(fpts, 0.012, 4)
	for k in [3, 6, 9]:
		var q: Vector3 = fpts[k] + Vector3(0.12, -0.14, 0)
		sphere("cloth_red", q + Vector3(0, 0.05, 0), 0.13, 8, 3, 0.4)
		sphere("canvas", q - Vector3(0, 0.03, 0), 0.13, 8, 3, 0.6)
	# ящики, бочка, бухта верёвки
	_inst(_decor_parent, "Barrel", _shared("barrel", mesh_barrel), T(Vector3(_hx - 0.4, b, _hz + 0.85), 0.3))
	_col(Vector3(_hx - 0.4, b + 0.5, _hz + 0.85), Vector3(0.7, 1.0, 0.7))
	_inst(_decor_parent, "Crate", _shared("crate_small", func() -> ArrayMesh: return mesh_crate(Vector3(0.6, 0.55, 0.6), "crate_small")), T(Vector3(-_hx + 0.5, b, _hz + 0.9), -0.3))
	_col(Vector3(-_hx + 0.5, b + 0.27, _hz + 0.9), Vector3(0.6, 0.55, 0.6))
	_inst(_decor_parent, "RopeCoil", _shared("rope_coil", mesh_rope_coil), T(Vector3(-0.3, b, _hz + 1.0), 1.2, 0.9))


# ---------------------------------------------------------------- сохранение

func _save_shared_resources() -> Error:
	for sub in ["textures", "materials", "meshes", "export"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(VDIR + sub))
	for k in textures:
		var err := _save_res(textures[k], VDIR + "textures/%s.res" % k)
		if err != OK:
			return err
	for k in mats:
		var err := _save_res(mats[k], VDIR + "materials/%s.tres" % k)
		if err != OK:
			return err
	return OK


func save_house(root: Node3D) -> Error:
	for k in meshes:
		if _saved.has(k):
			continue
		var err := _save_res(meshes[k], VDIR + "meshes/%s.res" % k)
		if err != OK:
			return err
		_saved[k] = true
	_set_owner(root, root)
	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err != OK:
		return err
	err = ResourceSaver.save(ps, VDIR + root.name + ".tscn")
	if err != OK:
		return err
	return export_glb(ProjectSettings.globalize_path(VDIR + "export/" + root.name + ".glb"))

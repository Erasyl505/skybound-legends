extends "res://game/tools/fi_base.gd"
## Игровой слой Первого острова (поверх исходной сцены, которая не меняется):
##  • деревня: ящики с цветами под окнами, фонари и ступени у дверей, тёплый свет в окнах, дым из труб,
##    резные навершия крыш, зелень у стен, предметы по назначению зданий, балкон, дворик, разрушенный дом;
##  • площадь с фонтаном-ориентиром, скамьями, фонарями, клумбами, лавками и знамёнами;
##  • вход к Королю-Скелету: новые огромные створки с засовом и шестернями, статуи, колонны, факелы, надпись;
##  • колизей: Древний Каменный Колосс, решётки, колонны для тарана, мох, корни, плющ, пыль; награда — Сердце Колосса;
##  • тайные Великие врата у восточного водопада: скальный массив, три алтаря-гнезда, цепи, засовы, подсказки;
##  • атмосфера: далёкие парящие острова с водопадами, листья на ветру.

const ISLAND_SCENE := "res://First_Island_Floating_Village.tscn"
const SPAWN := Vector3(0, 24.0, 262.0)
const PLAZA := Vector3(-2.0, 24.0, 150.0)
const COL_C := Vector3(-620.0, 50.0, -280.0)
const HG_X := 925.0
const HG_Z := 440.0

var layer: Node3D
var isl: Node3D
var rt: Node3D
var clear := PackedFloat32Array()
var hide := PackedStringArray()
## Двери домов: имя дома → [точка у порога, направление наружу].
var doors := {}
var stats_layer := {}


func build_layer(island: Node3D) -> Node3D:
	isl = island
	layer = Node3D.new()
	layer.name = "GameLayer"
	_runtime()
	_player()
	_village()
	_plaza()
	_villagers()
	_door_life()
	_dungeon_gate()
	_colosseum()
	_hidden_gate()
	_atmosphere()
	flush_collision(layer, "UpgradeCollision")
	_auto_collision()
	print("  island layer: ", stats_layer)
	return layer


func _count(k: String, n: int = 1) -> void:
	stats_layer[k] = int(stats_layer.get(k, 0)) + n


func _clear(x: float, z: float, r: float) -> void:
	clear.append(x)
	clear.append(z)
	clear.append(r)


func _gltf(parent: Node3D, path: String, pos: Vector3, yaw: float, s: float = 1.0) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var n := ps.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	n.name = _uid(path.get_file().get_basename())
	n.position = pos
	n.rotation.y = yaw
	n.scale = Vector3.ONE * s
	parent.add_child(n)
	return n


func _aabb_of(n: Node) -> AABB:
	var box := AABB()
	var first := true
	for c in [n] + n.find_children("*", "VisualInstance3D", true, false):
		if c is VisualInstance3D:
			var b: AABB = (c as VisualInstance3D).global_transform * (c as VisualInstance3D).get_aabb()
			box = b if first else box.merge(b)
			first = false
	return box


func _yaw_of(dir: Vector3) -> float:
	return atan2(dir.x, dir.z)


func _axis(v: Vector3) -> Vector3:
	return Vector3(signf(v.x), 0, 0) if absf(v.x) >= absf(v.z) else Vector3(0, 0, signf(v.z))


# ---------------------------------------------------------------- игрок и «движок» острова

func _runtime() -> void:
	rt = Node3D.new()
	rt.name = "Runtime"
	rt.set_script(load(SDIR + "volcano_dungeon.gd"))
	rt.set("everywhere", true)
	rt.set("keep_lighting", true)
	rt.set("player_max_hp", 120.0)
	rt.set("player_damage", 24.0)
	rt.set("die_text", "Вы пали… и очнулись у последнего места отдыха.")
	rt.set("hazard_text", "")
	layer.add_child(rt)
	var cps := _node(rt, "Checkpoints")
	_marker(cps, "Entrance", SPAWN + Vector3(0, 0.3, 0), 0.0)
	_checkpoint(cps, "CP_Colosseum", COL_C + Vector3(62, 0, 0), Vector3(8, 6, 14), "Древний колизей")
	_checkpoint(cps, "CP_DungeonGate", Vector3(40, 76, -372), Vector3(30, 8, 16), "Врата Короля-Скелета")
	var markers := _node(layer, "SpawnPoints")
	_marker(markers, "PlayerSpawn_Dungeon_Return", Vector3(40, 76.1, -386), PI)
	_marker(markers, "Colosseum_Spawn", COL_C + Vector3(60, 0.1, 0), PI * 0.5)


func _checkpoint(parent: Node3D, name: String, pos: Vector3, size: Vector3, title: String) -> Area3D:
	var a := Area3D.new()
	a.name = name
	a.position = pos + Vector3(0, size.y * 0.5, 0)
	a.collision_layer = 0
	a.collision_mask = 1
	a.monitorable = false
	a.add_to_group("dungeon_checkpoint", true)
	a.set_meta("title", title)
	_box_shape(a, "Shape", Vector3.ZERO, size)
	parent.add_child(a)
	return a


func _player() -> void:
	_hero_player(layer, SPAWN + Vector3(0, 0.1, 0))


# ---------------------------------------------------------------- деревня

const IMPORTANT := ["Tavern_The_Last_Lantern", "Auction_House", "General_Store", "Smithy_Workshop", "Militia_Barracks",
	"North_Watch_Hall", "Healer_House", "Grain_Warehouse", "Carpenter_Workshop", "Storehouse_East", "Stable_Barn"]


func _village() -> void:
	var g := _node(layer, "VillageUpgrade")
	var lamps := _node(g, "DoorLanterns")
	var inside := _node(g, "WindowLight")
	var smoke := _node(g, "ChimneySmoke")
	var fb_mesh := _shared("fi_flower_box", _mesh_flower_box)
	var lantern := _shared("fi_lantern", _mesh_lantern)
	var finial := _shared("fi_finial", _mesh_finial)
	var step := _shared("fi_step", _mesh_step)
	var deco := _node(g, "Details")
	var bset := isl.get_node("Village/Buildings")
	for b in bset.get_children():
		var bn := String(b.name)
		var B := _aabb_of(b)
		var c := B.get_center()
		var base := B.position.y
		var h := absi(bn.hash())
		var shutters := {}
		for mnode in b.get_children():
			var mn := String(mnode.name)
			if mn.begins_with("shut_"):
				shutters[mn.substr(5)] = true
		var door_out := Vector3.ZERO
		var door_c := Vector3.ZERO
		for mnode in b.get_children():
			var n := mnode as Node3D
			if n == null:
				continue
			var mn := String(n.name)
			var gb := n.global_basis
			var out := gb.z.normalized()
			var along := gb.x.normalized()
			var o := n.global_position
			if mn.begins_with("win_"):
				var key := mn.substr(4)
				var floor_i := int(key.split("_")[1]) if key.split("_").size() > 2 else 0
				var wh := absi((bn + mn).hash())
				var want := (floor_i == 0 and wh % 3 != 0) or (floor_i > 0 and wh % 4 == 0)
				if want and not shutters.has(key):
					_inst(deco, _uid("FlowerBox"), fb_mesh, Transform3D(Basis(Vector3.UP, _yaw_of(out)), o + out * 0.5 + Vector3(0, 0.83, 0)))
					_count("flower_boxes")
			elif mn == "door_front":
				var da := _aabb_of(n)
				door_c = da.get_center()
				door_out = _axis(door_c - c)
				if door_out == Vector3.ZERO:
					door_out = Vector3(0, 0, 1)
				var dalong := Vector3.UP.cross(door_out)
				var foot := Vector3(door_c.x, base, door_c.z)
				doors[bn] = [foot, door_out]
				_inst(deco, _uid("Step"), step, Transform3D(Basis(Vector3.UP, _yaw_of(door_out)), foot + door_out * 0.55))
				_wc(foot + door_out * 0.55 + Vector3(0, 0.1, 0), Vector3(1.8, 0.2, 0.8), Basis(Vector3.UP, _yaw_of(door_out)))
				var lp := foot + dalong * 1.05 + Vector3(0, 2.35, 0) + door_out * 0.12
				_inst(lamps, _uid("Lantern"), lantern, Transform3D(Basis(Vector3.UP, _yaw_of(door_out)), lp))
				_omni(lamps, lp + door_out * 0.48 + Vector3(0, -0.2, 0), Color(1.0, 0.72, 0.42), 1.3, 7.5, 140.0)
				_count("door_lanterns")
			elif mn.begins_with("gable_") and (bn in IMPORTANT or h % 3 == 0):
				var ga := _aabb_of(n)
				var gc := ga.get_center()
				_inst(deco, _uid("Finial"), finial, Transform3D(Basis(Vector3.UP, _yaw_of(out)), Vector3(gc.x, B.end.y - 0.35, gc.z) + out * 0.2))
				_count("finials")
			elif mn == "chimney" and h % 2 == 0:
				var ca := _aabb_of(n)
				_fx(smoke, "smoke", Vector3(ca.get_center().x, ca.end.y + 0.3, ca.get_center().z), 0.45, 5, 7.0, 220.0)
				_count("chimney_smoke")
		# тёплый свет внутри — окна светятся
		_omni(inside, Vector3(c.x, base + 1.7, c.z), Color(1.0, 0.68, 0.38), 0.9 if bn in IMPORTANT else 0.7, maxf(4.0, minf(B.size.x, B.size.z) * 0.62), 130.0)
		# зелень у задней стены
		if door_out != Vector3.ZERO:
			_wall_greenery(deco, B, -door_out, h)
		_purpose(deco, bn, B, door_out, door_c)
	_balcony(deco, isl.get_node("Village/Buildings/House_Rook"))
	_courtyard(deco)
	_damaged_house(deco)
	_wm(deco, "VillageDetailMesh", _draw_village_details)


func _wall_greenery(parent: Node3D, B: AABB, out: Vector3, h: int) -> void:
	var c := B.get_center()
	var along := Vector3.UP.cross(out)
	var half_len := absf(along.dot(B.size)) * 0.5
	var half_dep := absf(out.dot(B.size)) * 0.5
	var names := ["Bush_Common.gltf", "Bush_Common_Flowers.gltf", "Flower_3_Group.gltf", "Flower_4_Group.gltf", "Plant_7.gltf", "Fern_1.gltf"]
	for k in 3:
		var t := -0.7 + 0.7 * k + 0.1 * sin(h + k)
		var p := Vector3(c.x, B.position.y, c.z) + out * (half_dep + 0.7) + along * (t * half_len)
		var y := ground_y(p.x, p.z, B.position.y + 2.0, B.position.y - 3.0)
		if y < B.position.y - 1.5:
			continue
		_gltf(parent, "res://assets/nature/glTF/" + names[(h + k) % names.size()], Vector3(p.x, y, p.z), float(h % 7) + k, 0.9 + 0.1 * (k % 2))
		_count("wall_plants")


## Предметы по назначению здания — у боковой стены (не у двери).
func _purpose(parent: Node3D, bn: String, B: AABB, door_out: Vector3, door_c: Vector3) -> void:
	if door_out == Vector3.ZERO:
		return
	var c := B.get_center()
	var side := Vector3.UP.cross(door_out)
	var p := Vector3(c.x, B.position.y, c.z) + side * (absf(side.dot(B.size)) * 0.5 + 1.6)
	var yaw := _yaw_of(-side)
	var kind := ""
	if bn.begins_with("Smithy"):
		kind = "smithy"
	elif bn.begins_with("Carpenter"):
		kind = "carpenter"
	elif bn.begins_with("Grain") or bn.begins_with("Storehouse") or bn.begins_with("Stable"):
		kind = "storage"
	elif bn.begins_with("Healer"):
		kind = "healer"
	elif bn.begins_with("Tavern"):
		kind = "tavern"
	elif bn.begins_with("General_Store") or bn.begins_with("Auction"):
		kind = "shop"
	elif bn.contains("Guard") or bn.contains("Barracks") or bn.contains("Watch"):
		kind = "guard"
	else:
		return
	var y := ground_y(p.x, p.z, B.position.y + 3.0, B.position.y - 3.0)
	if y < B.position.y - 1.0:
		return
	p.y = y
	var n := _node(parent, "Purpose_" + bn, "", p, yaw)
	match kind:
		"smithy":
			_mesh_node(n, "Forge", _draw_forge)
			_omni(n, Vector3(0, 1.1, 0.4), Color(1.0, 0.45, 0.15), 2.0, 6.0)
			_fx(n, "embers", Vector3(0, 1.2, 0.4), 0.4, 10, 1.5, 120.0)
			_wcs(n, Vector3(0, 0.6, 0), Vector3(3.6, 1.2, 1.6))
		"carpenter":
			_mesh_node(n, "Lumber", _draw_lumber)
			_wcs(n, Vector3(0, 0.6, 0), Vector3(3.8, 1.2, 1.8))
		"storage":
			_mesh_node(n, "Goods", _draw_goods)
			_wcs(n, Vector3(0, 0.6, 0), Vector3(3.6, 1.2, 1.6))
			_gltf(n, "res://assets/village/glTF/Prop_Wagon.gltf", Vector3(-4.5, 0, 1.0), 0.4, 1.0)
		"healer":
			_mesh_node(n, "Herbs", _draw_herbs)
			_wcs(n, Vector3(0, 0.8, 0), Vector3(3.0, 1.6, 1.0))
		"tavern":
			_mesh_node(n, "Terrace", _draw_terrace)
			_wcs(n, Vector3(0, 0.45, 0), Vector3(4.6, 0.9, 2.4))
			_omni(n, Vector3(0, 2.6, 0), Color(1.0, 0.7, 0.4), 1.6, 8.0)
		"shop":
			_mesh_node(n, "Stall", func() -> void: _draw_stall("cloth_blue"))
			_wcs(n, Vector3(0, 0.5, 0), Vector3(3.2, 1.0, 1.4))
		"guard":
			_mesh_node(n, "Training", _draw_training)
			_wcs(n, Vector3(0, 0.9, 0), Vector3(3.6, 1.8, 0.9))
	_count("purpose_" + kind)


## Коллизия-коробка в локальных координатах узла n (учитывая его поворот).
func _wcs(n: Node3D, center: Vector3, size: Vector3) -> void:
	var t := Transform3D(Basis(Vector3.UP, n.rotation.y), n.position)
	var shape := BoxShape3D.new()
	shape.size = size
	wshapes.append([t * Transform3D(Basis.IDENTITY, center), shape])


func _draw_forge() -> void:
	m("stone").box(Vector3(-0.8, 0.5, 0), Vector3(1.6, 1.0, 1.2))
	m("ember").box(Vector3(-0.8, 1.02, 0), Vector3(1.1, 0.06, 0.8))
	m("charcoal").box(Vector3(-0.8, 1.05, 0), Vector3(1.0, 0.05, 0.7))
	m("stone_dark").box(Vector3(-0.8, 2.2, -0.3), Vector3(1.0, 2.4, 0.6))
	m("iron").cyl(Vector3(0.9, 0.0, 0), Vector3(0.9, 0.55, 0), 0.25, 0.3, 8)
	m("iron").box(Vector3(0.9, 0.7, 0), Vector3(0.8, 0.22, 0.32))
	m("iron").box(Vector3(1.35, 0.72, 0), Vector3(0.25, 0.14, 0.18))
	m("wood").box(Vector3(1.6, 0.4, 0.4), Vector3(0.5, 0.8, 0.5))
	m("steel").box(Vector3(1.6, 0.95, 0.4), Vector3(0.06, 0.6, 0.12), Vector3(0.2, 0, 0.3))
	m("wood").cyl(Vector3(0.2, 0.0, 0.55), Vector3(0.2, 0.5, 0.55), 0.3, 0.32, 10)
	m("dark_water").cyl(Vector3(0.2, 0.46, 0.55), Vector3(0.2, 0.48, 0.55), 0.27, 0.27, 10)


func _draw_lumber() -> void:
	for k in 7:
		var row := k / 3
		var x := (k % 3) * 0.42 - 0.42 + row * 0.2
		m("wood").cyl(Vector3(x - 1.0, 0.2 + row * 0.38, -0.9), Vector3(x - 1.0, 0.2 + row * 0.38, 0.9), 0.2, 0.2, 8)
	for k in 6:
		m("planks").box(Vector3(1.2, 0.06 + k * 0.08, 0), Vector3(1.0, 0.06, 2.2), Vector3(0, 0.02 * k, 0))
	# козлы для пилки
	for sx: float in [-0.5, 0.5]:
		m("wood").box(Vector3(0.0 + sx, 0.45, 1.6), Vector3(0.08, 0.9, 0.08), Vector3(0, 0, 0.3 * signf(sx)))
	m("wood").box(Vector3(0.0, 0.85, 1.6), Vector3(1.4, 0.1, 0.12))
	m("planks").box(Vector3(0.0, 0.93, 1.6), Vector3(1.8, 0.05, 0.3))


func _draw_goods() -> void:
	_crate(Vector3(-1.2, 0.45, 0), 0.9, 0.1)
	_crate(Vector3(-0.2, 0.4, 0.1), 0.8, 0.4)
	_crate(Vector3(-0.8, 1.25, 0.05), 0.7, 0.2)
	_barrel(Vector3(0.9, 0.0, 0.0))
	_barrel(Vector3(1.6, 0.0, 0.3))
	_sack(Vector3(0.4, 0.0, 0.6))
	_sack(Vector3(1.2, 0.0, 0.8))
	m("thatch").box(Vector3(2.6, 0.45, 0), Vector3(1.2, 0.9, 0.9), Vector3(0, 0.2, 0))
	m("rope").box(Vector3(2.6, 0.45, 0), Vector3(1.22, 0.06, 0.92), Vector3(0, 0.2, 0))


func _draw_herbs() -> void:
	for sx: float in [-1.3, 1.3]:
		m("wood").box(Vector3(sx, 0.9, 0), Vector3(0.1, 1.8, 0.1))
	m("wood").box(Vector3(0, 1.75, 0), Vector3(2.8, 0.08, 0.08))
	for k in 9:
		var x := -1.1 + k * 0.275
		m("rope").box(Vector3(x, 1.6, 0), Vector3(0.02, 0.25, 0.02))
		m("leaves" if k % 2 == 0 else "flower_violet").box(Vector3(x, 1.38, 0), Vector3(0.18, 0.32, 0.14), Vector3(0, k, 0))
	for k in 4:
		m("clay").cyl(Vector3(-1.0 + k * 0.6, 0.0, 0.55), Vector3(-1.0 + k * 0.6, 0.35, 0.55), 0.16, 0.2, 8)
		m("leaves").box(Vector3(-1.0 + k * 0.6, 0.45, 0.55), Vector3(0.28, 0.22, 0.28), Vector3(0, k, 0))


func _draw_terrace() -> void:
	for k in 2:
		var x := -1.2 + k * 2.4
		m("wood").box(Vector3(x, 0.75, 0), Vector3(1.6, 0.08, 0.9))
		for sx: float in [-0.65, 0.65]:
			m("wood").box(Vector3(x + sx, 0.37, 0), Vector3(0.08, 0.74, 0.7))
		for sz: float in [-0.75, 0.75]:
			m("planks").box(Vector3(x, 0.45, sz), Vector3(1.5, 0.06, 0.3))
			m("wood").box(Vector3(x, 0.22, sz), Vector3(1.3, 0.44, 0.06))
		m("clay").cyl(Vector3(x - 0.3, 0.79, 0.1), Vector3(x - 0.3, 0.95, 0.1), 0.06, 0.07, 8)
		m("wood").cyl(Vector3(x + 0.3, 0.79, -0.1), Vector3(x + 0.3, 0.92, -0.1), 0.05, 0.05, 8)
	# столб с фонарями на верёвке
	m("wood").box(Vector3(2.6, 1.5, 0.8), Vector3(0.14, 3.0, 0.14))
	m("lantern_glow").box(Vector3(2.6, 2.8, 0.95), Vector3(0.22, 0.3, 0.22))


func _draw_stall(cloth: String) -> void:
	m("wood").box(Vector3(0, 0.85, 0), Vector3(2.8, 0.1, 1.1))
	m("planks").box(Vector3(0, 0.45, 0.5), Vector3(2.8, 0.8, 0.05))
	for sx: float in [-1.35, 1.35]:
		for sz: float in [-0.5, 0.5]:
			m("wood").box(Vector3(sx, 1.2, sz), Vector3(0.1, 2.4, 0.1))
	var rows: Array = []
	for i in 3:
		var row := PackedVector3Array()
		for k in 5:
			row.append(Vector3(-1.5 + k * 0.75, 2.5 - i * 0.12 + 0.05 * sin(k * 2.0), -0.7 + i * 0.8))
		rows.append(row)
	m(cloth).sheet(rows)
	var fruit := ["flower_red", "flower_yellow", "gem_green"]
	for k in 12:
		sphere(fruit[k % 3], Vector3(-1.1 + (k % 6) * 0.42, 0.98, -0.2 + (k / 6) * 0.3), 0.1, 6, 4)
	_crate(Vector3(1.8, 0.35, 0.3), 0.7, 0.2)


func _draw_training() -> void:
	for k in 2:
		var x := -1.0 + k * 2.0
		m("wood").box(Vector3(x, 0.9, 0), Vector3(0.12, 1.8, 0.12))
		m("wood").box(Vector3(x, 1.35, 0), Vector3(1.0, 0.1, 0.1))
		m("canvas").cyl(Vector3(x, 0.9, 0), Vector3(x, 1.6, 0), 0.25, 0.22, 8)
		sphere("canvas", Vector3(x, 1.8, 0), 0.18, 8, 5)
	call("_draw_weapon_rack_at", Vector3(0, 0, -0.6))


func _draw_weapon_rack_at(p: Vector3) -> void:
	m("wood").box(p + Vector3(0, 1.2, 0), Vector3(1.6, 0.08, 0.1))
	m("wood").box(p + Vector3(0, 0.3, 0), Vector3(1.6, 0.08, 0.1))
	for sx: float in [-0.75, 0.75]:
		m("wood").box(p + Vector3(sx, 0.7, 0), Vector3(0.08, 1.4, 0.08))
	for k in 4:
		m("steel").box(p + Vector3(-0.5 + k * 0.33, 0.85, 0.06), Vector3(0.05, 1.3, 0.02))
		m("leather").box(p + Vector3(-0.5 + k * 0.33, 0.3, 0.06), Vector3(0.06, 0.2, 0.04))


func _balcony(parent: Node3D, house: Node) -> void:
	# House_Rook: фасад на x = 5, наружу −X, второй этаж с 27.45 м
	var g := _node(parent, "Balcony_HouseRook", "", Vector3(4.95, 27.45, 201.0), -PI * 0.5)
	_mesh_node(g, "Mesh", func() -> void:
		m("planks").box(Vector3(0, 0.0, 0.8), Vector3(6.2, 0.16, 1.6))
		m("wood").box(Vector3(0, -0.12, 1.55), Vector3(6.2, 0.14, 0.12))
		for k in 13:
			var x := -3.0 + k * 0.5
			m("wood").box(Vector3(x, 0.5, 1.55), Vector3(0.07, 0.9, 0.07))
		m("wood").box(Vector3(0, 0.98, 1.55), Vector3(6.3, 0.1, 0.14))
		for sx: float in [-3.0, -0.0, 3.0]:
			m("wood").box(Vector3(sx, 0.5, 0.05), Vector3(0.12, 0.9, 0.12))
			m("wood").box(Vector3(sx, -0.7, 0.75), Vector3(0.12, 0.12, 1.7), Vector3(-0.75, 0, 0))
		for k in 4:
			m("clay").cyl(Vector3(-2.4 + k * 1.6, 0.08, 1.3), Vector3(-2.4 + k * 1.6, 0.4, 1.3), 0.15, 0.18, 8)
			m("leaves").box(Vector3(-2.4 + k * 1.6, 0.5, 1.3), Vector3(0.32, 0.25, 0.32), Vector3(0, k, 0))
			sphere("flower_red" if k % 2 == 0 else "flower_violet", Vector3(-2.4 + k * 1.6, 0.66, 1.3), 0.12, 6, 4)
		# навес над балконом
		var rows: Array = []
		for i in 3:
			var row := PackedVector3Array()
			for k in 4:
				row.append(Vector3(-3.2 + k * 2.13, 2.7 - i * 0.35, 0.0 + i * 0.85))
			rows.append(row)
		m("shingle").sheet(rows)
		for sx: float in [-3.0, 3.0]:
			m("wood").box(Vector3(sx, 1.6, 1.55), Vector3(0.1, 2.0, 0.1))
	)
	_count("balcony")


func _courtyard(parent: Node3D) -> void:
	# Дом лекаря (x −14…−3.8, z 245…255): дворик к западу — низкая каменная ограда, грядки, скамья, деревце.
	var y := ground_y(-19.0, 250.0, 40.0, 0.0)
	var g := _node(parent, "Courtyard_Healer", "", Vector3(-19.0, y, 250.0), 0.0)
	_mesh_node(g, "Mesh", func() -> void:
		for seg: Array in [[Vector3(-5, 0, -6), Vector3(5, 0, -6)], [Vector3(-5, 0, 6), Vector3(5, 0, 6)], [Vector3(-5, 0, -6), Vector3(-5, 0, -1.4)], [Vector3(-5, 0, 1.4), Vector3(-5, 0, 6)]]:
			var a: Vector3 = seg[0]
			var b: Vector3 = seg[1]
			var mid := (a + b) * 0.5
			var size := (b - a).abs() + Vector3(0.6, 0, 0.6)
			m("stone").box(mid + Vector3(0, 0.45, 0), Vector3(size.x, 0.9, size.z))
			m("moss").box(mid + Vector3(0, 0.92, 0), Vector3(size.x - 0.1, 0.05, size.z - 0.1))
		for k in 3:
			m("soil").box(Vector3(-2.5 + k * 2.5, 0.15, 3.5), Vector3(1.8, 0.3, 2.4))
			for j in 6:
				m("leaves").box(Vector3(-3.1 + k * 2.5 + (j % 3) * 0.6, 0.4, 2.8 + (j / 3) * 1.2), Vector3(0.3, 0.3, 0.3), Vector3(0, j, 0))
		m("planks").box(Vector3(0, 0.45, -4.6), Vector3(2.0, 0.08, 0.5))
		for sx: float in [-0.8, 0.8]:
			m("wood").box(Vector3(sx, 0.22, -4.6), Vector3(0.1, 0.44, 0.45))
		m("stone").cyl(Vector3(2.5, 0, -2.5), Vector3(2.5, 0.7, -2.5), 0.9, 1.0, 10)
		m("dark_water").cyl(Vector3(2.5, 0.66, -2.5), Vector3(2.5, 0.68, -2.5), 0.75, 0.75, 10)
	)
	for seg: Array in [[Vector3(0, 0.45, -6), Vector3(10.6, 0.9, 0.6)], [Vector3(0, 0.45, 6), Vector3(10.6, 0.9, 0.6)], [Vector3(-5, 0.45, -3.7), Vector3(0.6, 0.9, 4.6)], [Vector3(-5, 0.45, 3.7), Vector3(0.6, 0.9, 4.6)]]:
		_wcs(g, seg[0], seg[1])
	_gltf(g, "res://assets/nature/glTF/CommonTree_3.gltf", Vector3(-2.5, 0, -2.5), 0.4, 0.55)
	_clear(-19.0, 250.0, 6.5)
	_count("courtyard")


func _damaged_house(parent: Node3D) -> void:
	# House_Kell (окраина) — пострадал при нападении: обломки, упавшие балки, брезент, сломанный забор, копоть.
	var B := _aabb_of(isl.get_node("Village/Buildings/House_Kell"))
	var c := B.get_center()
	var g := _node(parent, "Damaged_HouseKell", "", Vector3(c.x, B.position.y, c.z), 0.0)
	_mesh_node(g, "Mesh", func() -> void:
		rng.seed = 881
		for k in 10:
			var p := Vector3(-B.size.x * 0.5 - 1.2 - rng.randf() * 1.5, 0.15, -3.0 + k * 0.65)
			m("stone" if k % 2 == 0 else "plaster").box(p, Vector3(0.5, 0.3, 0.4) * rng.randf_range(0.6, 1.4), Vector3(rng.randf(), rng.randf() * 3.0, 0))
		for k in 3:
			m("wood").box(Vector3(-B.size.x * 0.5 - 1.0, 1.2, -1.5 + k * 1.4), Vector3(0.22, 0.22, 3.4), Vector3(0.9, 0.2 * k, 0))
		for k in 5:
			m("wood").box(Vector3(-B.size.x * 0.5 - 3.0, 0.5, -4 + k * 1.6), Vector3(0.1, 1.0 - (k % 2) * 0.5, 0.1), Vector3(0, 0, 0.3 * (k % 3)))
		m("wood").box(Vector3(-B.size.x * 0.5 - 3.0, 0.3, -1.0), Vector3(0.08, 0.08, 3.0), Vector3(0.6, 0, 0))
	)
	_count("damaged_house")


func _draw_village_details() -> void:
	pass


# ---------------------------------------------------------------- площадь с фонтаном

func _plaza() -> void:
	var g := _node(layer, "VillagePlaza", "", PLAZA, 0.0)
	_mesh_node(g, "Fountain", _draw_fountain)
	_mesh_node(g, "Water", func() -> void:
		m("water_clear").cyl(Vector3(0, 0.62, 0), Vector3(0, 0.66, 0), 3.65, 3.65, 28)
		m("water_clear").cyl(Vector3(0, 2.0, 0), Vector3(0, 2.03, 0), 1.6, 1.6, 20)
	)
	var spray := _motes(g, "Spray", Vector3(0, 3.2, 0), Vector3(0.4, 0.2, 0.4), Color(0.8, 0.9, 1.0, 0.7), 60, 0.12, -6.0, 1.2)
	(spray.process_material as ParticleProcessMaterial).initial_velocity_min = 1.5
	(spray.process_material as ParticleProcessMaterial).initial_velocity_max = 2.4
	(spray.process_material as ParticleProcessMaterial).spread = 35.0
	_wcyl(PLAZA, 0.7, 4.2)
	_wcyl(PLAZA, 3.4, 1.0)
	# скамьи, фонари, клумбы
	for k in 4:
		var a := TAU * k / 4.0 + PI * 0.25
		var d := Vector3(cos(a), 0, sin(a))
		var p := d * 7.0
		_mesh_node(g, _uid("Bench"), _draw_bench, Transform3D(Basis(Vector3.UP, _yaw_of(-d)), p))
		_wcs_at(PLAZA + p + Vector3(0, 0.25, 0), Vector3(1.9, 0.5, 0.6), _yaw_of(-d))
		var lp := Vector3(cos(a + PI * 0.25), 0, sin(a + PI * 0.25)) * 9.0
		_mesh_node(g, _uid("LampPost"), _draw_lamp_post, Transform3D(Basis.IDENTITY, lp))
		_omni(g, lp + Vector3(0, 3.35, 0), Color(1.0, 0.74, 0.45), 1.6, 11.0, 160.0)
		_wcs_at(PLAZA + lp + Vector3(0, 1.6, 0), Vector3(0.35, 3.2, 0.35), 0.0)
		var fp := Vector3(cos(a + PI * 0.25), 0, sin(a + PI * 0.25)) * 5.4
		_mesh_node(g, _uid("FlowerBed"), _draw_flower_bed, Transform3D(Basis(Vector3.UP, a), fp))
	# мостовая — кольцо плит вокруг фонтана
	_mesh_node(g, "Paving", func() -> void:
		# сплошная мощёная площадь: диск брусчатки с каменным бордюром и узором из колец
		m("stone").cyl(Vector3(0, -0.4, 0), Vector3(0, 0.1, 0), 10.5, 10.5, 64)
		m("slate").cyl(Vector3(0, 0.1, 0), Vector3(0, 0.13, 0), 10.5, 10.5, 64)
		m("stone").cyl(Vector3(0, 0.13, 0), Vector3(0, 0.15, 0), 9.6, 9.6, 64)
		m("slate").cyl(Vector3(0, 0.15, 0), Vector3(0, 0.16, 0), 6.2, 6.2, 48)
		m("stone").cyl(Vector3(0, 0.16, 0), Vector3(0, 0.17, 0), 5.6, 5.6, 48)
		for k in 16:
			var a := TAU * k / 16.0
			m("slate").box(Vector3(cos(a) * 7.9, 0.155, sin(a) * 7.9), Vector3(2.9, 0.012, 0.16), Vector3(0, -a + PI * 0.5, 0))
	)
	# рыночные лавки и знамёна у края площади
	var s1 := _node(g, "Stall_East", "", Vector3(12.0, 0, -5.0), -PI * 0.5)
	_mesh_node(s1, "Mesh", func() -> void: _draw_stall("cloth_red"))
	_wcs_at(PLAZA + Vector3(12.0, 0.5, -5.0), Vector3(1.4, 1.0, 3.2), 0.0)
	var s2 := _node(g, "Stall_West", "", Vector3(-12.5, 0, 4.0), PI * 0.5)
	_mesh_node(s2, "Mesh", func() -> void: _draw_stall("cloth_blue"))
	_wcs_at(PLAZA + Vector3(-12.5, 0.5, 4.0), Vector3(1.4, 1.0, 3.2), 0.0)
	for sx: float in [-1.0, 1.0]:
		_mesh_node(g, _uid("Banner"), func() -> void: _draw_banner_pole("cloth_red" if sx < 0 else "cloth_blue"), Transform3D(Basis.IDENTITY, Vector3(sx * 6.5, 0, 12.5)))
		_wcs_at(PLAZA + Vector3(sx * 6.5, 2.5, 12.5), Vector3(0.3, 5.0, 0.3), 0.0)
	_motes(g, "Leaves", Vector3(0, 6, 0), Vector3(14, 4, 14), Color(0.75, 0.8, 0.35, 0.8), 30, 0.12, -0.25, 9.0)
	_clear(PLAZA.x, PLAZA.z, 13.0)
	_count("plaza")


func _wcs_at(center: Vector3, size: Vector3, yaw: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	wshapes.append([Transform3D(Basis(Vector3.UP, yaw), center), shape])


func _draw_fountain() -> void:
	# широкая восьмиугольная чаша, столп с двумя ярусами чаш, резные звери-водомёты
	m("stone").cyl(Vector3(0, 0, 0), Vector3(0, 0.75, 0), 4.2, 4.2, 16)
	m("slate").cyl(Vector3(0, 0.75, 0), Vector3(0, 0.85, 0), 4.35, 4.35, 16)
	m("stone_dark").cyl(Vector3(0, 0.2, 0), Vector3(0, 0.55, 0), 3.8, 3.8, 16)
	m("stone").cyl(Vector3(0, 0.0, 0), Vector3(0, 2.0, 0), 0.75, 0.6, 10)
	m("stone").loft([rg(1.9, 0.5, 0.5), rg(2.0, 1.7, 1.7), rg(2.15, 1.75, 1.75)], 16, {"cap_bottom": true})
	m("stone").cyl(Vector3(0, 2.1, 0), Vector3(0, 3.2, 0), 0.32, 0.28, 10)
	m("stone").loft([rg(3.1, 0.3, 0.3), rg(3.25, 0.85, 0.85), rg(3.35, 0.9, 0.9)], 14, {"cap_bottom": true})
	m("gold").cyl(Vector3(0, 3.35, 0), Vector3(0, 3.6, 0), 0.22, 0.16, 8)
	sphere("gold", Vector3(0, 3.75, 0), 0.2, 8, 5)
	for k in 8:
		var a := TAU * k / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		m("stone").box(d * 4.1 + Vector3(0, 0.95, 0), Vector3(0.5, 0.3, 0.5), Vector3(0, -a, 0))
		m("moss").box(d * 3.95 + Vector3(0, 0.79, 0), Vector3(0.9, 0.03, 0.35), Vector3(0, -a + PI * 0.5, 0))
	for k in 4:
		var a := TAU * k / 4.0 + PI * 0.25
		var d := Vector3(cos(a), 0, sin(a))
		m("stone").box(d * 0.75 + Vector3(0, 1.4, 0), Vector3(0.35, 0.35, 0.5), Vector3(0, -a + PI * 0.5, 0))
		m("stone").box(d * 0.98 + Vector3(0, 1.48, 0), Vector3(0.18, 0.18, 0.3), Vector3(0, -a + PI * 0.5, 0))


func _draw_bench() -> void:
	m("planks").box(Vector3(0, 0.45, 0), Vector3(1.8, 0.07, 0.45))
	m("planks").box(Vector3(0, 0.75, -0.22), Vector3(1.8, 0.35, 0.05), Vector3(-0.15, 0, 0))
	for sx: float in [-0.75, 0.75]:
		m("iron").box(Vector3(sx, 0.22, 0), Vector3(0.06, 0.45, 0.42))
		m("iron").box(Vector3(sx, 0.6, -0.2), Vector3(0.06, 0.4, 0.05))


func _draw_lamp_post() -> void:
	m("stone").box(Vector3(0, 0.2, 0), Vector3(0.5, 0.4, 0.5))
	m("iron").cyl(Vector3(0, 0.4, 0), Vector3(0, 3.1, 0), 0.07, 0.06, 6)
	m("iron").box(Vector3(0, 3.1, 0), Vector3(0.36, 0.06, 0.36))
	m("lantern_glow").cyl(Vector3(0, 3.15, 0), Vector3(0, 3.55, 0), 0.15, 0.15, 6)
	for k in 4:
		var a := TAU * k / 4.0 + PI * 0.25
		m("iron").box(Vector3(cos(a) * 0.16, 3.35, sin(a) * 0.16), Vector3(0.03, 0.42, 0.03))
	m("iron").cyl(Vector3(0, 3.55, 0), Vector3(0, 3.75, 0), 0.22, 0.04, 6)


func _draw_flower_bed() -> void:
	m("stone").box(Vector3(0, 0.15, 0), Vector3(2.0, 0.3, 1.0))
	m("soil").box(Vector3(0, 0.31, 0), Vector3(1.85, 0.04, 0.85))
	var cols := ["flower_red", "flower_yellow", "flower_violet"]
	for k in 14:
		var p := Vector3(-0.8 + (k % 7) * 0.27, 0.42, -0.25 + (k / 7) * 0.5)
		m("leaves").box(p, Vector3(0.16, 0.16, 0.16), Vector3(0, k, 0))
		sphere(cols[k % 3], p + Vector3(0, 0.12, 0), 0.07, 6, 3)


func _draw_banner_pole(cloth: String) -> void:
	m("wood").cyl(Vector3(0, 0, 0), Vector3(0, 5.2, 0), 0.09, 0.08, 6)
	sphere("gold", Vector3(0, 5.3, 0), 0.12, 6, 4)
	m("wood").box(Vector3(0, 4.9, 0.4), Vector3(0.06, 0.06, 0.9))
	var rows: Array = []
	for i in 5:
		var row := PackedVector3Array()
		for k in 3:
			row.append(Vector3(0.02 * sin(i + k), 4.85 - i * 0.62, 0.0 + k * 0.4))
		rows.append(row)
	m(cloth).sheet(rows)
	m("gold").box(Vector3(0.03, 2.3, 0.4), Vector3(0.02, 0.06, 0.82))


# ---------------------------------------------------------------- вход к Королю-Скелету

func _dungeon_gate() -> void:
	hide.append("Dungeon_Entrance/Ancient_Gate_Doors")
	var gy := ground_y(40.0, -399.5, 88.0, 60.0)
	var GZ0 := -400.4
	var g := _node(layer, "SkeletonKingGate", GSDIR + "grand_door.gd", Vector3(40.05, gy, GZ0), 0.0)
	g.set("save_flag", "skeleton_gate_open")
	var W := 6.0
	var H := 14.4
	for side: float in [-1.0, 1.0]:
		var leaf := _node(g, "LeafL" if side < 0 else "LeafR", "", Vector3(side * W, 0, 0), 0.0)
		leaf.set_meta("dir", -1.0 if side < 0 else 1.0)
		var sx := -side
		_mesh_node(leaf, "Mesh", func() -> void: _draw_grand_leaf(sx, W, H))
		var body := AnimatableBody3D.new()
		body.name = "Body"
		body.sync_to_physics = false
		leaf.add_child(body)
		_box_shape(body, "Shape", Vector3(sx * W * 0.5, H * 0.5, 0), Vector3(W, H, 0.9))
	var bar := _node(g, "Bar", "", Vector3(0, 7.0, 0.75), 0.0)
	_mesh_node(bar, "Mesh", func() -> void:
		m("iron").box(Vector3.ZERO, Vector3(12.6, 0.7, 0.45))
		for sx: float in [-1.0, 1.0]:
			m("bronze").box(Vector3(sx * 6.4, 0, 0), Vector3(0.5, 1.0, 0.6))
			m("bronze").box(Vector3(sx * 2.0, 0, 0.1), Vector3(0.3, 0.9, 0.5))
		m("teal_glow").box(Vector3(0, 0, 0.24), Vector3(10.0, 0.08, 0.02))
	)
	var gears := _node(g, "Gears", "", Vector3.ZERO, 0.0)
	for sx: float in [-1.0, 1.0]:
		var gear := _node(gears, "Gear" + ("L" if sx < 0 else "R"), "", Vector3(sx * 7.9, 9.5, 0.8), 0.0)
		_mesh_node(gear, "Mesh", _draw_gear)
	_mesh_node(g, "Frame", func() -> void:
		for sx: float in [-1.0, 1.0]:
			m("obsidian").box(Vector3(sx * 6.75, H * 0.5, 0.2), Vector3(1.2, H + 0.6, 1.4))
			m("bronze").box(Vector3(sx * 6.75, H * 0.5, 0.92), Vector3(0.3, H, 0.06))
			for k in 6:
				glyph("teal_glow", Vector3(sx * 6.75, 1.5 + k * 2.2, 0.95), Vector3.RIGHT, Vector3.UP, 0.6)
		m("obsidian").box(Vector3(0, H + 0.6, 0.2), Vector3(14.7, 1.4, 1.5))
		m("bronze").box(Vector3(0, H + 0.6, 0.97), Vector3(13.6, 0.25, 0.06))
		# корона-череп над вратами — знак Короля-Скелета
		sphere("bone", Vector3(0, H + 2.4, 0.6), 1.0, 10, 6, 0.95)
		m("black").box(Vector3(-0.38, H + 2.5, 1.5), Vector3(0.36, 0.3, 0.1))
		m("black").box(Vector3(0.38, H + 2.5, 1.5), Vector3(0.36, 0.3, 0.1))
		m("teal_glow").box(Vector3(-0.38, H + 2.5, 1.52), Vector3(0.12, 0.1, 0.05))
		m("teal_glow").box(Vector3(0.38, H + 2.5, 1.52), Vector3(0.12, 0.1, 0.05))
		m("bone").box(Vector3(0, H + 1.75, 1.2), Vector3(0.9, 0.35, 0.5))
		for k in 5:
			var a := -0.7 + k * 0.35
			taper("gold", PackedVector3Array([Vector3(sin(a) * 0.95, H + 3.1, 0.6 + cos(a) * 0.3), Vector3(sin(a) * 1.15, H + 3.9 + 0.3 * (1 - absi(k - 2) / 2.0), 0.6 + cos(a) * 0.35)]), 0.14, 0.02, 5)
	)
	_wc(Vector3(40.05 - 6.75, gy + H * 0.5, GZ0 + 0.2), Vector3(1.2, H, 1.4))
	_wc(Vector3(40.05 + 6.75, gy + H * 0.5, GZ0 + 0.2), Vector3(1.2, H, 1.4))
	_marker(g, "Use", Vector3(0, 0.0, 9.0), 0.0)
	var dust := _motes(g, "Dust", Vector3(0, 1.0, 2.0), Vector3(6.0, 1.0, 1.5), Color(0.6, 0.55, 0.5, 0.6), 80, 0.5, 0.3, 3.0)
	dust.emitting = false
	var fx := _node(g, "PortalFX", "", Vector3.ZERO, 0.0)
	_mesh_node(fx, "Veil", func() -> void:
		m("black").box(Vector3(0, H * 0.5, -0.62), Vector3(12.0, H, 0.06))
		m("veil").box(Vector3(0, H * 0.5, -0.55), Vector3(11.6, H - 0.4, 0.04))
	)
	_motes(fx, "Mist", Vector3(0, 3.0, 0.0), Vector3(5.5, 3.0, 0.6), Color(0.35, 0.95, 0.8, 0.7), 50, 0.2, 0.4, 4.0)
	_omni(fx, Vector3(0, 4.0, 1.5), Color(0.3, 0.95, 0.8), 2.5, 14.0)
	var portal := Area3D.new()
	portal.name = "Portal"
	portal.set_script(load(GSDIR + "scene_portal.gd"))
	portal.set("target_scene", GDIR + "SkeletonKingDungeon.scn")
	portal.set("target_spawn", "FromIsland")
	portal.set("travel_text", "Вы спускаетесь в подземелье Короля-Скелета…")
	portal.collision_layer = 0
	portal.collision_mask = 1
	portal.position = Vector3(0, 4.0, 1.6)
	_box_shape(portal, "Shape", Vector3.ZERO, Vector3(11.0, 8.0, 2.6))
	g.add_child(portal)
	_entrance_decor(gy)
	_clear(40.0, -385.0, 34.0)
	_count("dungeon_gate")


func _draw_grand_leaf(sx: float, W: float, H: float) -> void:
	# створка из тёмного камня с бронзовой обвязкой; петля у x = 0, створка уходит в сторону sx
	var cx := sx * W * 0.5
	m("stone_dark").box(Vector3(cx, H * 0.5, 0), Vector3(W - 0.08, H, 0.9))
	for y: float in [0.6, H * 0.33, H * 0.66, H - 0.6]:
		m("bronze").box(Vector3(cx, y, 0.47), Vector3(W - 0.2, 0.35, 0.08))
		m("bronze").box(Vector3(cx, y, -0.47), Vector3(W - 0.2, 0.35, 0.08))
		for k in 8:
			sphere("iron", Vector3(sx * (0.5 + k * 0.7), y, 0.53), 0.08, 6, 3)
	m("bronze").box(Vector3(sx * (W - 0.15), H * 0.5, 0.47), Vector3(0.25, H, 0.08))
	m("bronze").box(Vector3(sx * 0.12, H * 0.5, 0.47), Vector3(0.25, H, 0.08))
	# тяжёлые петли
	for y: float in [1.6, H * 0.5, H - 1.6]:
		m("iron").cyl(Vector3(0, y - 0.7, 0), Vector3(0, y + 0.7, 0), 0.32, 0.32, 10)
		m("iron").box(Vector3(sx * 1.1, y, 0.5), Vector3(2.2, 0.4, 0.12))
	# глубокая резьба: ряды знаков и половина большого символа (череп в короне)
	for row in 3:
		for k in 3:
			glyph("bronze", Vector3(sx * (1.2 + k * 1.7), 2.2 + row * 1.2, 0.47), Vector3(sx, 0, 0), Vector3.UP, 0.55)
	for row in 2:
		for k in 3:
			glyph("bronze", Vector3(sx * (1.2 + k * 1.7), H - 2.6 + row * 1.1, 0.47), Vector3(sx, 0, 0), Vector3.UP, 0.5)
	ring_tube("bronze", Vector3(0, H * 0.55, 0.5), Vector3.RIGHT, Vector3.UP, 2.4, 0.12, 32, 5)
	ring_tube("teal_glow", Vector3(0, H * 0.55, 0.52), Vector3.RIGHT, Vector3.UP, 1.9, 0.05, 32, 4)


func _draw_gear() -> void:
	m("bronze").cyl(Vector3(0, 0, -0.25), Vector3(0, 0, 0.25), 1.1, 1.1, 16)
	for k in 12:
		var a := TAU * k / 12.0
		m("bronze").box(Vector3(cos(a) * 1.2, sin(a) * 1.2, 0), Vector3(0.35, 0.35, 0.45), Vector3(0, 0, a))
	m("iron").cyl(Vector3(0, 0, -0.35), Vector3(0, 0, 0.35), 0.3, 0.3, 8)
	for k in 4:
		var a := TAU * k / 4.0
		m("iron").box(Vector3(cos(a) * 0.6, sin(a) * 0.6, 0.27), Vector3(0.9, 0.18, 0.06), Vector3(0, 0, a))


func _entrance_decor(gy: float) -> void:
	var g := _node(layer, "DungeonEntranceDecor")
	var statue := _shared("guardian_statue", mesh_guardian)
	var ruin := _shared("broken_statue", mesh_statue_ruin)
	for sx: float in [-1.0, 1.0]:
		var p := gpos(40.0 + sx * 15.5, -398.0, 92.0)
		_mesh_node(g, _uid("Pedestal"), func() -> void:
			m("stone_dark").box(Vector3(0, 1.0, 0), Vector3(5.0, 2.0, 5.0))
			m("bronze").box(Vector3(0, 2.05, 0), Vector3(5.2, 0.12, 5.2))
			m("moss").box(Vector3(0.6, 2.13, 0.4), Vector3(2.6, 0.04, 2.2))
		, Transform3D(Basis.IDENTITY, p))
		_place(g, statue, p + Vector3(0, 2.1, 0), 0.0, 2.1, Vector3(4.0, 8.0, 4.0), 3.0)
		_wc(p + Vector3(0, 1.0, 0), Vector3(5.0, 2.0, 5.0))
	_place(g, ruin, gpos(18.0, -372.0, 92.0), 1.2, 1.8, Vector3(3.0, 4.0, 3.0), 1.5)
	_place(g, ruin, gpos(64.0, -364.0, 92.0), -0.6, 1.7, Vector3(3.0, 4.0, 3.0), 1.5)
	var col_ok := _shared("column_0", func() -> ArrayMesh: return mesh_column(0))
	var col_br := _shared("column_1", func() -> ArrayMesh: return mesh_column(1))
	var cols := [[12.0, -388.0, 0], [68.0, -384.0, 1], [16.0, -356.0, 1], [66.0, -352.0, 0], [28.0, -392.0, 1], [53.0, -393.0, 0]]
	for e: Array in cols:
		var p := gpos(float(e[0]), float(e[1]), 92.0)
		_place(g, col_ok if int(e[2]) == 0 else col_br, p, float(e[0]) * 0.1, 1.4, Vector3(2.0, 9.0, 2.0), 4.5)
	var post := _shared("torch_post", mesh_torch_post)
	for e: Array in [[31.0, -394.0], [49.0, -394.0], [29.0, -374.0], [51.0, -374.0], [30.0, -352.0], [50.0, -352.0]]:
		var p := gpos(float(e[0]), float(e[1]), 92.0)
		_place(g, post, p, 0.0, 1.2, Vector3(0.5, 2.5, 0.5), 1.25)
		_fire(g, p + Vector3(0, 2.75, 0), 0.7, true, 1.6, 10.0)
	var bones := _shared("bones_0", func() -> ArrayMesh: return mesh_bones(0))
	var rib := _shared("ribcage_0", func() -> ArrayMesh: return mesh_ribcage(0))
	var equip := _shared("equipment_0", func() -> ArrayMesh: return mesh_equipment(0))
	var equip2 := _shared("equipment_1", func() -> ArrayMesh: return mesh_equipment(1))
	_place(g, bones, gpos(35.0, -388.0, 92.0), 0.4, 1.0)
	_place(g, rib, gpos(47.0, -382.0, 92.0), 2.1, 1.1)
	_place(g, equip, gpos(36.5, -386.0, 92.0), 1.0, 1.0)
	_place(g, equip2, gpos(57.0, -390.0, 92.0), 2.6, 1.0)
	_place(g, equip, gpos(22.0, -380.0, 92.0), 0.3, 1.0)
	_wm(g, "EntranceGround", func() -> void:
		rng.seed = 7171
		for k in 14:
			var x := 14.0 + rng.randf() * 52.0
			var z := -400.0 + rng.randf() * 50.0
			if absf(x - 40.0) < 9.0 and z < -380.0:
				continue
			var p := gpos(x, z, 92.0)
			draw_rock("stone_dark", p + Vector3(0, 0.25, 0), rng.randf_range(0.5, 1.2), 0.6, 7200 + k, 7, 4)
			m("moss").box(p + Vector3(0, 0.03, 0), Vector3(rng.randf_range(1.0, 2.6), 0.05, rng.randf_range(0.8, 2.0)), Vector3(0, rng.randf() * 3.0, 0))
		# упавшая колонна поперёк площадки
		var fp := gpos(24.0, -364.0, 92.0)
		push(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3(0, 0, 1), PI * 0.5), fp + Vector3(0, 0.75, 0)))
		m("marble").cyl(Vector3(0, -4.0, 0), Vector3(0, 4.0, 0), 0.75, 0.7, 10)
		m("moss").cyl(Vector3(0, -1.0, 0), Vector3(0, 1.5, 0), 0.77, 0.77, 10)
		pop()
		_wc(fp + Vector3(0, 0.75, 0), Vector3(8.0, 1.5, 1.5), Basis(Vector3.UP, 0.5 + PI * 0.5))
		# корни и плющ у основания скалы
		for k in 9:
			var x := 20.0 + k * 5.0
			var p := gpos(x, -402.5, 92.0)
			taper("root", PackedVector3Array([p + Vector3(0, 3.5, -1.0), p + Vector3(0.6, 1.5, 0.2), p + Vector3(1.4, 0.1, 1.6)]), 0.25, 0.06, 6)
			m("ivy").box(p + Vector3(0.2, 4.5, -0.6), Vector3(1.8, 3.6, 0.05), Vector3(0.05, 0, 0))
	)
	# надпись-стела
	call("_sn_lore", g, "Lore_SkeletonKing", gpos(40.0, -390.0, 92.0) + Vector3(-8.5, 0, 0), 0.0,
		"«Здесь покоится Король Древних. Его трон стал тюрьмой, а корона — цепью. Когда тьма коснулась нижнего зала, мёртвый король проснулся. Не буди того, что спит под горой.»")
	_omni(g, Vector3(40.0, gy + 9.0, -398.0), Color(0.35, 0.95, 0.8), 1.4, 18.0)


# ---------------------------------------------------------------- колизей и Колосс

func _colosseum() -> void:
	var C := COL_C
	var arena := _node(layer, "ColosseumArena", SDIR + "dungeon_arena.gd", C, 0.0)
	arena.set("boss_title", "Древний Каменный Голем")
	arena.set("win_text", "Колосс рассыпается! В обломках сияет Сердце Колосса.")
	arena.set("intro_text", "Решётки колизея с грохотом опустились!")
	arena.set("intro_time", 5.0)
	var tr := Area3D.new()
	tr.name = "Trigger"
	tr.collision_layer = 0
	tr.collision_mask = 1
	tr.monitorable = false
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var cyl := CylinderShape3D.new()
	cyl.radius = 36.0
	cyl.height = 12.0
	cs.shape = cyl
	cs.position = Vector3(0, 6.0, 0)
	tr.add_child(cs)
	arena.add_child(tr)
	# решётки четырёх входов (опускаются сверху при начале боя)
	var gate_mesh := _shared("fi_portcullis", _mesh_portcullis)
	for k in 4:
		var a := PI * 0.5 * k
		var d := Vector3(cos(a), 0, sin(a))
		var p := StaticBody3D.new()
		p.name = "Gate%d" % k
		p.set_script(load(SDIR + "dungeon_door.gd"))
		p.set("drop", -11.0)
		p.set("duration", 2.2)
		p.set("is_open", true)
		p.position = d * 48.6
		p.rotation.y = _yaw_of(d)  # поперёк прохода
		arena.add_child(p)
		_inst(p, "Mesh", gate_mesh, Transform3D.IDENTITY)
		_box_shape(p, "Shape", Vector3(0, 5.0, 0), Vector3(14.6, 10.0, 0.7))
	# Колосс
	var boss := _boss_colossus(arena)
	boss.position = Vector3(0, 0.05, -6.0)
	var ca := Marker3D.new()
	ca.name = "CamA"
	ca.position = Vector3(40.0, 16.0, 18.0)
	arena.add_child(ca)
	var cb := Marker3D.new()
	cb.name = "CamB"
	cb.position = Vector3(20.0, 6.0, 10.0)
	arena.add_child(cb)
	_arena_pillars(arena, Vector3.ZERO, 23.0, 1.3, PI * 0.25)
	var nav := _nav_disk("Navigation", 45.0, 24)
	arena.add_child(nav)
	var reward := Node3D.new()
	reward.name = "Reward"
	reward.set_script(load(GSDIR + "boss_reward.gd"))
	reward.set("boss_id", "stone_colossus")
	reward.set("artifact_id", "heart_colossus")
	reward.set("drop_scene", load(GDIR + "artifacts/Pickup_heart_colossus.tscn"))
	reward.position = Vector3(0, 0, -6.0)
	arena.add_child(reward)
	_colosseum_overgrowth(C)
	_count("colosseum")


func _mesh_portcullis() -> ArrayMesh:
	for k in 13:
		var x := -6.6 + k * 1.1
		m("iron").box(Vector3(x, 5.0, 0), Vector3(0.16, 10.0, 0.16))
		taper("iron", PackedVector3Array([Vector3(x, 0.0, 0), Vector3(x, -0.5, 0)]), 0.1, 0.01, 4)
	for k in 6:
		m("iron").box(Vector3(0, 0.8 + k * 1.75, 0), Vector3(14.4, 0.14, 0.22))
	m("wood").box(Vector3(0, 9.9, 0), Vector3(14.6, 0.4, 0.5))
	return finish("fi_portcullis")


## Опорные колонны, которые босс разбивает тараном (dungeon_pillar.gd).
func _arena_pillars(arena: Node3D, center: Vector3, radius: float, s: float, a0: float) -> void:
	var pillars := Node3D.new()
	pillars.name = "Pillars"
	arena.add_child(pillars)
	var whole := _shared("sn_pillar_whole", func() -> ArrayMesh: return call("_sn_mesh_pillar", false))
	var broken := _shared("sn_pillar_broken", func() -> ArrayMesh: return call("_sn_mesh_pillar", true))
	for k in 4:
		var a := a0 + PI * 0.5 * k
		var p := StaticBody3D.new()
		p.name = "Pillar%d" % (k + 1)
		p.set_script(load(SDIR + "dungeon_pillar.gd"))
		p.position = center + Vector3(cos(a) * radius, 0, sin(a) * radius)
		pillars.add_child(p)
		var w := _inst(p, "Whole", whole, Transform3D(Basis().scaled(Vector3.ONE * s), Vector3.ZERO))
		w.visible = true
		var b := Node3D.new()
		b.name = "Broken"
		b.visible = false
		p.add_child(b)
		_inst(b, "Mesh", broken, Transform3D(Basis().scaled(Vector3.ONE * s), Vector3.ZERO))
		var pc := CollisionShape3D.new()
		pc.name = "Shape"
		var cy := CylinderShape3D.new()
		cy.radius = 1.25 * s
		cy.height = 11.0 * s
		pc.shape = cy
		pc.position = Vector3(0, 5.5 * s, 0)
		p.add_child(pc)
		var st := CollisionShape3D.new()
		st.name = "Stump"
		var sb := BoxShape3D.new()
		sb.size = Vector3(2.8, 1.6, 2.8) * s
		st.shape = sb
		st.position = Vector3(0, 0.8 * s, 0)
		p.add_child(st)


## Навигация: плоский диск радиуса r (для боя на ровной арене).
func _nav_disk(name: String, r: float, n: int) -> NavigationRegion3D:
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.5
	var verts := PackedVector3Array()
	verts.append(Vector3(0, 0.05, 0))
	for k in n:
		var a := -TAU * k / n
		verts.append(Vector3(cos(a) * r, 0.05, sin(a) * r))
	nm.vertices = verts
	for k in n:
		nm.add_polygon(PackedInt32Array([0, 1 + k, 1 + (k + 1) % n]))
	var reg := NavigationRegion3D.new()
	reg.name = name
	reg.navigation_mesh = nm
	return reg


func _boss_colossus(parent: Node3D) -> CharacterBody3D:
	var e := CharacterBody3D.new()
	e.name = "Boss"
	e.set_script(load(SDIR + "dungeon_enemy.gd"))
	e.add_to_group("dungeon_enemy", true)
	e.add_to_group("enemies", true)
	e.set("kind", "boss")
	e.set("dormant", true)
	e.set("title", "Древний Каменный Колосс")
	e.set("max_hp", 900.0)
	e.set("damage", 20.0)
	e.set("speed", 3.4)
	e.set("attack_range", 5.4)
	e.set("aggro_range", 120.0)
	e.set("hit_reach", 6.8)
	e.set("rage_text", "Колосс в ярости! С его плеч сыплются камни, удары стали быстрее.")
	e.set("stun_text", "Колосс врезался в колонну и оглушён! Бей по светящемуся сердцу!")
	var body := Node3D.new()
	body.name = "Body"
	e.add_child(body)
	_mesh_node(body, "Mesh", _draw_colossus_body)
	var arm := Node3D.new()
	arm.name = "Arm"
	arm.position = Vector3(2.5, 6.4, 0.2)
	body.add_child(arm)
	_mesh_node(arm, "Mesh", _draw_colossus_arm)
	var core := Node3D.new()
	core.name = "Core"
	body.add_child(core)
	_mesh_node(core, "Mesh", func() -> void:
		draw_rock("art_stone_glow", Vector3(0, 5.2, 1.2), 0.65, 1.0, 5151, 7, 4)
		for k in 6:
			var a := TAU * k / 6.0
			m("art_gold_glow").box(Vector3(cos(a) * 1.1, 5.2 + sin(a) * 1.1, 1.25), Vector3(0.12, 0.7, 0.05), Vector3(0, 0, a))
		m("art_stone_glow").box(Vector3(-0.35, 7.95, 0.95), Vector3(0.25, 0.12, 0.05))
		m("art_stone_glow").box(Vector3(0.35, 7.95, 0.95), Vector3(0.25, 0.12, 0.05))
	)
	var l := OmniLight3D.new()
	l.name = "Light"
	l.light_color = Color(0.6, 1.0, 0.4)
	l.light_energy = 3.0
	l.omni_range = 12.0
	l.position = Vector3(0, 5.2, 2.2)
	core.add_child(l)
	var tele := Node3D.new()
	tele.name = "Telegraph"
	e.add_child(tele)
	_inst(tele, "Mesh", _shared("sn_telegraph", Callable(self, "_sn_mesh_telegraph")), Transform3D.IDENTITY)
	var shape := CapsuleShape3D.new()
	shape.radius = 2.2
	shape.height = 8.5
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	cs.shape = shape
	cs.position = Vector3(0, 4.25, 0)
	e.add_child(cs)
	var agent := NavigationAgent3D.new()
	agent.name = "Agent"
	agent.radius = 2.2
	agent.path_desired_distance = 1.6
	agent.target_desired_distance = 1.5
	e.add_child(agent)
	parent.add_child(e)
	return e


func _draw_colossus_body() -> void:
	rng.seed = 3131
	var S := "stone_dark"
	var M := "rock"
	for sx: float in [-1.0, 1.0]:
		# ноги-столбы
		draw_rock(M, Vector3(sx * 1.2, 0.6, 0.2), 1.0, 0.7, 3200 + int(sx), 8, 4)
		m(S).box(Vector3(sx * 1.2, 1.9, 0), Vector3(1.4, 2.4, 1.5), Vector3(0, 0, sx * 0.05))
		draw_rock(M, Vector3(sx * 1.25, 3.3, 0.0), 0.9, 0.8, 3210 + int(sx), 7, 4)
	m(S).box(Vector3(0, 4.0, 0), Vector3(3.2, 1.0, 2.0))
	# торс из глыб
	m(S).loft([rg(4.3, 1.6, 1.1), rg(5.4, 2.2, 1.4), rg(6.6, 2.6, 1.5), rg(7.3, 2.2, 1.3)], 10, {"cap_top": true, "cap_bottom": true})
	for k in 7:
		var a := TAU * k / 7.0
		draw_rock(M, Vector3(cos(a) * 2.0, 5.3 + sin(k * 1.3) * 0.9, sin(a) * 1.2), 0.7, 0.8, 3300 + k, 7, 4)
	for sx: float in [-1.0, 1.0]:
		draw_rock(M, Vector3(sx * 2.5, 7.0, 0), 1.25, 0.85, 3400 + int(sx), 8, 5)
		m("moss").box(Vector3(sx * 2.5, 8.05, 0), Vector3(1.6, 0.12, 1.4), Vector3(0, sx, 0))
		taper("ivy", PackedVector3Array([Vector3(sx * 2.9, 7.6, 0.8), Vector3(sx * 3.1, 6.0, 1.0), Vector3(sx * 2.8, 4.6, 1.2)]), 0.12, 0.04, 4)
	# левая рука — каменная плита-щит
	m(S).box(Vector3(-2.7, 5.2, 0.4), Vector3(1.0, 2.6, 1.0), Vector3(0.3, 0, 0.1))
	draw_rock(M, Vector3(-2.8, 3.6, 0.9), 1.0, 0.9, 3500, 8, 4)
	# голова с древним знаком
	m(S).box(Vector3(0, 8.0, 0.2), Vector3(1.5, 1.3, 1.3))
	m("moss").box(Vector3(0, 8.7, 0.1), Vector3(1.6, 0.12, 1.4))
	glyph("art_gold_glow", Vector3(0, 5.2, 1.62), Vector3.RIGHT, Vector3.UP, 0.9)
	for k in 5:
		m("moss").box(Vector3(rng.randf_range(-1.8, 1.8), rng.randf_range(4.5, 7.0), 1.45), Vector3(0.7, 0.4, 0.06), Vector3(0, 0, rng.randf()))
	for k in 3:
		taper("root", PackedVector3Array([Vector3(-1.5 + k * 1.5, 7.2, -1.2), Vector3(-1.7 + k * 1.5, 5.5, -1.5), Vector3(-1.4 + k * 1.5, 4.2, -1.3)]), 0.12, 0.04, 5)


func _draw_colossus_arm() -> void:
	draw_rock("rock", Vector3(0, -0.3, 0), 0.9, 0.9, 3600, 8, 4)
	m("stone_dark").box(Vector3(0, -1.8, 0.2), Vector3(1.1, 2.4, 1.1), Vector3(0.1, 0, 0))
	draw_rock("rock", Vector3(0, -3.4, 0.45), 1.3, 0.95, 3610, 9, 5)
	m("moss").box(Vector3(0, -2.4, 0.78), Vector3(0.8, 0.9, 0.05))
	m("art_stone_glow").box(Vector3(0, -3.4, 1.4), Vector3(0.5, 0.08, 0.05))


func _colosseum_overgrowth(C: Vector3) -> void:
	var g := _node(layer, "ColosseumOvergrowth")
	_wm(g, "Overgrowth", func() -> void:
		rng.seed = 9090
		# плющ по внутренней стене и корни у её основания
		for k in 40:
			var a := TAU * k / 40.0 + rng.randf() * 0.05
			if absf(wrapf(a, -PI * 0.25, PI * 0.25)) < 0.2:
				continue
			var d := Vector3(cos(a), 0, sin(a))
			var p := C + d * 47.2
			var hgt := rng.randf_range(2.5, 6.5)
			push(Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z)), p))
			m("ivy").box(Vector3(rng.randf_range(-0.5, 0.5), 7.0 - hgt * 0.5, 0.05), Vector3(rng.randf_range(1.5, 3.2), hgt, 0.04))
			if k % 3 == 0:
				taper("root", PackedVector3Array([Vector3(0, 2.0, -0.2), Vector3(0.3, 0.6, 0.8), Vector3(0.8, 0.1, 2.4)]), 0.22, 0.05, 5)
			pop()
		# мох и трещины на арене
		for k in 26:
			var a := rng.randf() * TAU
			var r := rng.randf_range(16.0, 45.0)
			var p := C + Vector3(cos(a) * r, 0.03, sin(a) * r)
			m("moss").box(p, Vector3(rng.randf_range(1.5, 4.0), 0.05, rng.randf_range(1.0, 3.0)), Vector3(0, rng.randf() * 3.0, 0))
		for k in 22:
			var a := rng.randf() * TAU
			var r := rng.randf_range(4.0, 40.0)
			var p := C + Vector3(cos(a) * r, 0.025, sin(a) * r)
			m("charcoal").box(p, Vector3(rng.randf_range(1.5, 4.5), 0.03, 0.08), Vector3(0, rng.randf() * 3.0, 0))
		# упавшие колонны и обломки на поясе арены (между входами)
		for k in 6:
			var a := PI * 0.25 + PI * 0.5 * (k % 4) + (0.22 if k >= 4 else -0.18)
			var r := 40.0 + (k % 2) * 3.0
			var p := C + Vector3(cos(a) * r, 0.7, sin(a) * r)
			push(Transform3D(Basis(Vector3.UP, a + 0.6 * k) * Basis(Vector3(0, 0, 1), PI * 0.5), p))
			m("marble").cyl(Vector3(0, -3.0, 0), Vector3(0, 3.0, 0), 0.7, 0.65, 10)
			m("moss").cyl(Vector3(0, -0.5, 0), Vector3(0, 1.2, 0), 0.72, 0.72, 10)
			pop()
			_wc(p, Vector3(6.0, 1.4, 1.4), Basis(Vector3.UP, a + 0.6 * k + PI * 0.5))
		# обломки решёток у входов
		for k in 4:
			var a := PI * 0.5 * k
			var d := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-d.z, 0, d.x)
			for j in 3:
				m("iron").box(C + d * 45.0 + side * (8.0 + j * 0.6) + Vector3(0, 0.08, 0), Vector3(0.14, 0.14, 4.0), Vector3(0, a + 0.3 * j, 0))
	)
	# статуи у входов
	var ruin := _shared("broken_statue", mesh_statue_ruin)
	var guard := _shared("guardian_statue", mesh_guardian)
	for k in 4:
		var a := PI * 0.5 * k
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x)
		_place(g, guard if k % 2 == 0 else ruin, C + d * 44.0 + side * 10.5, atan2(-d.x, -d.z), 1.3, Vector3(4.0, 6.0, 4.0), 2.5)
		_place(g, ruin, C + d * 44.0 - side * 10.5, atan2(-d.x, -d.z) + 0.4, 1.5, Vector3(3.0, 4.0, 3.0), 1.5)
	_motes(g, "Dust", C + Vector3(0, 6.0, 0), Vector3(40, 5, 40), Color(1.0, 0.92, 0.7, 0.5), 140, 0.1, 0.05, 10.0)
	for k in 5:
		var a := TAU * k / 5.0 + 0.3
		_gltf(g, "res://assets/nature/glTF/Grass_Wispy_Tall.gltf", C + Vector3(cos(a) * 30.0, 0, sin(a) * 30.0), a, 1.2)
		_gltf(g, "res://assets/nature/glTF/Fern_1.gltf", C + Vector3(cos(a + 0.4) * 44.0, 0, sin(a + 0.4) * 44.0), a, 1.4)


# ---------------------------------------------------------------- тайные Великие врата у водопада

func _hidden_gate() -> void:
	var GX := HG_X
	var GZ := HG_Z
	# пол врат — выше самой высокой точки рельефа в проёме и на площадке перед ним
	var fy := -999.0
	for x in range(-14, 15, 2):
		for z in range(-22, 20, 2):
			fy = maxf(fy, ground_y(GX + x, GZ + z, 200.0, -50.0))
	fy += 0.3
	print("  hidden gate floor y = ", fy)
	var root := _node(layer, "HiddenFinalGate", GSDIR + "artifact_gate.gd", Vector3(GX, fy, GZ), 0.0)
	var hgs := _node(layer, "HiddenGateStructure")
	# скальный массив вокруг проёма (проём x ±12, глубина 0…18, высота 0…26 остаётся свободной)
	_wm(hgs, "Massif", func() -> void:
		var blobs := [[-30.0, 12.0, 14.0, 15.0], [30.0, 12.0, 14.0, 15.0], [-26.0, 30.0, 10.0, 12.0], [26.0, 30.0, 10.0, 12.0],
			[0.0, 42.0, 14.0, 14.0], [-14.0, 40.0, 24.0, 12.0], [14.0, 40.0, 24.0, 12.0], [0.0, 16.0, 36.0, 16.0],
			[-22.0, 10.0, 34.0, 13.0], [22.0, 10.0, 34.0, 13.0], [0.0, 34.0, 34.0, 13.0], [-42.0, 6.0, 20.0, 9.0], [40.0, 5.0, 22.0, 9.0]]
		for k in blobs.size():
			var b: Array = blobs[k]
			draw_rock("rock_world", Vector3(GX + float(b[0]), fy + float(b[1]), GZ + float(b[2])), float(b[3]), 1.0, 8800 + k, 10, 6)
			_wsph(Vector3(GX + float(b[0]), fy + float(b[1]), GZ + float(b[2])), float(b[3]) * 0.88)
		# мох и плющ, наполовину скрывающие фасад
		rng.seed = 8899
		for k in 18:
			var x := rng.randf_range(-17.0, 17.0)
			var hh := rng.randf_range(4.0, 11.0)
			m("ivy").box(Vector3(GX + x, fy + 31.0 - hh * 0.5, GZ - 2.65), Vector3(rng.randf_range(1.2, 2.6), hh, 0.04))
		for k in 6:
			var x := -16.0 + k * 6.4
			taper("root", PackedVector3Array([Vector3(GX + x, fy + 32.0, GZ - 1.5), Vector3(GX + x + 1.0, fy + 26.0, GZ - 3.0), Vector3(GX + x + 0.4, fy + 18.0, GZ - 3.2)]), 0.35, 0.08, 6)
	)
	_wm(hgs, "Facade", func() -> void: _draw_gate_facade(GX, fy, GZ))
	# проём-тоннель: стены и свод (закрывают внутренности массива)
	_wm(hgs, "Tunnel", func() -> void:
		m("void_floor").box(Vector3(GX, fy - 0.5, GZ + 9.0), Vector3(24.0, 1.0, 19.0))
		for sx: float in [-1.0, 1.0]:
			m("stone_dark").box(Vector3(GX + sx * 12.5, fy + 13.0, GZ + 9.0), Vector3(1.0, 26.0, 19.0))
		m("stone_dark").box(Vector3(GX, fy + 26.5, GZ + 9.0), Vector3(26.0, 1.0, 19.0))
		m("black").box(Vector3(GX, fy + 13.0, GZ + 18.6), Vector3(24.0, 26.0, 0.4))
		for k in 5:
			glyph("void_dim", Vector3(GX - 11.95, fy + 6.0 + k * 3.5, GZ + 4.0 + k * 2.6), Vector3(0, 0, 1), Vector3.UP, 1.0)
			glyph("void_dim", Vector3(GX + 11.95, fy + 6.0 + k * 3.5, GZ + 4.0 + k * 2.6), Vector3(0, 0, -1), Vector3.UP, 1.0)
	)
	_wc(Vector3(GX, fy - 0.5, GZ + 9.0), Vector3(24.0, 1.0, 19.0))
	for sx: float in [-1.0, 1.0]:
		_wc(Vector3(GX + sx * 12.5, fy + 13.0, GZ + 9.0), Vector3(1.0, 26.0, 19.0))
	_wc(Vector3(GX, fy + 13.0, GZ + 18.6), Vector3(24.0, 26.0, 0.4))
	# площадка перед вратами с тремя алтарями
	_wm(hgs, "Terrace", func() -> void:
		mw("stone").box(Vector3(GX, fy - 2.5, GZ - 11.0), Vector3(40.0, 5.0, 20.0))
		m("slate").box(Vector3(GX, fy + 0.02, GZ - 11.0), Vector3(39.0, 0.06, 19.0))
		for k in 3:
			m("stone").box(Vector3(GX, fy - 0.35 - k * 0.35, GZ - 21.3 - k * 0.55), Vector3(16.0, 0.35, 0.6))
		ring_tube("void_dim", Vector3(GX, fy + 0.05, GZ - 10.0), Vector3.RIGHT, Vector3(0, 0, 1), 7.5, 0.06, 48, 4)
		ring_tube("bronze", Vector3(GX, fy + 0.05, GZ - 10.0), Vector3.RIGHT, Vector3(0, 0, 1), 8.2, 0.12, 48, 4)
		rng.seed = 5512
		for k in 10:
			m("moss").box(Vector3(GX + rng.randf_range(-18, 18), fy + 0.07, GZ - rng.randf_range(2, 20)), Vector3(rng.randf_range(1.0, 3.0), 0.04, rng.randf_range(0.8, 2.0)), Vector3(0, rng.randf() * 3.0, 0))
	)
	_wc(Vector3(GX, fy - 2.5, GZ - 11.0), Vector3(40.0, 5.0, 20.0))
	for k in 3:
		_wc(Vector3(GX, fy - 0.35 - k * 0.35, GZ - 21.3 - k * 0.55), Vector3(16.0, 0.35, 0.6))
	# створки
	var W := 8.0
	var H := 22.0
	for side: float in [-1.0, 1.0]:
		var leaf := _node(root, "LeafL" if side < 0 else "LeafR", "", Vector3(side * W, 0, -0.6), 0.0)
		leaf.set_meta("dir", -1.0 if side < 0 else 1.0)
		var sx := -side
		_mesh_node(leaf, "Mesh", func() -> void: _draw_final_leaf(sx, W, H))
		var body := AnimatableBody3D.new()
		body.name = "Body"
		body.sync_to_physics = false
		leaf.add_child(body)
		_box_shape(body, "Shape", Vector3(sx * W * 0.5, H * 0.5, 0), Vector3(W, H, 1.3))
	# цепи от фасада к кольцам на створках
	var chains := _node(root, "Chains")
	for k in 4:
		var x := -9.5 + k * (19.0 / 3.0)
		var ch := _node(chains, "Chain%d" % k, "", Vector3(x, 0, -1.6), 0.0)
		_mesh_node(ch, "Mesh", func() -> void:
			big_chain(Vector3(0, 25.5, 0.3), Vector3(signf(x) * 1.0, 12.0, 0.0), 0.9, 0.16, 1.4, "iron")
			ring_tube("iron", Vector3(signf(x) * 1.0, 11.4, 0.0), Vector3.RIGHT, Vector3.UP, 0.55, 0.14, 16, 6)
		)
	# засовы
	var locks := _node(root, "Locks")
	for side: float in [-1.0, 1.0]:
		var lk := _node(locks, "Lock" + ("L" if side < 0 else "R"), "", Vector3(side * 2.2, 9.5, -1.45), 0.0)
		lk.set_meta("dir", side)
		_mesh_node(lk, "Mesh", func() -> void:
			m("iron").box(Vector3.ZERO, Vector3(4.6, 0.9, 0.5))
			m("bronze").box(Vector3(side * 2.2, 0, 0), Vector3(0.6, 1.4, 0.7))
			m("void_dim").box(Vector3(0, 0, -0.27), Vector3(4.0, 0.12, 0.02))
		)
	# символы по всему проёму (загораются при открытии)
	var syms := _node(root, "Symbols")
	var spots: Array = []
	for k in 9:
		spots.append(Vector3(-W - 1.9, 2.0 + k * 2.4, -3.4))
		spots.append(Vector3(W + 1.9, 2.0 + k * 2.4, -3.4))
	for k in 7:
		spots.append(Vector3(-7.2 + k * 2.4, H + 2.0, -3.4))
	for k in spots.size():
		var p: Vector3 = spots[k]
		_mesh_node(syms, "Sym%02d" % k, func() -> void: glyph("void_glow", Vector3.ZERO, Vector3.RIGHT, Vector3.UP, 1.0), Transform3D(Basis(Vector3.UP, PI), p))
	# эмблемы трёх стихий на фасаде (загораются при вставке артефакта)
	var ems := _node(root, "Emblems")
	var em_pos := {"heart_colossus": Vector3(-6.5, H + 4.2, -3.45), "core_magma_tyrant": Vector3(0, H + 5.0, -3.45), "heart_frost_yeti": Vector3(6.5, H + 4.2, -3.45)}
	for id: String in ART_IDS:
		var e := _node(ems, id, "", em_pos[id], 0.0)
		_mesh_node(e, "Mesh", func() -> void: _draw_emblem(id, true))
		_omni(e, Vector3(0, 0, -1.0), art_color(id), 2.0, 9.0)
		e.visible = false
	# алтари-гнёзда и потоки энергии к вратам
	var sockets := _node(root, "Sockets")
	var alt := {"heart_colossus": Vector3(-8.0, 0, -12.0), "core_magma_tyrant": Vector3(0, 0, -14.5), "heart_frost_yeti": Vector3(8.0, 0, -12.0)}
	for id: String in ART_IDS:
		var ap: Vector3 = alt[id]
		var s := _node(sockets, id, "", ap, 0.0)
		s.set_meta("artifact_scene", GDIR + "artifacts/Artifact_%s.tscn" % id)
		_mesh_node(s, "Altar", func() -> void: _draw_altar(id))
		_wcs_at(root.position + ap + Vector3(0, 0.75, 0), Vector3(2.4, 1.5, 2.4), 0.0)
		var glow := _node(s, "Glow")
		_mesh_node(glow, "Mesh", func() -> void:
			ring_tube(_elem_mat(id), Vector3(0, 1.62, 0), Vector3.RIGHT, Vector3(0, 0, 1), 0.85, 0.07, 24, 4)
			for k in 3:
				var a := TAU * k / 3.0
				m(_elem_mat(id)).box(Vector3(cos(a) * 1.0, 0.8, sin(a) * 1.0), Vector3(0.08, 1.4, 0.08))
		)
		glow.visible = false
		var l := _omni(s, Vector3(0, 2.6, 0), art_color(id), 3.0, 10.0)
		l.name = "Light"
		l.visible = false
		var holder := _node(s, "Holder", "", Vector3(0, 2.4, 0), 0.0)
		holder.visible = false
		var stream := _node(s, "Stream")
		var to := Vector3(em_pos[id].x * 0.35, 0, -2.4)
		for k in 12:
			var t := (k + 0.5) / 12.0
			var p := ap.lerp(to, t)
			var dir := (to - ap).normalized()
			var seg := _mesh_node(stream, "Seg%02d" % k, func() -> void:
				m(_elem_mat(id)).box(Vector3.ZERO, Vector3(0.22, 0.05, ap.distance_to(to) / 12.0 * 0.8))
			, Transform3D(Basis(Vector3.UP, _yaw_of(dir)), p + Vector3(0, 0.08, 0)))
			seg.visible = false
		_motes(s, "Hint", Vector3(0, 1.8, 0), Vector3(0.4, 0.4, 0.4), art_color(id), 10, 0.07, 0.3, 3.0)
	# свет изнутри и путь в зал последней битвы
	var il := _omni(root, Vector3(0, 9.0, 8.0), Color(0.85, 0.7, 1.0), 0.0, 40.0, 400.0)
	il.name = "InnerLight"
	var beam := _node(root, "Beam", "", Vector3(0, 0, 0), 0.0)
	_mesh_node(beam, "Mesh", func() -> void:
		m("light_veil").box(Vector3(0, 11.0, 17.5), Vector3(22.0, 22.0, 0.2))
		m("void_veil").box(Vector3(0, 11.0, 16.5), Vector3(20.0, 20.0, 0.1))
		call("_sn_shaft", Vector3(0, 20.0, 12.0), Vector3(0, 0.0, -10.0), 6.0, 9.0, "shaft_blue")
	)
	beam.visible = false
	var portal := Area3D.new()
	portal.name = "Portal"
	portal.set_script(load(GSDIR + "scene_portal.gd"))
	portal.set("target_scene", GDIR + "FinalChamber.scn")
	portal.set("target_spawn", "FromGate")
	portal.set("enabled", false)
	portal.set("travel_text", "Вы входите в Зал Последней Битвы…")
	portal.collision_layer = 0
	portal.collision_mask = 1
	portal.position = Vector3(0, 5.0, 14.0)
	_box_shape(portal, "Shape", Vector3.ZERO, Vector3(20.0, 10.0, 4.0))
	root.add_child(portal)
	var cv := Marker3D.new()
	cv.name = "CamView"
	cv.position = Vector3(0, 9.0, -34.0)
	root.add_child(cv)
	cv.rotation = Vector3(deg_to_rad(4.0), PI, 0)
	_marker(layer.get_node("SpawnPoints"), "FinalGate_Return", Vector3(GX, fy + 0.2, GZ - 9.0), PI)
	# водная завеса с карниза перед вратами (материал исходного водопада острова)
	var wmat := _water_veil_mat()
	var veil := MeshInstance3D.new()
	veil.name = "WaterVeil"
	var qm := QuadMesh.new()
	qm.size = Vector2(9.0, 30.0)
	qm.material = wmat
	veil.mesh = qm
	veil.position = Vector3(-15.0, 15.0, -3.6)
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(veil)
	var veil2 := veil.duplicate() as MeshInstance3D
	veil2.name = "WaterVeil2"
	veil2.position = Vector3(15.5, 14.0, -3.6)
	veil2.scale = Vector3(0.7, 0.95, 1.0)
	root.add_child(veil2)
	_motes(root, "Mist", Vector3(0, 1.0, -4.0), Vector3(19.0, 1.0, 1.5), Color(0.85, 0.92, 1.0, 0.5), 90, 0.6, 0.2, 4.0)
	_motes(root, "VoidMotes", Vector3(0, 8.0, -3.0), Vector3(12.0, 8.0, 3.0), Color(0.7, 0.45, 1.0, 0.8), 60, 0.09, 0.25, 6.0)
	_hidden_clues(fy)
	_clear(GX, GZ + 18.0, 52.0)
	_clear(GX, GZ - 12.0, 24.0)
	_count("hidden_gate")


func _elem_mat(id: String) -> String:
	match id:
		"heart_colossus":
			return "art_stone_glow"
		"core_magma_tyrant":
			return "art_fire_glow"
	return "art_ice_glow"


func _draw_gate_facade(GX: float, fy: float, GZ: float) -> void:
	var c := Vector3(GX, fy, GZ - 2.0)
	# огромная рама из тёмного камня с металлом, ступенчатые опоры
	for sx: float in [-1.0, 1.0]:
		m("obsidian").box(c + Vector3(sx * 11.2, 13.5, 0), Vector3(3.2, 27.0, 2.6))
		m("stone_dark").box(c + Vector3(sx * 14.5, 11.0, 0.6), Vector3(3.6, 22.0, 3.6))
		m("silver").box(c + Vector3(sx * 9.75, 12.0, -1.32), Vector3(0.25, 23.0, 0.08))
		m("gold").box(c + Vector3(sx * 12.7, 12.0, -1.32), Vector3(0.2, 23.0, 0.08))
		for k in 4:
			m("iron").box(c + Vector3(sx * 11.2, 3.0 + k * 6.0, -1.35), Vector3(3.4, 0.5, 0.15))
		# трещины
		m("black").box(c + Vector3(sx * 11.6, 17.0, -1.31), Vector3(0.06, 4.0, 0.02), Vector3(0, 0, 0.3 * sx))
		m("black").box(c + Vector3(sx * 10.8, 8.0, -1.31), Vector3(0.05, 3.0, 0.02), Vector3(0, 0, -0.4 * sx))
	m("obsidian").box(c + Vector3(0, 25.0, 0), Vector3(25.6, 4.0, 2.6))
	m("silver").box(c + Vector3(0, 23.1, -1.32), Vector3(20.0, 0.25, 0.08))
	m("gold").box(c + Vector3(0, 26.8, -1.32), Vector3(25.0, 0.2, 0.08))
	m("stone_dark").box(c + Vector3(0, 28.5, 0.5), Vector3(30.0, 3.0, 3.6))
	for k in 9:
		taper("obsidian", PackedVector3Array([c + Vector3(-12.0 + k * 3.0, 30.0, 0.0), c + Vector3(-12.0 + k * 3.0, 32.0 + (2.0 if k == 4 else 0.6 * (k % 2)), 0.0)]), 0.6, 0.05, 5)
	# тёмные гнёзда-эмблемы на вратах (без света) — видно, что нужны три разных артефакта
	for e: Array in [["heart_colossus", -6.5, 4.2], ["core_magma_tyrant", 0.0, 5.0], ["heart_frost_yeti", 6.5, 4.2]]:
		push(Transform3D(Basis(Vector3.UP, PI), c + Vector3(float(e[1]), 22.0 + float(e[2]), -1.3)))
		_draw_emblem(String(e[0]), false)
		pop()
	# энергетические каналы по раме
	for sx: float in [-1.0, 1.0]:
		m("void_dim").box(c + Vector3(sx * 11.2, 13.0, -1.32), Vector3(0.12, 24.0, 0.04))
		m("void_dim").box(c + Vector3(sx * 5.0, 25.0, -1.32), Vector3(10.0, 0.12, 0.04))


func _draw_emblem(id: String, lit: bool) -> void:
	var mat := _elem_mat(id) if lit else "iron"
	ring_tube(mat if lit else "bronze", Vector3.ZERO, Vector3.RIGHT, Vector3.UP, 1.6, 0.16, 32, 5)
	m("obsidian").cyl(Vector3(0, 0, -0.15), Vector3(0, 0, 0.05), 1.45, 1.45, 24)
	match id:
		"heart_colossus":
			m(mat).box(Vector3(0, 0, 0.12), Vector3(1.4, 1.4, 0.1), Vector3(0, 0, PI * 0.25))
			m("obsidian" if lit else "stone_dark").box(Vector3(0, 0, 0.16), Vector3(0.8, 0.8, 0.1), Vector3(0, 0, PI * 0.25))
		"core_magma_tyrant":
			m(mat).tri(Vector3(-0.9, -0.8, 0.15), Vector3(0.9, -0.8, 0.15), Vector3(0, 1.1, 0.15))
			m(mat).tri(Vector3(0.9, -0.8, 0.15), Vector3(-0.9, -0.8, 0.15), Vector3(0, 1.1, 0.15))
		"heart_frost_yeti":
			for k in 3:
				m(mat).box(Vector3(0, 0, 0.12), Vector3(0.18, 2.0, 0.1), Vector3(0, 0, PI * k / 3.0))
			m(mat).cyl(Vector3(0, 0, 0.1), Vector3(0, 0, 0.2), 0.35, 0.35, 6)


func _draw_final_leaf(sx: float, W: float, H: float) -> void:
	var cx := sx * W * 0.5
	m("stone_dark").box(Vector3(cx, H * 0.5, 0), Vector3(W - 0.08, H, 1.2))
	for y: float in [0.8, H * 0.25, H * 0.5, H * 0.75, H - 0.8]:
		m("iron").box(Vector3(cx, y, -0.64), Vector3(W - 0.2, 0.5, 0.1))
		for k in 10:
			sphere("iron", Vector3(sx * (0.4 + k * 0.75), y, -0.72), 0.1, 6, 3)
	m("iron").box(Vector3(sx * (W - 0.2), H * 0.5, -0.64), Vector3(0.35, H, 0.1))
	m("silver").box(Vector3(sx * 0.15, H * 0.5, -0.66), Vector3(0.2, H, 0.08))
	for row in 6:
		for k in 3:
			glyph("void_dim", Vector3(sx * (1.6 + k * 2.2), 2.6 + row * 3.2, -0.65), Vector3(-sx, 0, 0), Vector3.UP, 0.8)
	ring_tube("gold", Vector3(0, H * 0.45, -0.68), Vector3.RIGHT, Vector3.UP, 3.4, 0.14, 40, 5)
	ring_tube("void_dim", Vector3(0, H * 0.45, -0.7), Vector3.RIGHT, Vector3.UP, 2.6, 0.06, 40, 4)
	for y: float in [3.0, H - 3.0]:
		m("iron").cyl(Vector3(sx * W - sx * 0.1, y - 1.0, 0), Vector3(sx * W - sx * 0.1, y + 1.0, 0), 0.4, 0.4, 10)


func _draw_altar(id: String) -> void:
	m("stone_dark").box(Vector3(0, 0.15, 0), Vector3(2.6, 0.3, 2.6))
	m("stone").loft([rg(0.3, 0.9, 0.9), rg(0.5, 0.7, 0.7), rg(1.25, 0.65, 0.65), rg(1.45, 0.95, 0.95), rg(1.55, 0.95, 0.95)], 8, {"cap_top": true})
	ring_tube("bronze", Vector3(0, 1.58, 0), Vector3.RIGHT, Vector3(0, 0, 1), 0.85, 0.08, 24, 5)
	for k in 4:
		var a := TAU * k / 4.0 + PI * 0.25
		taper("iron", PackedVector3Array([Vector3(cos(a) * 0.8, 1.55, sin(a) * 0.8), Vector3(cos(a) * 0.6, 2.2, sin(a) * 0.6), Vector3(cos(a) * 0.35, 2.55, sin(a) * 0.35)]), 0.09, 0.02, 4)
	# знак стихии на лицевой (к игроку, −Z) стороне
	push(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.95, -0.72)))
	push(Transform3D(Basis().scaled(Vector3.ONE * 0.35), Vector3.ZERO))
	_draw_emblem(id, false)
	pop()
	pop()
	var hint_mat := "art_stone_glow" if id == "heart_colossus" else ("art_fire_glow" if id == "core_magma_tyrant" else "art_ice_glow")
	m(hint_mat).box(Vector3(0, 0.95, -0.82), Vector3(0.12, 0.12, 0.02), Vector3(0, 0, PI * 0.25))


func _hidden_clues(fy: float) -> void:
	var g := _node(layer, "HiddenGateClues")
	# три камня-знака по пути
	var stones := [["heart_colossus", 1004.0, 346.0], ["core_magma_tyrant", 868.0, 452.0], ["heart_frost_yeti", 902.0, 418.0]]
	for e: Array in stones:
		var id := String(e[0])
		var p := gpos(float(e[1]), float(e[2]), 200.0)
		var n := _node(g, "SignStone_" + id, "", p, randf() * 0.0 + float(e[1]) * 0.01)
		_mesh_node(n, "Mesh", func() -> void:
			draw_rock("stone_dark", Vector3(0, 1.6, 0), 0.9, 2.1, 6600 + int(float(e[1])), 8, 6)
			m("moss").box(Vector3(0.1, 3.4, 0.0), Vector3(1.0, 0.1, 0.9))
			push(Transform3D(Basis().scaled(Vector3.ONE * 0.38), Vector3(0, 2.0, -0.85)))
			push(Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
			_draw_emblem(id, true)
			pop()
			pop()
		)
		_wcs_at(p + Vector3(0, 1.6, 0), Vector3(1.6, 3.2, 1.6), 0.0)
		_motes(n, "Glow", Vector3(0, 2.0, 0), Vector3(0.8, 1.0, 0.8), art_color(id), 10, 0.07, 0.25, 3.5)
		_omni(n, Vector3(0, 2.0, -1.2), art_color(id), 0.8, 4.0)
		_clear(p.x, p.z, 3.0)
	# повреждённая фреска с тремя легендарными существами
	var mp := gpos(882.0, 470.0, 200.0)
	var mural := _node(g, "Mural_ThreeBeasts", "", mp, deg_to_rad(-140.0))
	_mesh_node(mural, "Mesh", _draw_mural)
	_wcs_at(mp + Vector3(0, 2.5, 0), Vector3(9.0, 5.0, 1.2), deg_to_rad(-140.0))
	call("_sn_lore", g, "Lore_Mural", mp + Vector3(2.5, 0, 3.0), deg_to_rad(-140.0),
		"Фреска стёрта временем. Видны три существа: каменный великан с сияющим сердцем, огненный владыка из магмы и белый зверь среди льдов. Над ними — огромные врата с тремя огнями.")
	_clear(mp.x, mp.z, 7.0)
	# надпись у смотровой площадки над водопадом
	call("_sn_lore", g, "Lore_Viewpoint", gpos(998.0, 338.0, 200.0), deg_to_rad(20.0),
		"«Там, где вода срывается в облака, спит дверь без ключа. Камень, Пламя и Лёд — три сердца, три ключа.»")
	_clear(998.0, 338.0, 3.0)
	# парящие обломки и магические следы у массива
	_wm(g, "FloatingShards", func() -> void:
		rng.seed = 4646
		for k in 9:
			var a := TAU * k / 9.0
			var p := Vector3(HG_X + cos(a) * 30.0, fy + 14.0 + rng.randf() * 18.0, HG_Z + 10.0 + sin(a) * 26.0)
			draw_rock("rock_world", p, rng.randf_range(1.0, 2.6), 0.8, 4700 + k, 7, 4)
			m("void_dim").box(p + Vector3(0, -0.6, 0), Vector3(0.4, 0.06, 0.4))
	)


func _draw_mural() -> void:
	m("mural").box(Vector3(0, 2.5, 0), Vector3(9.0, 5.0, 1.0))
	m("stone_dark").box(Vector3(0, 5.1, 0), Vector3(9.4, 0.4, 1.2))
	m("stone_dark").box(Vector3(0, 0.15, 0), Vector3(9.4, 0.3, 1.2))
	m("moss").box(Vector3(-2.0, 5.33, 0), Vector3(4.0, 0.08, 1.0))
	var z := -0.52
	# каменный великан
	var gc := Vector3(-3.0, 2.4, z)
	m("art_stone_glow").box(gc + Vector3(0, 0.3, 0), Vector3(1.4, 1.6, 0.02))
	m("mural").box(gc + Vector3(0, 0.3, -0.005), Vector3(1.2, 1.4, 0.02))
	m("art_stone_glow").box(gc + Vector3(0, 1.4, 0), Vector3(0.6, 0.5, 0.02))
	for sx: float in [-1.0, 1.0]:
		m("art_stone_glow").box(gc + Vector3(sx * 0.9, 0.2, 0), Vector3(0.3, 1.4, 0.02))
		m("art_stone_glow").box(gc + Vector3(sx * 0.4, -0.95, 0), Vector3(0.35, 0.9, 0.02))
	m("art_gold_glow").box(gc + Vector3(0, 0.35, -0.01), Vector3(0.3, 0.3, 0.02), Vector3(0, 0, PI * 0.25))
	# огненный владыка
	var fc := Vector3(0, 2.4, z)
	m("art_fire_glow").tri(fc + Vector3(-1.0, -1.2, 0), fc + Vector3(1.0, -1.2, 0), fc + Vector3(0, 1.8, 0))
	m("art_fire_glow").tri(fc + Vector3(1.0, -1.2, 0), fc + Vector3(-1.0, -1.2, 0), fc + Vector3(0, 1.8, 0))
	m("mural").box(fc + Vector3(0, -0.2, -0.006), Vector3(0.9, 1.3, 0.02))
	m("art_fire_glow").box(fc + Vector3(0, 0.6, -0.01), Vector3(0.5, 0.12, 0.02))
	# ледяной зверь
	var ic := Vector3(3.0, 2.3, z)
	m("art_ice_glow").box(ic + Vector3(0, 0.1, 0), Vector3(1.6, 1.3, 0.02))
	m("mural").box(ic + Vector3(0, 0.1, -0.006), Vector3(1.35, 1.05, 0.02))
	m("art_ice_glow").box(ic + Vector3(0, 1.0, 0), Vector3(0.7, 0.55, 0.02))
	for sx: float in [-1.0, 1.0]:
		m("art_ice_glow").box(ic + Vector3(sx * 1.05, 0.0, 0), Vector3(0.28, 1.5, 0.02), Vector3(0, 0, sx * 0.25))
	# врата над ними
	m("void_dim").box(Vector3(0, 4.4, z), Vector3(2.4, 0.08, 0.02))
	for sx: float in [-1.2, 1.2]:
		m("void_dim").box(Vector3(sx, 3.95, z), Vector3(0.08, 0.9, 0.02))
	# сколы — фреска повреждена
	rng.seed = 2323
	for k in 7:
		m("stone_dark").box(Vector3(rng.randf_range(-4.2, 4.2), rng.randf_range(0.6, 4.6), z - 0.012), Vector3(rng.randf_range(0.4, 1.2), rng.randf_range(0.3, 0.8), 0.02), Vector3(0, 0, rng.randf()))


# ---------------------------------------------------------------- атмосфера: далёкие острова

func _atmosphere() -> void:
	var g := _node(layer, "Atmosphere")
	rng.seed = 2468
	var shapes: Array[ArrayMesh] = []
	for v in 4:
		shapes.append(_shared("fi_far_island_%d" % v, func() -> ArrayMesh: return _mesh_far_island(v)))
	for k in 10:
		var a := TAU * k / 10.0 + rng.randf_range(-0.2, 0.2)
		var dist := rng.randf_range(1900.0, 3300.0)
		var p := Vector3(cos(a) * dist, rng.randf_range(-120.0, 260.0), sin(a) * dist)
		var s := rng.randf_range(1.2, 3.4)
		var mi := _inst(g, "FarIsland%d" % k, shapes[k % 4], Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), p))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_motes(g, "WindLeavesForest", Vector3(-400, 40, 150), Vector3(120, 15, 120), Color(0.6, 0.75, 0.3, 0.8), 60, 0.15, -0.2, 12.0)
	_count("far_islands", 10)


func _mesh_far_island(v: int) -> ArrayMesh:
	rng.seed = 9700 + v
	var r := 60.0 + v * 12.0
	# скальное «днище» конусом вниз, зелёная верхушка, деревья-конусы, водопад
	var rings: Array = []
	for i in 6:
		var t := float(i) / 5.0
		rings.append(rg(-t * r * 1.5, r * (1.0 - t * 0.92) + rng.randf_range(-4, 4), r * (1.0 - t * 0.92) + rng.randf_range(-4, 4)))
	rings.reverse()
	m("rock_world").loft(rings, 14, {"cap_bottom": true})
	m("moss").cyl(Vector3(0, -2.0, 0), Vector3(0, 1.5, 0), r * 1.02, r * 0.96, 14)
	for k in 22:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.0, r * 0.8)
		var p := Vector3(cos(a) * d, 1.5, sin(a) * d)
		var hgt := rng.randf_range(10.0, 22.0)
		m("leaves").cyl(p, p + Vector3(0, hgt, 0), hgt * 0.32, 0.4, 7)
	for k in 3:
		var a := rng.randf() * TAU
		draw_rock("rock_world", Vector3(cos(a) * r * 0.5, 4.0, sin(a) * r * 0.5), rng.randf_range(6, 12), 1.4, 9800 + v * 10 + k, 8, 5)
	if v % 2 == 0:
		var a := rng.randf() * TAU
		var e := Vector3(cos(a), 0, sin(a)) * (r * 0.98)
		var side := Vector3(-sin(a), 0, cos(a))
		m("light_veil").quad(e - side * 5.0 + Vector3(0, 1.0, 0), e + side * 5.0 + Vector3(0, 1.0, 0), e + side * 3.0 + Vector3(0, -r * 2.6, 0) + e.normalized() * 6.0, e - side * 3.0 + Vector3(0, -r * 2.6, 0) + e.normalized() * 6.0)
	return finish("fi_far_island_%d" % v)


## Падающая вода для завес у врат (свой шейдер: полосы бегут вниз, края прозрачные).
func _water_veil_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(0.78, 0.9, 1.0, 0.6);
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	float n = noise(vec2(UV.x * 18.0, UV.y * 6.0 - TIME * 2.6)) * 0.6 + noise(vec2(UV.x * 40.0, UV.y * 14.0 - TIME * 4.2)) * 0.4;
	float edge = smoothstep(0.0, 0.15, UV.x) * smoothstep(1.0, 0.85, UV.x) * smoothstep(1.0, 0.9, UV.y);
	ALBEDO = tint.rgb * (0.65 + 0.5 * n);
	EMISSION = tint.rgb * 0.2 * n;
	ROUGHNESS = 0.08;
	ALPHA = tint.a * edge * (0.35 + 0.65 * n);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.resource_name = "water_veil"
	return mat


# ---------------------------------------------------------------- коллизии для объектов без неё

const COL_INCLUDE := ["Fence", "Crate", "Barrel", "Wagon", "Cart", "Bench", "Table", "Well", "Stall", "Sack", "Log",
	"Barrow", "Anvil", "Statue", "Boulder", "Stump", "Woodpile", "Firewood", "abandoned_equipment", "beast_skeleton",
	"Rock_Medium", "Rock_Big", "Rock_Large", "Haystack", "Hay"]
const COL_EXCLUDE := ["Chimney", "Shutter", "Window", "Roof", "Plant", "Flower", "Grass", "Clover", "Fern", "Leaf",
	"Vine", "Pebble", "Mushroom", "Smoke", "Lantern", "Banner", "Sign"]
const COL_TREES := ["Tree", "Pine", "tree"]


## Глобальный transform узла слоя (слой собирается вне дерева сцены).
func _xf(n: Node) -> Transform3D:
	if n.is_inside_tree():
		return (n as Node3D).global_transform
	var t := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c is Node3D:
		t = (c as Node3D).transform * t
		c = c.get_parent()
	return t


func _has_any(s: String, list: Array) -> bool:
	for k: String in list:
		if s.contains(k):
			return true
	return false


func _in_clear(p: Vector3) -> bool:
	var i := 0
	while i + 2 < clear.size():
		if Vector2(p.x - clear[i], p.z - clear[i + 1]).length() < clear[i + 2]:
			return true
		i += 3
	return false


func _space_blocked(b: AABB) -> bool:
	if ground_space == null:
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	var bs := BoxShape3D.new()
	bs.size = (b.size * 0.7).max(Vector3.ONE * 0.08)
	q.shape = bs
	q.transform = Transform3D(Basis(), b.get_center())
	return not ground_space.intersect_shape(q, 1).is_empty()


func _trunk(base: Vector3, sxz: float, h: float) -> void:
	var cs := CylinderShape3D.new()
	cs.radius = clampf(0.26 * sxz, 0.2, 0.7)
	cs.height = clampf(h, 2.0, 6.0)
	wshapes.append([Transform3D(Basis(), base + Vector3(0, cs.height * 0.5, 0)), cs])


func _auto_collision() -> void:
	var props := 0
	var trees := 0
	var boxes := {}
	for root_n: Node in [isl, layer]:
		for n in root_n.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh == null or not mi.visible:
				continue
			var nm := String(mi.mesh.resource_name) + " " + String(mi.name)
			var gx := _xf(mi)
			var la := mi.get_aabb()
			var gb: AABB = gx * la
			if _has_any(nm, COL_TREES) and not _has_any(nm, COL_EXCLUDE) and gb.size.y > 3.0:
				if _in_clear(gx.origin):
					continue
				var s := gx.basis.get_scale()
				_trunk(Vector3(gx.origin.x, gb.position.y, gx.origin.z), (s.x + s.z) * 0.5, gb.size.y * 0.55)
				trees += 1
				continue
			if not _has_any(nm, COL_INCLUDE) or _has_any(nm, COL_EXCLUDE):
				continue
			var sz := gb.size
			if maxf(sz.x, sz.z) < 0.6 or sz.y < 0.35 or maxf(sz.x, sz.z) > 40.0:
				continue
			if root_n == isl and _space_blocked(gb):
				continue
			var key := str(gb.get_center().snapped(Vector3.ONE * 0.05))
			if boxes.has(key):
				continue
			boxes[key] = true
			var sc := gx.basis.get_scale()
			var box := BoxShape3D.new()
			box.size = (la.size * sc).abs().max(Vector3.ONE * 0.1)
			wshapes.append([Transform3D(gx.basis.orthonormalized(), gx * la.get_center()), box])
			props += 1
	# деревья в MultiMesh (лес, луга)
	for n in isl.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		if mmi.multimesh == null or mmi.multimesh.mesh == null:
			continue
		var mname := String(mmi.multimesh.mesh.resource_name)
		if not _has_any(mname, COL_TREES) or _has_any(mname, COL_EXCLUDE):
			continue
		if String(mmi.get_path()).contains("Underside"):
			continue
		var mm := mmi.multimesh
		var maabb := mm.mesh.get_aabb()
		if maabb.size.y < 3.0:
			continue
		var gt := mmi.global_transform
		for i in mm.instance_count:
			var t := gt * mm.get_instance_transform(i)
			if _in_clear(t.origin):
				continue
			var ab: AABB = t * maabb
			var s := t.basis.get_scale()
			_trunk(Vector3(t.origin.x, ab.position.y, t.origin.z), (s.x + s.z) * 0.5, ab.size.y * 0.55)
			trees += 1
	_count("collision_props", props)
	_count("collision_trees", trees)
	flush_collision(layer, "AutoCollision")


# ---------------------------------------------------------------- жители деревни

const NPC_DIR := "res://game/npc/"

## имя, модель, где (дом или "plaza"/"spawn"/"north"), радиус прогулки, бегун, реплики
const VILLAGERS := [
	["Староста Ведомир", "elder", "plaza", 6.0, false, [
		"Добро пожаловать в деревню Последнего Фонаря, путник. Давно у нас не было героев.",
		"На севере, за старыми каменными вратами, спит Король-Скелет. Его гробница уходит глубоко под гору.",
		"Три древних сердца откроют Последние Врата. Одно из них хранит Каменный Колосс в старом колизее на западе.",
		"Если устанешь — отдохни у фонтана. Вода здесь чистая, как в первый день мира."]],
	["Кузнец Борислав", "smith", "Smithy_Workshop", 3.0, false, [
		"Подходи, не бойся — жар горна не кусается.",
		"Колосс в колизее… Мой дед видел, как камень шевельнулся. С тех пор туда никто не ходит.",
		"Бей по трещинам в его броне. Камень не любит, когда его торопят.",
		"Меч держи крепче, а щит — выше. Остальному научит бой."]],
	["Пекарь Милава", "baker", "Tavern_The_Last_Lantern", 5.0, false, [
		"Свежий хлеб! Ещё тёплый — с тмином и мёдом.",
		"По ночам из-под горы слышен гул. Будто кто-то ворочается во сне…",
		"В таверне «Последний Фонарь» рассказывают, что Король-Скелет был когда-то добрым правителем."]],
	["Торговец Радим", "merchant", "plaza_stall", 2.0, false, [
		"Ткани с южных островов! Пряности! Всё по честной цене!",
		"Говорят, за восточным водопадом есть скала с тремя знаками — камень, огонь и лёд.",
		"Огненный и Ледяной острова далеко отсюда. Но кто соберёт все три сердца — откроет то, что спрятано за водой."]],
	["Травница Зоряна", "herbalist", "Healer_House", 4.0, false, [
		"Ромашка, зверобой, горный мёд… Раны заживут быстрее, чем ты думаешь.",
		"В гробнице есть затопленное святилище. Чёрная вода там ледяная — не задерживайся в ней.",
		"Если упадёшь в бою — не бойся. Свет последнего огня вернёт тебя."]],
	["Стражник Ярополк", "guard", "north", 5.0, false, [
		"Стой! А… это ты, герой. Проходи.",
		"Врата гробницы на севере. Подойди к ним и нажми E — если хватит смелости.",
		"Мы держим стену уже двадцать лет. Но против нежити копья мало."]],
	["Фермер Добрыня", "farmer", "Grain_Warehouse", 8.0, false, [
		"Урожай в этом году добрый — земля на острове щедрая.",
		"Видал, как над лесом пролетают обломки других островов? Красота, да и только.",
		"Колизей на западе зарос травой. Только камни там странно тёплые…"]],
	["Служанка Любава", "maid", "Tavern_The_Last_Lantern", 7.0, false, [
		"В таверне сегодня жаркое! Заходи, если проголодаешься.",
		"Хозяин говорит, у Последних Врат стоит фреска с тремя зверями. Он её сам видел в молодости."]],
	["Ткачиха Велена", "weaver", "Carpenter_Workshop", 6.0, false, [
		"Эти знамёна я ткала всю зиму. Нравятся?",
		"Говорят, в Гробнице восемь залов. И в последнем — трон из костей."]],
	["Рыбак Ждан", "fisher", "spawn", 9.0, false, [
		"Рыба в озере сегодня ленивая. Как и я.",
		"С края острова видно облака внизу. Не подходи слишком близко — ветер коварный."]],
	["Малуша", "girl", "plaza", 10.0, true, [
		"Догони меня! Не догонишь!",
		"Мама говорит, Король-Скелет ворует непослушных детей. Но я не боюсь!"]],
	["Митька", "boy", "plaza", 11.0, true, [
		"Ты настоящий герой? С настоящим оружием?!",
		"Когда вырасту, тоже пойду в гробницу. Вот увидишь!"]],
]


var _npc_taken: Array[Vector3] = []


func _npc_spot(want: Vector3, radius: float) -> Vector3:
	# ищем свободное место на земле рядом с want (не в стене дома и не на другом жителе)
	for k in 64:
		var a := k * 2.399
		var r := 0.0 if k == 0 else radius * 2.5 * sqrt(float(k) / 64.0)
		var busy := false
		for t in _npc_taken:
			if Vector2(t.x - want.x - cos(a) * r, t.z - want.z - sin(a) * r).length() < 1.6:
				busy = true
		if busy:
			continue
		var p := want + Vector3(cos(a) * r, 0, sin(a) * r)
		var y := ground_y(p.x, p.z, want.y + 3.0, want.y - 12.0)
		if y < want.y - 11.0:
			continue
		if ground_space != null:
			var q := PhysicsShapeQueryParameters3D.new()
			var cs := CapsuleShape3D.new()
			cs.radius = 0.5
			cs.height = 1.6
			q.shape = cs
			q.transform = Transform3D(Basis(), Vector3(p.x, y + 1.0, p.z))
			if not ground_space.intersect_shape(q, 1).is_empty():
				continue
		_npc_taken.append(p)
		return Vector3(p.x, y + 0.05, p.z)
	push_warning("npc spot fallback " + str(want))
	return Vector3(want.x, ground_y(want.x, want.z, want.y + 12.0, want.y - 12.0) + 0.05, want.z)


func _villagers() -> void:
	var g := _node(layer, "Villagers")
	var i := 0
	for v: Array in VILLAGERS:
		var where := String(v[2])
		var want := PLAZA + Vector3(4.0, 0, 6.0)
		match where:
			"plaza":
				want = PLAZA + Vector3(cos(i * 1.7) * 8.5, 0, sin(i * 1.7) * 8.5)
			"plaza_stall":
				want = PLAZA + Vector3(10.4, 0, -5.0)
			"spawn":
				want = SPAWN + Vector3(6.0, 0, -6.0)
			"north":
				want = PLAZA + Vector3(4.0, 0, -42.0)
			_:
				if doors.has(where):
					var dd: Array = doors[where]
					want = (dd[0] as Vector3) + (dd[1] as Vector3) * 2.6
		want.y = PLAZA.y
		var pos := _npc_spot(want, 6.0)
		var n := CharacterBody3D.new()
		n.name = "Villager_%s" % String(v[1]).capitalize()
		n.set_script(load(GSDIR + "villager.gd"))
		n.position = pos
		n.set("model_path", NPC_DIR + "Villager_" + String(v[1]) + ".scn")
		n.set("display_name", String(v[0]))
		n.set("wander", float(v[3]))
		n.set("runner", bool(v[4]))
		n.set("lines", PackedStringArray(v[5]))
		n.collision_layer = 1
		n.collision_mask = 1
		g.add_child(n)
		i += 1
	_count("villagers", i)


# ---------------------------------------------------------------- жизнь у порогов: бочки, поленницы, мешки

func _draw_barrels() -> void:
	for k in 3:
		var p := Vector3(-0.55 + k * 0.62, 0, 0.08 * (k % 2))
		m("planks").cyl(p, p + Vector3(0, 0.95 - 0.12 * (k % 2), 0), 0.3, 0.3, 12)
		for y: float in [0.15, 0.75 - 0.1 * (k % 2)]:
			m("steel").cyl(p + Vector3(0, y, 0), p + Vector3(0, y + 0.05, 0), 0.315, 0.315, 12)
	m("planks").box(Vector3(0.4, 1.15, 0.0), Vector3(0.55, 0.42, 0.55))


func _draw_woodpile() -> void:
	for row in 4:
		for k in 6 - row:
			var x := -0.95 + k * 0.36 + row * 0.18
			m("wood").cyl(Vector3(x, 0.17 + row * 0.3, -0.45), Vector3(x, 0.17 + row * 0.3, 0.45), 0.15, 0.15, 7)
	m("planks").box(Vector3(0, 1.45, 0), Vector3(2.4, 0.08, 1.2))
	m("wood").box(Vector3(-1.1, 0.72, 0.45), Vector3(0.1, 1.45, 0.1))
	m("wood").box(Vector3(1.1, 0.72, 0.45), Vector3(0.1, 1.45, 0.1))


func _draw_sacks() -> void:
	for k in 4:
		var p := Vector3(-0.6 + (k % 2) * 0.55, 0.28 + (k / 2) * 0.42, (k / 2) * 0.05)
		m("clay").box(p, Vector3(0.5, 0.48, 0.36), Vector3(0, k * 0.3, 0.1 * (k % 2)), 0.9)
	m("planks").cyl(Vector3(0.65, 0, 0.1), Vector3(0.65, 0.4, 0.1), 0.28, 0.33, 10)
	m("leaves").box(Vector3(0.65, 0.45, 0.1), Vector3(0.4, 0.14, 0.4))


func _draw_garden_bench() -> void:
	m("wood").box(Vector3(0, 0.45, 0), Vector3(1.6, 0.08, 0.45))
	m("wood").box(Vector3(0, 0.8, -0.2), Vector3(1.6, 0.35, 0.06))
	for sx: float in [-0.7, 0.7]:
		m("wood").box(Vector3(sx, 0.22, 0), Vector3(0.08, 0.45, 0.4))
	for k in 3:
		m("clay").cyl(Vector3(-1.3 + k * 0.08, 0, 0.3 + k * 0.25), Vector3(-1.3 + k * 0.08, 0.32, 0.3 + k * 0.25), 0.16, 0.2, 8)
		m("flower_violet" if k != 1 else "leaves").box(Vector3(-1.3 + k * 0.08, 0.42, 0.3 + k * 0.25), Vector3(0.28, 0.2, 0.28))


func _door_life() -> void:
	var g := _node(layer, "DoorLife")
	var kinds := [["Barrels", _draw_barrels, Vector3(1.8, 1.0, 0.8)], ["Woodpile", _draw_woodpile, Vector3(2.4, 1.5, 1.2)],
		["Sacks", _draw_sacks, Vector3(1.6, 0.9, 0.8)], ["GardenBench", _draw_garden_bench, Vector3(1.8, 0.9, 0.6)]]
	var shared := {}
	for kd: Array in kinds:
		begin()
		(kd[1] as Callable).call()
		shared[kd[0]] = finish("fi_" + String(kd[0]).to_lower())
	var n := 0
	for bn: String in doors:
		var h := absi(bn.hash())
		if h % 4 == 3:
			continue
		var dd: Array = doors[bn]
		var foot: Vector3 = dd[0]
		var out: Vector3 = dd[1]
		var along := Vector3.UP.cross(out)
		var kd: Array = kinds[h % kinds.size()]
		var sgn := 1.0 if (h / 5) % 2 == 0 else -1.0
		var p := foot + along * (2.4 * sgn) + out * 0.85
		var y := ground_y(p.x, p.z, foot.y + 3.0, foot.y - 3.0)
		if y < foot.y - 1.2:
			continue
		var yaw := _yaw_of(out)
		_inst(g, _uid(String(kd[0])), shared[kd[0]], Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, y, p.z)))
		var sz: Vector3 = kd[2]
		_wcs_at(Vector3(p.x, y + sz.y * 0.5, p.z), sz, yaw)
		n += 1
	_count("door_life", n)

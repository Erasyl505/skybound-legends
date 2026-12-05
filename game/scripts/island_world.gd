extends Node3D
## Корень Первого острова: исходная сцена острова (Island) + игровой слой (GameLayer).
## При запуске убирает деревья/траву (MultiMesh) внутри новых построек и прячет заменённые объекты исходной сцены.

## Круги расчистки: x, z, радиус (тройками).
@export var clear_zones := PackedFloat32Array()
## Пути (от Island) узлов, которые заменены новыми — их прячем и отключаем их коллизию.
@export var hide_paths := PackedStringArray()


func _ready() -> void:
	var island := get_node_or_null("Island")
	if island == null:
		return
	for p in hide_paths:
		var n := island.get_node_or_null(NodePath(p))
		if n is Node3D:
			(n as Node3D).visible = false
		if n is CollisionShape3D:
			(n as CollisionShape3D).disabled = true
	_clear_vegetation(island)
	_vary_houses(island)
	# главное меню и выбор героя — при первом входе в игру (не при возврате из гробницы)
	var gs := get_node_or_null("/root/GameState")
	if gs != null and not bool(gs.get("menu_done")) and String(gs.get("spawn_point")) == "":
		var menu := Node.new()
		menu.name = "MainMenu"
		menu.set_script(load("res://game/scripts/main_menu.gd"))
		add_child(menu)
	elif gs != null:
		gs.set("menu_done", true)


func _in_zone(p: Vector3) -> bool:
	var i := 0
	while i + 2 < clear_zones.size():
		var dx := p.x - clear_zones[i]
		var dz := p.z - clear_zones[i + 1]
		if dx * dx + dz * dz < clear_zones[i + 2] * clear_zones[i + 2]:
			return true
		i += 3
	return false


func _clear_vegetation(island: Node) -> void:
	if clear_zones.is_empty():
		return
	var hidden := 0
	for mmi in island.find_children("*", "MultiMeshInstance3D", true, false):
		var mi := mmi as MultiMeshInstance3D
		var mm := mi.multimesh
		if mm == null:
			continue
		var gt := mi.global_transform
		var changed := false
		for i in mm.instance_count:
			var t := mm.get_instance_transform(i)
			if _in_zone(gt * t.origin):
				if not changed:
					mm = mm.duplicate() as MultiMesh
					mi.multimesh = mm
					changed = true
				mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), t.origin - Vector3(0, 500, 0)))
				hidden += 1
	print("[island] vegetation hidden: ", hidden)


# ---------------------------------------------------------------- разные дома

## Цвет штукатурки, черепицы и дерева у каждого дома свой — деревня не выглядит однотипной.
const WALLS := [Color(1, 0.97, 0.9), Color(1, 0.88, 0.68), Color(1, 0.85, 0.8), Color(0.88, 0.95, 0.84),
	Color(0.86, 0.9, 0.98), Color(1, 1, 1), Color(0.95, 0.82, 0.62)]
const ROOFS := [Color(1, 1, 1), Color(0.72, 0.56, 0.46), Color(0.55, 0.62, 0.74), Color(0.62, 0.74, 0.56),
	Color(0.9, 0.62, 0.56), Color(0.8, 0.78, 0.74)]
const WOODS := [Color(1, 1, 1), Color(0.62, 0.55, 0.5), Color(0.85, 0.85, 0.82), Color(0.75, 0.6, 0.5)]


func _vary_houses(island: Node) -> void:
	var bset := island.get_node_or_null("Village/Buildings")
	if bset == null:
		return
	var cache := {}
	var n := 0
	for b in bset.get_children():
		var h := absi(String(b.name).hash())
		var wall: Color = WALLS[h % WALLS.size()]
		var roof: Color = ROOFS[(h / 7) % ROOFS.size()]
		var wood: Color = WOODS[(h / 49) % WOODS.size()]
		for mi in b.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh == null:
				continue
			for s in m.mesh.get_surface_count():
				var mat := m.get_active_material(s) as StandardMaterial3D
				if mat == null:
					continue
				var tint := Color(1, 1, 1)
				var rn := mat.resource_name
				if rn == "MI_Plaster":
					tint = wall
				elif rn == "MI_RoundTiles":
					tint = roof
				elif rn.begins_with("MI_WoodTrim"):
					tint = wood
				else:
					continue
				if tint == Color(1, 1, 1):
					continue
				var key := "%s|%s" % [mat.get_instance_id(), tint.to_html()]
				var dm: StandardMaterial3D = cache.get(key)
				if dm == null:
					dm = mat.duplicate() as StandardMaterial3D
					dm.albedo_color = mat.albedo_color * tint
					cache[key] = dm
				m.set_surface_override_material(s, dm)
				n += 1
	print("[island] house variety: ", n, " surfaces, ", cache.size(), " materials")

extends SceneTree
## Диагностика: объекты без коллизии, дубликаты мешей, совпадающие плоскости (мерцание).
##   Godot --path . --script res://game/tools/probe_bugs.gd -- <scene>

var space: PhysicsDirectSpaceState3D


func _initialize() -> void:
	_run.call_deferred()


func _blocked(b: AABB) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var bs := BoxShape3D.new()
	bs.size = (b.size * 0.7).max(Vector3.ONE * 0.08)
	q.shape = bs
	q.transform = Transform3D(Basis(), b.get_center())
	q.collide_with_areas = false
	return not space.intersect_shape(q, 1).is_empty()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var path: String = a[0] if a.size() > 0 else "res://game/First_Island_World.scn"
	var w := (load(path) as PackedScene).instantiate()
	# скрипты корня (меню и т.д.) не нужны
	w.set_script(null)
	root.add_child(w)
	for i in 4:
		await physics_frame
	space = (w as Node3D).get_world_3d().direct_space_state
	var nocol := {}
	var seen := {}
	var dup := 0
	var flats: Array = []
	for n in w.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		var key := "%s|%s" % [mi.mesh.get_rid().get_id(), str(mi.global_transform.origin.snapped(Vector3.ONE * 0.01))]
		if seen.has(key):
			dup += 1
			if dup < 25:
				print("DUP ", mi.get_path(), "  ==  ", seen[key])
		else:
			seen[key] = mi.get_path()
		var s := b.size
		var mn := minf(s.x, minf(s.y, s.z))
		var mx := maxf(s.x, maxf(s.y, s.z))
		if s.y < 0.06 and mx > 0.5:
			flats.append([b, mi])
		if mn > 0.35 and mx > 1.0 and s.y > 0.5 and mx < 60.0:
			if not _blocked(b):
				var nm := String(mi.mesh.resource_name)
				if nm == "":
					nm = String(mi.name)
				var p := String(mi.get_path())
				var grp := p.get_slice("/", 3) + "/" + p.get_slice("/", 4)
				var k2 := grp + " :: " + nm
				nocol[k2] = int(nocol.get(k2, 0)) + 1
	print("DUPLICATES: ", dup)
	var keys := nocol.keys()
	keys.sort_custom(func(x: String, y: String) -> bool: return int(nocol[x]) > int(nocol[y]))
	print("NO COLLISION groups: ", keys.size())
	for k in keys.slice(0, 120):
		print("NOCOL ", nocol[k], "  ", k)
	# совпадающие плоскости: две плоские детали на одной высоте с пересечением по XZ
	var zf := 0
	for i in flats.size():
		for j in range(i + 1, flats.size()):
			var b1: AABB = flats[i][0]
			var b2: AABB = flats[j][0]
			var ib := b1.intersection(b2.grow(0.004))
			var small := minf(b1.size.x * b1.size.z, b2.size.x * b2.size.z)
			if absf(b1.get_center().y - b2.get_center().y) < 0.012 and b1.intersects(b2.grow(0.004)) and ib.size.x * ib.size.z > small * 0.3:
				zf += 1
				if zf < 40:
					print("ZFIGHT ", (flats[i][1] as Node).get_path(), "  <>  ", (flats[j][1] as Node).get_path(), "  y=", snappedf(b1.get_center().y, 0.01))
	print("ZFIGHT pairs: ", zf, " flats=", flats.size())
	# multimesh (деревья, камни)
	for n in w.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		if mmi.multimesh == null or mmi.multimesh.mesh == null:
			continue
		var mm := mmi.multimesh
		var hit := 0
		var tested := 0
		for i in range(0, mm.instance_count, maxi(1, mm.instance_count / 12)):
			var t := mmi.global_transform * mm.get_instance_transform(i)
			var ab: AABB = t * mm.mesh.get_aabb()
			if ab.size.y < 1.2:
				continue
			tested += 1
			var c := ab.get_center()
			var q := PhysicsShapeQueryParameters3D.new()
			var cs := SphereShape3D.new()
			cs.radius = 0.25
			q.shape = cs
			q.transform = Transform3D(Basis(), Vector3(t.origin.x, ab.position.y + 1.0, t.origin.z))
			if not space.intersect_shape(q, 1).is_empty():
				hit += 1
		print("MM ", mmi.get_path(), " n=", mm.instance_count, " mesh=", mm.mesh.resource_name, " h=", snappedf(mm.mesh.get_aabb().size.y, 0.1), " collided ", hit, "/", tested)
	quit()

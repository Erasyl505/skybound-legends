extends SceneTree
func _aabb(n: Node) -> AABB:
	var a := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		var mi := m as MeshInstance3D
		var b := mi.global_transform * mi.get_aabb()
		a = b if first else a.merge(b)
		first = false
	return a
func _init() -> void:
	var root := (load("res://game/First_Island_World.scn") as PackedScene).instantiate()
	get_root().add_child(root)
	await process_frame
	var bs := root.find_child("Buildings", true, false)
	for b in bs.get_children():
		var ab := _aabb(b)
		var c := ab.get_center()
		var d := b.find_child("door_front", false, false)
		var s := ""
		if d != null:
			var dc := _aabb(d).get_center()
			var o := dc - c
			o.y = 0
			s = "door (%.1f,%.1f,%.1f) out (%.2f,%.2f)" % [dc.x, dc.y, dc.z, o.normalized().x, o.normalized().z]
		print("%s c=(%.1f,%.1f,%.1f) size=(%.1f,%.1f,%.1f) %s" % [b.name, c.x, c.y, c.z, ab.size.x, ab.size.y, ab.size.z, s])
	quit()

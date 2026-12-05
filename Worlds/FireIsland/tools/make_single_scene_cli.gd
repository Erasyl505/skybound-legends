extends SceneTree
## Один файл: остров + данж + скрипты, без внешних ресурсов.

var seen := {}

func _own(n: Node, r: Node) -> void:
	for c in n.get_children():
		c.owner = r
		_own(c, r)

func _loc(v) -> void:
	if v is Array:
		for x in v:
			_loc(x)
		return
	if v is Dictionary:
		for k in v:
			_loc(v[k])
		return
	if not (v is Resource) or v is Script:
		return
	var r := v as Resource
	if seen.has(r):
		return
	seen[r] = true
	if r.resource_path != "" and not r.resource_path.contains("::"):
		r.resource_path = ""
	if r is Mesh:
		for i in (r as Mesh).get_surface_count():
			_loc((r as Mesh).surface_get_material(i))
	for p in r.get_property_list():
		if p["usage"] & PROPERTY_USAGE_STORAGE and (p["type"] == TYPE_OBJECT or p["type"] == TYPE_ARRAY or p["type"] == TYPE_DICTIONARY):
			_loc(r.get(p["name"]))

func _initialize() -> void:
	var ps: PackedScene = load("res://Worlds/FireIsland/FireIslandExplore.tscn")
	var root := ps.instantiate()
	root.name = "МагмаОстров"
	for n in root.find_children("*", "", true, false):
		n.scene_file_path = ""
	_own(root, root)
	var cache := {}
	var all: Array = [root]
	all.append_array(root.find_children("*", "", true, false))
	for n: Node in all:
		for p in n.get_property_list():
			if p["usage"] & PROPERTY_USAGE_STORAGE and (p["type"] == TYPE_OBJECT or p["type"] == TYPE_ARRAY):
				_loc(n.get(p["name"]))
		var sc := n.get_script() as GDScript
		if sc == null:
			continue
		var vals := {}
		for p in n.get_property_list():
			if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and p["usage"] & PROPERTY_USAGE_STORAGE:
				vals[p["name"]] = n.get(p["name"])
		var meta := {}
		for k in n.get_meta_list():
			meta[k] = n.get_meta(k)
		if not cache.has(sc.resource_path):
			var g := GDScript.new()
			g.source_code = sc.source_code
			g.reload()
			cache[sc.resource_path] = g
		n.set_script(cache[sc.resource_path])
		for k in vals:
			n.set(k, vals[k])
		for k in meta:
			n.set_meta(k, meta[k])
	var out := PackedScene.new()
	print("pack ", error_string(out.pack(root)), " resources localized: ", seen.size())
	var path: String = OS.get_cmdline_user_args()[0]
	print("save ", error_string(ResourceSaver.save(out, path, ResourceSaver.FLAG_COMPRESS if path.ends_with(".scn") else 0)))
	root.free()
	quit()

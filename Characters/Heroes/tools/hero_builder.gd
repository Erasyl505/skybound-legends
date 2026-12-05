extends "res://Characters/Heroes/tools/hero_anim_ext.gd"
## Сборка героя в сцену: скелет из Node3D-шарниров, меши на костях, материалы, анимации, скрипт.

const HeroMaterials := preload("res://Characters/Heroes/tools/hero_materials.gd")
const HERO_SCRIPT := "res://Characters/Heroes/scripts/hero_model.gd"

var mats := {}
var matlib: HeroMaterials
var paths := {}


func build(p: Dictionary, lib: HeroMaterials) -> Node3D:
	matlib = lib
	mats = lib.make_set(p)
	setup_body(p)
	build_body()
	build_gear()
	var root := assemble()
	var ap := build_animations(root, paths)
	ap.autoplay = &"idle"
	return root


func assemble() -> Node3D:
	var root := Node3D.new()
	root.name = String(P["id"]).capitalize()
	var model := Node3D.new()
	model.name = "Model"
	root.add_child(model)
	var nodes := {}
	for bn in bone_order:
		var b: Dictionary = bones[bn]
		var n := Node3D.new()
		n.name = bn
		var parent: Node3D = model if b["parent"] == "" else nodes[b["parent"]]
		var po: Vector3 = Vector3.ZERO if b["parent"] == "" else bones[b["parent"]]["origin"]
		n.position = b["origin"] - po
		parent.add_child(n)
		nodes[bn] = n
		paths[bn] = String(root.get_path_to(n)) if n.is_inside_tree() else _rel_path(root, n)
		if meshes.has(bn) and not (meshes[bn] as HMesh).is_empty():
			var mi := MeshInstance3D.new()
			mi.name = bn + "Mesh"
			var mesh := (meshes[bn] as HMesh).commit(mats, b["origin"])
			mesh.resource_name = String(P["id"]) + "_" + bn
			mi.mesh = mesh
			n.add_child(mi)
	return root


func _rel_path(root: Node, n: Node) -> String:
	var parts: Array[String] = []
	var c := n
	while c != root and c != null:
		parts.push_front(String(c.name))
		c = c.get_parent()
	return "/".join(parts)


func tri_total() -> int:
	var t := 0
	for k in meshes:
		t += (meshes[k] as HMesh).tri_count()
	return t

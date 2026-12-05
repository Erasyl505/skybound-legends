extends SceneTree
## Собирает 6 героев и сохраняет их сцены в res://Characters/Heroes/models/.
## Запуск: Godot --headless --path <проект> --script res://Characters/Heroes/tools/build_heroes_cli.gd

const Builder := preload("res://Characters/Heroes/tools/hero_builder.gd")
const Defs := preload("res://Characters/Heroes/tools/hero_defs.gd")
const Mats := preload("res://Characters/Heroes/tools/hero_materials.gd")
const HeroData := preload("res://Characters/Heroes/scripts/hero_data.gd")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(HeroData.MODELS_DIR))
	var lib := Mats.new()
	lib.make_textures()
	for d in Defs.all():
		var id: String = d["id"]
		var b := Builder.new()
		var h: Node3D = b.build(d, lib)
		var info: Dictionary = HeroData.HEROES[id]
		h.name = String(info["scene"]).get_basename()
		h.set_script(load(Builder.HERO_SCRIPT))
		h.set("hero_id", id)
		h.set("hero_name", info["name"])
		h.set("hero_class", info["cls"])
		h.set("female", info["female"])
		h.set("height", info["height"])
		_own(h, h)
		var ps := PackedScene.new()
		var err := ps.pack(h)
		if err == OK:
			err = ResourceSaver.save(ps, HeroData.scene_path(id), ResourceSaver.FLAG_COMPRESS)
		print("hero ", id, " tris=", b.tri_total(), " save=", error_string(err))
		h.free()
	quit()


func _own(n: Node, owner_node: Node) -> void:
	for c in n.get_children():
		c.owner = owner_node
		_own(c, owner_node)

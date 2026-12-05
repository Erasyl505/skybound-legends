extends SceneTree
## Собирает жителей деревни: res://game/npc/Villager_<id>.scn (модель + анимации idle/walk/…).
##   Godot --headless --path . --script res://game/tools/build_villagers.gd

const Builder := preload("res://game/tools/villager_builder.gd")
const Defs := preload("res://Characters/Heroes/tools/hero_defs.gd")
const Mats := preload("res://Characters/Heroes/tools/hero_materials.gd")
const OUT := "res://game/npc/"


static func colors(skin: Color, hair: Color, a: Color, b: Color, c: Color, leather: Color) -> Dictionary:
	return {
		"skin": skin, "lips": skin.lerp(Color(0.76, 0.42, 0.4), 0.33), "hair": hair, "iris": Color(0.2, 0.12, 0.06),
		"cloth_a": a, "cloth_b": b, "cloth_c": c,
		"leather_a": leather, "leather_b": leather.lightened(0.12),
		"steel": Color(0.6, 0.6, 0.62), "steel_dark": Color(0.25, 0.25, 0.27), "gold": Color(0.7, 0.55, 0.3),
		"wrap": leather.darkened(0.2), "rune": Color(0.9, 0.7, 0.4), "wood": Color(0.25, 0.16, 0.09),
	}


## Жители: id, на основе какого тела, рост, причёска, цвета, фартук.
static func villagers() -> Array:
	var linen := Color(0.78, 0.72, 0.6)
	return [
		["smith", "ryujin", 1.84, "ryujin", colors(Color(0.78, 0.58, 0.44), Color(0.12, 0.08, 0.05), Color(0.42, 0.36, 0.3), Color(0.22, 0.2, 0.18), Color(0.3, 0.22, 0.14), Color(0.22, 0.14, 0.08)), true],
		["baker", "hana", 1.66, "hana", colors(Color(0.93, 0.78, 0.66), Color(0.55, 0.32, 0.14), linen, Color(0.55, 0.22, 0.18), Color(0.92, 0.9, 0.84), Color(0.35, 0.22, 0.12)), true],
		["farmer", "kai", 1.76, "ren", colors(Color(0.84, 0.64, 0.5), Color(0.42, 0.28, 0.14), Color(0.45, 0.52, 0.3), Color(0.32, 0.26, 0.18), Color(0.55, 0.45, 0.3), Color(0.3, 0.2, 0.11)), false],
		["maid", "mei", 1.62, "yuna", colors(Color(0.95, 0.82, 0.72), Color(0.78, 0.6, 0.32), Color(0.38, 0.5, 0.68), Color(0.28, 0.33, 0.5), Color(0.9, 0.88, 0.82), Color(0.3, 0.2, 0.12)), true],
		["elder", "ryujin", 1.72, "kai", colors(Color(0.86, 0.7, 0.58), Color(0.72, 0.72, 0.7), Color(0.4, 0.3, 0.42), Color(0.25, 0.2, 0.26), Color(0.7, 0.6, 0.4), Color(0.28, 0.2, 0.14)), false],
		["merchant", "kai", 1.74, "ryujin", colors(Color(0.72, 0.52, 0.38), Color(0.06, 0.05, 0.05), Color(0.6, 0.24, 0.18), Color(0.3, 0.16, 0.12), Color(0.85, 0.65, 0.3), Color(0.25, 0.15, 0.1)), false],
		["herbalist", "yuna", 1.64, "mei", colors(Color(0.9, 0.74, 0.6), Color(0.3, 0.16, 0.08), Color(0.35, 0.45, 0.3), Color(0.4, 0.3, 0.22), Color(0.82, 0.78, 0.66), Color(0.3, 0.2, 0.12)), true],
		["guard", "ryujin", 1.86, "ren", colors(Color(0.8, 0.62, 0.5), Color(0.2, 0.13, 0.07), Color(0.3, 0.32, 0.42), Color(0.2, 0.2, 0.24), Color(0.65, 0.5, 0.25), Color(0.18, 0.12, 0.08)), false],
		["girl", "mei", 1.4, "hana", colors(Color(0.94, 0.8, 0.7), Color(0.6, 0.3, 0.12), Color(0.7, 0.45, 0.5), Color(0.5, 0.3, 0.36), Color(0.95, 0.92, 0.86), Color(0.32, 0.2, 0.12)), false],
		["boy", "kai", 1.38, "kai", colors(Color(0.86, 0.66, 0.52), Color(0.25, 0.15, 0.08), Color(0.55, 0.5, 0.38), Color(0.3, 0.26, 0.2), Color(0.5, 0.42, 0.3), Color(0.3, 0.2, 0.12)), false],
		["fisher", "ren", 1.78, "yuna", colors(Color(0.76, 0.56, 0.42), Color(0.35, 0.22, 0.1), Color(0.3, 0.4, 0.45), Color(0.24, 0.22, 0.2), Color(0.6, 0.55, 0.45), Color(0.26, 0.18, 0.1)), false],
		["weaver", "hana", 1.68, "mei", colors(Color(0.88, 0.7, 0.58), Color(0.1, 0.07, 0.06), Color(0.62, 0.52, 0.3), Color(0.45, 0.24, 0.3), Color(0.85, 0.8, 0.7), Color(0.3, 0.2, 0.12)), true],
	]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var lib := Mats.new()
	lib.make_textures()
	var seed_i := 300
	for v: Array in villagers():
		var d: Dictionary = Defs.by_id(String(v[1])).duplicate(true)
		var id := String(v[0])
		seed_i += 7
		d["id"] = id
		d["name"] = id
		d["cls"] = "villager"
		d["villager"] = true
		d["seed"] = seed_i
		d["height"] = float(v[2])
		var hair := Defs.by_id(String(v[3]))
		if not hair.is_empty():
			d["hair"] = (hair["hair"] as Dictionary).duplicate(true)
		d["colors"] = v[4]
		d["apron"] = bool(v[5])
		d["torso_mat"] = "cloth_a"
		d["arm_mat"] = "cloth_a"
		d["leg_mat"] = "cloth_b"
		d["boot_mat"] = "leather_a"
		var b := Builder.new()
		var h: Node3D = b.build(d, lib)
		h.name = "Villager_" + id.capitalize()
		h.set_script(load(Builder.HERO_SCRIPT))
		h.set("hero_id", id)
		h.set("hero_name", id)
		h.set("female", bool(d["female"]))
		h.set("height", float(d["height"]))
		_own(h, h)
		var ps := PackedScene.new()
		var err := ps.pack(h)
		if err == OK:
			err = ResourceSaver.save(ps, OUT + "Villager_" + id + ".scn", ResourceSaver.FLAG_COMPRESS)
		print("villager ", id, " tris=", b.tri_total(), " save=", error_string(err))
		h.free()
	quit()


func _own(n: Node, owner_node: Node) -> void:
	for c in n.get_children():
		c.owner = owner_node
		_own(c, owner_node)

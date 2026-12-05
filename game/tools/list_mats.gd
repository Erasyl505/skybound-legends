extends SceneTree
func _initialize() -> void:
	var W = load("res://Worlds/FireIsland/tools/fire_sanctum.gd")
	var w = W.new()
	w.setup_fire()
	w.call("_sn_mats")
	var ks: Array = w.mats.keys()
	ks.sort()
	print("MATS ", " ".join(PackedStringArray(ks)))
	var ts: Array = w.textures.keys()
	print("TEX ", " ".join(PackedStringArray(ts)))
	quit()

extends RefCounted
## Собирает и сохраняет Огненный остров: FireIsland.scn (мир) и FireIslandExplore.tscn (мир + персонаж).


static func rebuild() -> Error:
	var t0 := Time.get_ticks_msec()
	var W = load("res://Worlds/FireIsland/tools/fire_sanctum.gd")
	var w = W.new()
	var root: Node3D = w.build_world()
	print("build: ", Time.get_ticks_msec() - t0, " ms")
	print("stats: ", w.stats)
	var err: Error = w.save_world(root)
	root.free()
	print("save: ", Time.get_ticks_msec() - t0, " ms, err ", err)
	if err != OK:
		return err
	err = w.save_explore_scene()
	print("explore scene err ", err)
	return err

extends SceneTree
## Сборка игровых сцен Первого острова (без внешних программ, только Godot):
##   Godot_console.exe --path <проект> --script res://game/tools/build_game.gd [-- island dungeon final artifacts]
## Без аргументов собирает всё. Исходная сцена острова не меняется — она подключается как вложенная сцена.

const FI := preload("res://game/tools/fi_island.gd")
const FD := preload("res://game/tools/fi_dungeon.gd")
const FF := preload("res://game/tools/fi_final.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var all := args.is_empty()
	var ok := true
	if all or "artifacts" in args:
		var b = FI.new()
		b.setup_first()
		var err: Error = b.save_artifact_scenes()
		print("artifacts: ", err)
		ok = ok and err == OK
	if all or "dungeon" in args:
		var t0 := Time.get_ticks_msec()
		var b = FD.new()
		b.setup_first()
		var r: Node3D = b.build_dungeon()
		var err: Error = b._pack_save(r, "res://game/SkeletonKingDungeon.scn")
		print("dungeon: ", err, "  ", Time.get_ticks_msec() - t0, " ms")
		ok = ok and err == OK
	if all or "final" in args:
		var t0 := Time.get_ticks_msec()
		var b = FF.new()
		b.setup_first()
		var r: Node3D = b.build_final()
		var err: Error = b._pack_save(r, "res://game/FinalChamber.scn")
		print("final: ", err, "  ", Time.get_ticks_msec() - t0, " ms")
		ok = ok and err == OK
	if all or "island" in args:
		var t0 := Time.get_ticks_msec()
		var err: Error = await _build_island()
		print("island: ", err, "  ", Time.get_ticks_msec() - t0, " ms")
		ok = ok and err == OK
	print("BUILD ", "OK" if ok else "FAIL")
	quit(0 if ok else 1)


func _build_island() -> Error:
	var root := Node3D.new()
	root.name = "FirstIslandWorld"
	var ps := load(FI.ISLAND_SCENE) as PackedScene
	var island := ps.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	island.name = "Island"
	root.add_child(island)
	get_root().add_child(root)
	for i in 4:
		await physics_frame
	var b = FI.new()
	b.setup_first()
	b.ground_space = root.get_world_3d().direct_space_state
	var layer: Node3D = b.build_layer(island)
	get_root().remove_child(root)
	root.add_child(layer)
	root.set_script(load("res://game/scripts/island_world.gd"))
	root.set("clear_zones", b.clear)
	root.set("hide_paths", b.hide)
	return b._pack_save(root, "res://game/First_Island_World.scn")

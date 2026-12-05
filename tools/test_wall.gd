extends SceneTree
var frames := 0
var cam: Camera3D
var shots := [[Vector3(0,2,-7), "neg_z"], [Vector3(0,2,7), "pos_z"]]
var idx := 0
func _initialize() -> void:
	var root := Node3D.new(); get_root().add_child(root)
	var V := "res://assets/village/glTF/"
	for p in [["Wall_Plaster_Door_Flat", -2.0], ["Wall_UnevenBrick_Window_Wide_Flat", 0.0], ["Wall_Plaster_Straight", 2.0]]:
		var n: Node3D = (load(V + p[0] + ".gltf") as PackedScene).instantiate(); n.position.x = p[1]; root.add_child(n)
	var c: Node3D = (load(V + "Corner_Exterior_Brick.gltf") as PackedScene).instantiate(); c.position.x = 3.0; root.add_child(c)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 30, 0); root.add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.5,0.6,0.7); env.environment.ambient_light_color = Color(0.6,0.6,0.6); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; root.add_child(env)
	cam = Camera3D.new(); root.add_child(cam)
func _process(_d: float) -> bool:
	frames += 1
	if frames == 2:
		cam.position = shots[idx][0]; cam.look_at(Vector3(0,1.5,0))
	if frames == 12:
		get_root().get_texture().get_image().save_png("C:/Users/DM/AppData/Local/Temp/claude/s/927120336520/scratchpad/wall_%s.png" % shots[idx][1])
		idx += 1; frames = 0
		if idx >= shots.size(): return true
	return false

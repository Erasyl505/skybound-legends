extends SceneTree
# Windowed render of every camera in the island scene:  godot --path . --resolution 1600x900 --script tools/render_previews.gd -- [out_dir] [CAM_a,CAM_b]
var cams: Array = []
var idx := 0
var frames := 0
var out_dir := "res://previews/"
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out_dir = args[0]
	var only: PackedStringArray = args[1].split(",") if args.size() > 1 else PackedStringArray()
	var ps: PackedScene = load("res://First_Island_Floating_Village.tscn")
	var s := ps.instantiate(); get_root().add_child(s)
	for c in s.get_node("Cameras").get_children():
		if only.is_empty() or c.name in only: cams.append(c)
	print("cameras: ", cams.size())
func _process(_d: float) -> bool:
	if idx >= cams.size(): return true
	frames += 1
	if frames == 1: (cams[idx] as Camera3D).make_current()
	var need := 90 if idx == 0 else 40
	if frames >= need:
		var img := get_root().get_texture().get_image()
		var p: String = out_dir.path_join(String(cams[idx].name) + ".png")
		img.save_png(p); print("SHOT ", p)
		idx += 1; frames = 0
	return false

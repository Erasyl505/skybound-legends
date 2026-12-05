extends SceneTree
func _init() -> void:
	var f := FileAccess.get_file_as_bytes("res://island/probe.bin")
	var l1 := f.decode_u32(0); var l2 := f.decode_u32(4); var l3 := f.decode_u32(8)
	var o := 12
	print("V3 ", bytes_to_var(f.slice(o, o + l1))); o += l1
	print("COL ", bytes_to_var(f.slice(o, o + l2))); o += l2
	print("I32 ", bytes_to_var(f.slice(o, o + l3)))
	quit()

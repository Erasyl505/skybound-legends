extends "res://Characters/Heroes/tools/hero_builder.gd"
## Жители деревни — тем же генератором, что и герои (тело, лицо, причёска, анимации),
## но в простой крестьянской одежде и без оружия: рубаха/туника или длинное платье, пояс, фартук.


func build_gear() -> void:
	if not P.get("villager", false):
		super.build_gear()
		return
	_grips()
	gear_villager()
	side = 1.0


func gear_villager() -> void:
	var shirt: String = "cloth_a"
	var trim: String = "cloth_c"
	side = 1.0
	# рубаха / лиф платья
	on("Chest", false)
	m(shirt)
	torso_shell(0.675 * H, y_sh + 0.004 * H, 10, 0.01, 30)
	trim_ring(y_sh + 0.003 * H, 0.012, 0.004, trim)
	on("Spine", false)
	m(shirt)
	torso_shell(y_waist - 0.01 * H, 0.69 * H, 5, 0.009, 30)
	# подол: у мужчин туника до середины бедра, у женщин длинная юбка
	var y0 := y_waist - 0.01 * H
	var y1: float = (y_hip - 0.12 * H) if not fem else (y_knee - 0.2 * H)
	var fl := 0.35 if not fem else 0.7
	var skirt_mat: String = shirt if not fem else "cloth_b"
	for s in [1.0, -1.0]:
		side = s
		on(sb("Thigh"))
		m(skirt_mat)
		skirt(y0, y1, 0.0, 2.1, 0.016, fl)
		skirt_hem(y0, y1 + 0.004, 0.0, 2.1, 0.016, fl, 0.005, trim)
		on("Hips")
		m(skirt_mat)
		skirt(y0, y1 - 0.01 * H, 2.12, PI, 0.018, fl)
		skirt_hem(y0, y1 - 0.01 * H + 0.004, 2.12, PI, 0.018, fl, 0.005, trim)
	side = 1.0
	# фартук спереди
	if P.get("apron", false):
		on("Hips", false)
		m("leather_b" if not fem else "cloth_c")
		var path := PackedVector3Array()
		var half := PackedVector3Array()
		for i in 7:
			var t := i / 6.0
			var y := lerpf(y_waist + 0.01 * H, y1 + 0.03 * H, t)
			path.append(skirt_pt(y, 0.0, y0, 0.03 + 0.01 * t, fl * 0.6) + Vector3(0, 0, 0.004))
			half.append(Vector3(0.11 + 0.03 * t, 0, 0))
		cur.ribbon(path, half)
	# пояс
	belt(y_waist - 0.01 * H, 0.025 * H, 0.022, "leather_b", "Hips")
	on("Hips", false)
	m("leather_a")
	cur.box(torso_pt(y_waist - 0.01 * H, 0.6, 0.03) + Vector3(0, -0.04, 0), Vector3(0.07, 0.08, 0.035), Basis(Vector3.UP, 0.6))
	# закатанные рукава / нарукавники и обмотки на голенях
	for s in [1.0, -1.0]:
		side = s
		_bracer("leather_a", "leather_b", 0.6)
		if not fem:
			_leg_wraps()
	side = 1.0

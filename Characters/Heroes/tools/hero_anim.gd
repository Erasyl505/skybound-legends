extends "res://Characters/Heroes/tools/hero_gear.gd"
## Анимации героев (ключевые позы → дорожки вращения шарниров).
## Углы в градусах: X+ у рук/ног — назад, у корпуса — наклон вперёд; Z+ у левой руки — в сторону от тела.
## Правая сторона задаётся теми же числами, что и левая (зеркалим автоматически через ключи "...R").

const BONES := ["Hips", "Spine", "Chest", "Neck", "Head", "UpperArmL", "ForearmL", "HandL", "UpperArmR", "ForearmR", "HandR",
	"ThighL", "ShinL", "FootL", "ThighR", "ShinR", "FootR", "WeaponR", "WeaponL", "Ponytail"]


## Базовая стойка класса.
func stance() -> Dictionary:
	var p := {
		"UpperArmL": Vector3(-4, 0, 9), "ForearmL": Vector3(-14, 0, 0), "HandL": Vector3(0, 0, 0),
		"UpperArmR": Vector3(-4, 0, -9), "ForearmR": Vector3(-14, 0, 0), "HandR": Vector3(0, 0, 0),
		"ThighL": Vector3(-2, 0, 3), "ThighR": Vector3(1, 0, -3), "ShinL": Vector3(4, 0, 0), "ShinR": Vector3(3, 0, 0),
		"FootL": Vector3(-2, 0, 0), "FootR": Vector3(-2, 0, 0),
	}
	match P["cls"]:
		"swordsman":
			p["UpperArmR"] = Vector3(-18, 8, -12)
			p["ForearmR"] = Vector3(-38, 0, 0)
			p["HandR"] = Vector3(0, 0, -8)
			p["WeaponR"] = Vector3(30, 18, 0)
			p["UpperArmL"] = Vector3(-6, 0, 10)
			p["ForearmL"] = Vector3(-22, 0, 0)
			p["ThighL"] = Vector3(-7, 0, 5)
			p["ThighR"] = Vector3(6, 0, -6)
			p["ShinL"] = Vector3(6, 0, 0)
			p["ShinR"] = Vector3(10, 0, 0)
			p["FootR"] = Vector3(-6, 0, 0)
			p["Chest"] = Vector3(0, -6, 0)
			p["Head"] = Vector3(0, 6, 0)
			p["Hips"] = Vector3(0, 4, 0)
		"paladin":
			p["UpperArmR"] = Vector3(-14, 0, -12)
			p["ForearmR"] = Vector3(-30, 0, 0)
			p["HandR"] = Vector3(0, 0, -6)
			p["WeaponR"] = Vector3(48, 10, 0)
			p["UpperArmL"] = Vector3(-4, 0, 14)
			p["ForearmL"] = Vector3(-18, 0, 0)
			p["ThighL"] = Vector3(-3, 0, 7)
			p["ThighR"] = Vector3(2, 0, -7)
			p["ShinL"] = Vector3(4, 0, 0)
			p["ShinR"] = Vector3(4, 0, 0)
			p["Chest"] = Vector3(-3, 0, 0)
			p["Head"] = Vector3(-2, 0, 0)
		"archer":
			p["UpperArmL"] = Vector3(-10, 0, 10)
			p["ForearmL"] = Vector3(-26, 0, 0)
			p["HandL"] = Vector3(0, 0, 0)
			p["WeaponL"] = Vector3(-8, 75, 14)
			p["UpperArmR"] = Vector3(-3, 0, -9)
			p["ForearmR"] = Vector3(-16, 0, 0)
			p["ThighL"] = Vector3(-4, 0, 4)
			p["ThighR"] = Vector3(4, 0, -4)
			p["ShinL"] = Vector3(5, 0, 0)
			p["ShinR"] = Vector3(7, 0, 0)
			p["Hips"] = Vector3(0, -5, 0)
			p["Chest"] = Vector3(0, 4, 0)
	return p


func _pose(base: Dictionary, over: Dictionary) -> Dictionary:
	var p := base.duplicate()
	for k in over:
		p[k] = over[k]
	return p


func _add(base: Dictionary, delta: Dictionary) -> Dictionary:
	var p := base.duplicate()
	for k in delta:
		if k == "y" or k == "z" or k == "x":
			p[k] = float(p.get(k, 0.0)) + float(delta[k])
		else:
			p[k] = (p.get(k, Vector3.ZERO) as Vector3) + (delta[k] as Vector3)
	return p


## Создаёт анимацию из ключей [[время, поза], ...]. Поза: кость → Vector3 (градусы); "y"/"z" — смещение таза (м).
func make_anim(keys: Array, length: float, loop: bool, paths: Dictionary) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var hips_rest: Vector3 = origin("Hips")
	for bn in BONES:
		if not paths.has(bn):
			continue
		var used := false
		for kf in keys:
			if (kf[1] as Dictionary).has(bn):
				used = true
		var t := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(t, NodePath(paths[bn] + ":rotation"))
		a.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC)
		for kf in keys:
			var v: Vector3 = (kf[1] as Dictionary).get(bn, Vector3.ZERO)
			a.track_insert_key(t, kf[0], Vector3(deg_to_rad(v.x), deg_to_rad(v.y), deg_to_rad(v.z)))
	var tp := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(tp, NodePath(paths["Hips"] + ":position"))
	a.track_set_interpolation_type(tp, Animation.INTERPOLATION_CUBIC)
	for kf in keys:
		var d: Dictionary = kf[1]
		a.track_insert_key(tp, kf[0], hips_rest + Vector3(float(d.get("x", 0.0)), float(d.get("y", 0.0)), float(d.get("z", 0.0))))
	return a


func build_animations(root: Node3D, paths: Dictionary) -> AnimationPlayer:
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	var lib := AnimationLibrary.new()
	var base := stance()
	var cls: String = P["cls"]
	# ---- idle: дыхание, лёгкое покачивание.
	var br := 2.0 if cls != "paladin" else 1.6
	var idle := [
		[0.0, base],
		[1.5, _add(base, {"Chest": Vector3(-br, 0, 0), "Spine": Vector3(-0.8, 0, 0), "Head": Vector3(1.5, 2, 0), "UpperArmL": Vector3(0, 0, 1.5),
			"UpperArmR": Vector3(0, 0, -1.5), "ForearmL": Vector3(-2, 0, 0), "Ponytail": Vector3(3, 0, 2), "y": 0.004})],
		[3.0, base]]
	lib.add_animation(&"idle", make_anim(idle, 3.0, true, paths))
	# ---- walk / run.
	lib.add_animation(&"walk", make_anim(_cycle(base, false), 1.0, true, paths))
	lib.add_animation(&"run", make_anim(_cycle(base, true), 0.68 if cls != "paladin" else 0.76, true, paths))
	# ---- jump / fall.
	var jump := [[0.0, _add(base, {"ThighL": Vector3(-20, 0, 0), "ShinL": Vector3(30, 0, 0), "ThighR": Vector3(-15, 0, 0), "ShinR": Vector3(25, 0, 0),
			"Spine": Vector3(10, 0, 0), "y": -0.08})],
		[0.15, _add(base, {"ThighL": Vector3(-45, 0, 0), "ShinL": Vector3(70, 0, 0), "ThighR": Vector3(10, 0, 0), "ShinR": Vector3(40, 0, 0),
			"UpperArmL": Vector3(-30, 0, 15), "UpperArmR": Vector3(-25, 0, -15), "Spine": Vector3(5, 0, 0), "Ponytail": Vector3(-15, 0, 0)})],
		[0.5, _add(base, {"ThighL": Vector3(-35, 0, 0), "ShinL": Vector3(55, 0, 0), "ThighR": Vector3(-5, 0, 0), "ShinR": Vector3(35, 0, 0),
			"UpperArmL": Vector3(-20, 0, 25), "UpperArmR": Vector3(-15, 0, -25), "Ponytail": Vector3(-25, 0, 0)})]]
	lib.add_animation(&"jump", make_anim(jump, 0.5, false, paths))
	var fall := [[0.0, jump[2][1]], [0.4, _add(base, {"ThighL": Vector3(-25, 0, 0), "ShinL": Vector3(35, 0, 0), "ThighR": Vector3(-10, 0, 0),
		"ShinR": Vector3(25, 0, 0), "UpperArmL": Vector3(-10, 0, 35), "UpperArmR": Vector3(-10, 0, -35), "Ponytail": Vector3(-35, 0, 0)})],
		[0.8, jump[2][1]]]
	lib.add_animation(&"fall", make_anim(fall, 0.8, true, paths))
	# ---- атаки и поза для экрана выбора.
	var atk := _attacks(base)
	lib.add_animation(&"attack", make_anim(atk[0], atk[1], false, paths))
	lib.add_animation(&"attack2", make_anim(atk[2], atk[3], false, paths))
	var pose: Dictionary = _hero_pose(base)
	var pose_b := _add(pose, {"Chest": Vector3(-1.5, 0, 0), "Head": Vector3(1, -2, 0), "Ponytail": Vector3(5, 0, 4), "y": 0.003})
	lib.add_animation(&"pose", make_anim([[0.0, pose], [2.0, pose_b], [4.0, pose]], 4.0, true, paths))
	lib.add_animation(&"RESET", make_anim([[0.0, base]], 0.001, false, paths))
	ap.add_animation_library(&"", lib)
	root.add_child(ap)
	return ap


func _cycle(base: Dictionary, run: bool) -> Array:
	var cls: String = P["cls"]
	var th := 42.0 if run else 24.0
	var kn := 75.0 if run else 38.0
	var arm := 38.0 if run else 18.0
	var lean := 12.0 if run else 3.0
	var bob := 0.045 if run else 0.022
	if cls == "paladin":
		th *= 0.85
		arm *= 0.6
		bob *= 0.8
	var b := base.duplicate()
	b["Spine"] = Vector3(lean, 0, 0)
	b["Chest"] = Vector3(lean * 0.4, 0, 0)
	b["Head"] = Vector3(-lean * 0.8, 0, 0)
	b["ThighL"] = Vector3(0, 0, 2)
	b["ThighR"] = Vector3(0, 0, -2)
	b["Hips"] = Vector3.ZERO
	if run:
		b["ForearmL"] = Vector3(-70, 0, 0)
		b["ForearmR"] = Vector3(-70, 0, 0)
	else:
		b["ForearmL"] = Vector3(-20, 0, 0)
		b["ForearmR"] = Vector3(-20, 0, 0)
	# Оружейная рука держит оружие ровнее.
	var wr := 1.0
	var wl := 1.0
	if cls == "swordsman":
		b["UpperArmR"] = Vector3(10 if run else 0, 0, -14)
		b["ForearmR"] = Vector3(-35, 0, 0)
		b["WeaponR"] = Vector3(55 if run else 40, 15, 0)
		wr = 0.3
	elif cls == "paladin":
		b["UpperArmR"] = Vector3(-10, 0, -14)
		b["ForearmR"] = Vector3(-35, 0, 0)
		b["WeaponR"] = Vector3(55, 10, 0)
		wr = 0.3
	else:
		b["WeaponL"] = Vector3(-8, 75, 18)
		wl = 0.5
	var keys := []
	for i in 5:
		var ph := i / 4.0
		var s := sin(ph * TAU)
		var c := cos(ph * TAU)
		var p := b.duplicate()
		p["ThighL"] = b["ThighL"] + Vector3(-th * s, 0, 0)
		p["ThighR"] = b["ThighR"] + Vector3(th * s, 0, 0)
		p["ShinL"] = Vector3(kn * maxf(0.0, -c) * (1.0 if s > -0.2 else 0.6) + 5.0, 0, 0)
		p["ShinR"] = Vector3(kn * maxf(0.0, c) * (1.0 if s < 0.2 else 0.6) + 5.0, 0, 0)
		p["FootL"] = Vector3(-10.0 * s, 0, 0)
		p["FootR"] = Vector3(10.0 * s, 0, 0)
		p["UpperArmL"] = (b["UpperArmL"] as Vector3) + Vector3(arm * s * wl, 0, 3)
		p["UpperArmR"] = (b["UpperArmR"] as Vector3) + Vector3(-arm * s * wr, 0, -3)
		p["Spine"] = (b["Spine"] as Vector3) + Vector3(0, 6.0 * s, 0)
		p["Chest"] = (b["Chest"] as Vector3) + Vector3(0, -9.0 * s, 0)
		p["Hips"] = Vector3(0, 5.0 * s, 0)
		p["Ponytail"] = Vector3(-10.0 - 6.0 * absf(s) - (15.0 if run else 0.0), 0, 6.0 * s)
		p["y"] = -bob * absf(c) + bob * 0.5
		keys.append([ph * (0.68 if run else 1.0) * (1.0 if cls != "paladin" or not run else 0.76 / 0.68), p])
	return keys


func _attacks(base: Dictionary) -> Array:
	match P["cls"]:
		"swordsman":
			# Быстрый горизонтальный рез справа налево + вертикальный удар.
			var wind := _pose(base, {"Chest": Vector3(0, -45, 0), "Spine": Vector3(5, -15, 0), "UpperArmR": Vector3(-65, 30, -55),
				"ForearmR": Vector3(-70, 0, 0), "WeaponR": Vector3(-10, 30, 0), "UpperArmL": Vector3(-30, 0, 20), "ForearmL": Vector3(-50, 0, 0),
				"ThighL": Vector3(-20, 0, 5), "ShinL": Vector3(20, 0, 0), "ThighR": Vector3(15, 0, -6), "ShinR": Vector3(15, 0, 0), "y": -0.04,
				"Ponytail": Vector3(0, 0, -20)})
			var cut := _pose(base, {"Chest": Vector3(5, 50, 0), "Spine": Vector3(8, 20, 0), "UpperArmR": Vector3(-80, -10, 25),
				"ForearmR": Vector3(-10, 0, 0), "WeaponR": Vector3(5, -20, 0), "UpperArmL": Vector3(-10, 0, 35), "ForearmL": Vector3(-30, 0, 0),
				"ThighL": Vector3(-30, 0, 5), "ShinL": Vector3(25, 0, 0), "ThighR": Vector3(20, 0, -6), "ShinR": Vector3(12, 0, 0), "y": -0.06,
				"z": 0.12, "Ponytail": Vector3(-10, 0, 30)})
			var a1 := [[0.0, base], [0.1, wind], [0.24, cut], [0.55, base]]
			var up := _pose(base, {"Chest": Vector3(-12, -10, 0), "UpperArmR": Vector3(-165, 0, -10), "ForearmR": Vector3(-40, 0, 0),
				"WeaponR": Vector3(-40, 0, 0), "UpperArmL": Vector3(-150, 0, 10), "ForearmL": Vector3(-60, 0, 0), "ThighL": Vector3(-15, 0, 4),
				"ShinL": Vector3(15, 0, 0), "y": -0.02})
			var down := _pose(base, {"Chest": Vector3(25, 0, 0), "Spine": Vector3(10, 0, 0), "UpperArmR": Vector3(-70, 0, 5), "ForearmR": Vector3(-10, 0, 0),
				"WeaponR": Vector3(20, 0, 0), "UpperArmL": Vector3(-60, 0, -5), "ForearmL": Vector3(-30, 0, 0), "ThighL": Vector3(-35, 0, 4),
				"ShinL": Vector3(35, 0, 0), "ThighR": Vector3(20, 0, -4), "ShinR": Vector3(25, 0, 0), "y": -0.1, "z": 0.15, "Ponytail": Vector3(25, 0, 0)})
			return [a1, 0.55, [[0.0, base], [0.16, up], [0.3, down], [0.65, base]], 0.65]
		"paladin":
			# Тяжёлый удар сверху и широкий круговой взмах.
			var raise := _pose(base, {"Chest": Vector3(-15, 0, 0), "Spine": Vector3(-5, 0, 0), "UpperArmR": Vector3(-160, 0, -5),
				"ForearmR": Vector3(-55, 0, 0), "WeaponR": Vector3(-30, 0, 0), "UpperArmL": Vector3(-150, 0, -15), "ForearmL": Vector3(-70, 0, 0),
				"ThighL": Vector3(-10, 0, 6), "ThighR": Vector3(8, 0, -6), "y": 0.0})
			var slam := _pose(base, {"Chest": Vector3(28, 0, 0), "Spine": Vector3(12, 0, 0), "UpperArmR": Vector3(-65, 0, 8), "ForearmR": Vector3(-8, 0, 0),
				"WeaponR": Vector3(35, 0, 0), "UpperArmL": Vector3(-60, 0, -12), "ForearmL": Vector3(-25, 0, 0), "ThighL": Vector3(-40, 0, 6),
				"ShinL": Vector3(45, 0, 0), "ThighR": Vector3(25, 0, -6), "ShinR": Vector3(30, 0, 0), "y": -0.14, "z": 0.12})
			var a1 := [[0.0, base], [0.38, raise], [0.52, slam], [0.75, slam], [1.1, base]]
			var sw0 := _pose(base, {"Chest": Vector3(0, -55, 0), "Spine": Vector3(0, -20, 0), "UpperArmR": Vector3(-70, 40, -60), "ForearmR": Vector3(-40, 0, 0),
				"WeaponR": Vector3(-5, 40, 0), "UpperArmL": Vector3(-60, 0, -30), "ForearmL": Vector3(-60, 0, 0), "y": -0.06})
			var sw1 := _pose(base, {"Chest": Vector3(5, 60, 0), "Spine": Vector3(5, 25, 0), "UpperArmR": Vector3(-85, -20, 30), "ForearmR": Vector3(-10, 0, 0),
				"WeaponR": Vector3(0, -30, 0), "UpperArmL": Vector3(-40, 0, 20), "ForearmL": Vector3(-40, 0, 0), "ThighL": Vector3(-25, 0, 8),
				"ShinL": Vector3(25, 0, 0), "y": -0.08})
			return [a1, 1.1, [[0.0, base], [0.3, sw0], [0.55, sw1], [1.0, base]], 1.0]
		_:
			# Натяжение лука и выстрел; второй — быстрый выстрел с разворотом.
			var eb := Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0)).get_euler()
			var aim_bow := Vector3(rad_to_deg(eb.x), rad_to_deg(eb.y), rad_to_deg(eb.z))
			var aim := _pose(base, {"Hips": Vector3(0, -35, 0), "Spine": Vector3(0, -20, 0), "Chest": Vector3(0, -25, 0), "Head": Vector3(0, 62, 0),
				"Neck": Vector3(0, 10, 0), "UpperArmL": Vector3(-6, 0, 84), "ForearmL": Vector3(-4, 0, 0), "HandL": Vector3(0, 0, 0),
				"WeaponL": aim_bow, "UpperArmR": Vector3(-10, 0, -78), "ForearmR": Vector3(-120, 0, 0), "HandR": Vector3(0, 0, 0),
				"ThighL": Vector3(-8, 0, 10), "ThighR": Vector3(6, 0, -10), "ShinL": Vector3(5, 0, 0), "ShinR": Vector3(8, 0, 0), "y": -0.02})
			var draw := _pose(aim, {"UpperArmR": Vector3(-6, 0, -84), "ForearmR": Vector3(-158, 0, 0)})
			var rel := _pose(aim, {"UpperArmR": Vector3(-4, 0, -90), "ForearmR": Vector3(-125, 0, 0), "Chest": Vector3(-4, -28, 0)})
			var a1 := [[0.0, base], [0.18, aim], [0.45, draw], [0.55, rel], [0.9, base]]
			var q0 := _pose(aim, {"Hips": Vector3(0, -45, 0), "ThighL": Vector3(-25, 0, 12), "ShinL": Vector3(30, 0, 0), "y": -0.12})
			return [a1, 0.9, [[0.0, base], [0.12, q0], [0.28, _pose(q0, {"UpperArmR": Vector3(-6, 0, -84), "ForearmR": Vector3(-158, 0, 0)})],
				[0.34, _pose(q0, {"UpperArmR": Vector3(-4, 0, -90), "ForearmR": Vector3(-125, 0, 0)})], [0.6, base]], 0.6]


## Героическая поза для экрана выбора и концепт-листа.
func _hero_pose(base: Dictionary) -> Dictionary:
	match P["cls"]:
		"swordsman":
			return _pose(base, {"Chest": Vector3(0, -12, 0), "Head": Vector3(-2, 14, 0), "UpperArmR": Vector3(-30, 25, -20),
				"ForearmR": Vector3(-55, 0, 0), "WeaponR": Vector3(55, 25, 0), "HandR": Vector3(0, 0, -15),
				"UpperArmL": Vector3(-8, 0, 12), "ForearmL": Vector3(-30, 0, 0), "ThighL": Vector3(-10, 0, 6), "ShinL": Vector3(8, 0, 0),
				"ThighR": Vector3(8, 0, -8), "ShinR": Vector3(12, 0, 0), "Hips": Vector3(0, 8, 0)})
		"paladin":
			return _pose(base, {"Chest": Vector3(-4, 0, 0), "Head": Vector3(-3, 0, 0), "UpperArmR": Vector3(-12, 0, -14),
				"ForearmR": Vector3(-28, 0, 0), "WeaponR": Vector3(55, 12, 0), "UpperArmL": Vector3(-6, 0, 16),
				"ThighL": Vector3(-4, 0, 9), "ThighR": Vector3(3, 0, -9)})
		_:
			return _pose(base, {"Hips": Vector3(0, -12, 0), "Chest": Vector3(0, 8, 0), "Head": Vector3(0, 10, 0),
				"UpperArmL": Vector3(-14, 0, 14), "ForearmL": Vector3(-35, 0, 0), "WeaponL": Vector3(-14, 75, 22),
				"UpperArmR": Vector3(-5, 0, -12), "ForearmR": Vector3(-24, 0, 0)})

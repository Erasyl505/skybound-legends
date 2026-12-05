extends "res://Characters/Heroes/tools/hero_anim.gd"
## Расширенный набор анимаций героя поверх базового (hero_anim.gd):
## направленная локомоция (назад, вбок, спринт), остановка, приземления, присед, сидение, колено,
## получение урона, падение, смерть, победа, взаимодействие, осмотр/убирание оружия, уклонения
## и уникальные боевые наборы трёх классов (комбо мечника, щит паладина, прицел и натяжение лучника).
## Все анимации строятся из ключевых поз на тех же шарнирах, поэтому подходят и мужской, и женской модели.

const UPPER_BONES := ["Spine", "Chest", "Neck", "Head", "UpperArmL", "ForearmL", "HandL", "UpperArmR", "ForearmR", "HandR",
	"WeaponR", "WeaponL", "Ponytail"]

var _lib: AnimationLibrary
var _paths: Dictionary


func build_animations(root: Node3D, paths: Dictionary) -> AnimationPlayer:
	var ap := super.build_animations(root, paths)
	_lib = ap.get_animation_library(&"")
	_paths = paths
	var base := stance()
	_locomotion(base)
	_body_states(base)
	_reactions(base)
	_actions(base)
	_dodges(base)
	match String(P["cls"]):
		"swordsman":
			_swordsman(base)
		"paladin":
			_paladin(base)
		"archer":
			_archer(base)
	if not bow_tips.is_empty():
		root.set_meta("bow_tips", bow_tips)
	return ap


func _A(n: String, keys: Array, length: float, loop: bool = false) -> void:
	_lib.add_animation(StringName(n), make_anim(keys, length, loop, _paths))


static func _deg(e: Vector3) -> Vector3:
	return Vector3(rad_to_deg(e.x), rad_to_deg(e.y), rad_to_deg(e.z))


## Поворот кости WeaponL паладина, при котором лицевая сторона щита смотрит вперёд.
## arm_sum — сумма наклонов X плеча и предплечья (кисть повёрнута на столько же).
func _shield_rot(arm_sum: float, yaw: float = 0.0, roll: float = 0.0) -> Vector3:
	return _deg((Basis(Vector3.RIGHT, deg_to_rad(-arm_sum)) * Basis(Vector3.UP, deg_to_rad(-90.0 + yaw)) * Basis(Vector3.FORWARD, deg_to_rad(roll))).get_euler())


func _sc() -> float:
	return H / 1.78


func _lt() -> float:
	return origin("ThighL").y - origin("ShinL").y


func _ls() -> float:
	return origin("ShinL").y - origin("FootL").y


## Присед на обе ноги: бедро вперёд на a, колено на b; стопа остаётся на земле, таз опускается.
func _squat(p: Dictionary, a: float, b: float, splay: float = 4.0) -> Dictionary:
	var q := p.duplicate()
	q["ThighL"] = Vector3(-a, 0, splay)
	q["ThighR"] = Vector3(-a, 0, -splay)
	q["ShinL"] = Vector3(b, 0, 0)
	q["ShinR"] = Vector3(b, 0, 0)
	q["FootL"] = Vector3(a - b, 0, 0)
	q["FootR"] = Vector3(a - b, 0, 0)
	var drop := _lt() * (1.0 - cos(deg_to_rad(a))) + _ls() * (1.0 - cos(deg_to_rad(b - a)))
	q["y"] = -drop
	q["z"] = -(_lt() * sin(deg_to_rad(a)) - _ls() * sin(deg_to_rad(b - a))) * 0.6
	return q


func _retime(keys: Array, k: float) -> Array:
	var out := []
	for kf in keys:
		out.append([kf[0] * k, kf[1]])
	return out


func _reverse(keys: Array, length: float) -> Array:
	var out := []
	for i in range(keys.size() - 1, -1, -1):
		out.append([length - keys[i][0], keys[i][1]])
	return out


func _mod(keys: Array, delta: Dictionary) -> Array:
	var out := []
	for kf in keys:
		out.append([kf[0], _add(kf[1], delta)])
	return out


func _scale_legs(keys: Array, k: float) -> Array:
	var out := []
	for kf in keys:
		var p: Dictionary = (kf[1] as Dictionary).duplicate()
		for bn in ["ThighL", "ThighR", "ShinL", "ShinR"]:
			var v: Vector3 = p.get(bn, Vector3.ZERO)
			p[bn] = Vector3(v.x * k, v.y, v.z)
		out.append([kf[0], p])
	return out


# ================================================================ ЛОКОМОЦИЯ

func _locomotion(base: Dictionary) -> void:
	var cls: String = P["cls"]
	var wl := 1.0
	var rl := 0.68 if cls != "paladin" else 0.76
	var walk := _cycle(base, false)
	var run := _cycle(base, true)
	# Назад: тот же шаг в обратную сторону, корпус чуть откинут.
	_A("walk_back", _mod(_reverse(walk, wl), {"Spine": Vector3(-4, 0, 0), "Head": Vector3(3, 0, 0)}), wl, true)
	_A("run_back", _mod(_scale_legs(_reverse(_retime(run, 1.12), rl * 1.12), 0.75), {"Spine": Vector3(-14, 0, 0), "Head": Vector3(8, 0, 0)}), rl * 1.12, true)
	# Вбок: таз разворачивается в сторону шага, плечи остаются к цели.
	for d in [["l", 1.0], ["r", -1.0]]:
		var s: float = d[1]
		_A("strafe_" + d[0], _mod(walk, {"Hips": Vector3(0, 62 * s, 0), "Spine": Vector3(0, -30 * s, -3 * s), "Chest": Vector3(0, -30 * s, 0)}), wl, true)
		_A("run_" + d[0], _mod(run, {"Hips": Vector3(0, 55 * s, 0), "Spine": Vector3(-6, -28 * s, -5 * s), "Chest": Vector3(0, -27 * s, 0)}), rl, true)
	# Спринт: длиннее шаг, сильный наклон, руки работают активнее.
	var sp_len := rl * (0.86 if cls != "paladin" else 0.92)
	var sprint := _mod(_scale_legs(_retime(run, sp_len / rl), 1.18), {"Spine": Vector3(10, 0, 0), "Chest": Vector3(4, 0, 0), "Head": Vector3(-9, 0, 0), "y": -0.02})
	_A("sprint", sprint, sp_len, true)
	# Остановка: тело по инерции уходит вперёд, ноги упираются и выпрямляются.
	var brake := _squat(base, 28, 45)
	brake = _add(brake, {"Spine": Vector3(-8, 0, 0), "Chest": Vector3(-4, 0, 0), "ThighL": Vector3(-12, 0, 0), "ThighR": Vector3(14, 0, 0),
		"UpperArmL": Vector3(-14, 0, 6), "UpperArmR": Vector3(-10, 0, -6), "Ponytail": Vector3(25, 0, 0)})
	_A("stop", [[0.0, _add(base, {"Spine": Vector3(12, 0, 0), "Ponytail": Vector3(-20, 0, 0)})], [0.12, brake],
		[0.42, _add(base, {"Spine": Vector3(-2, 0, 0)})], [0.6, base]], 0.6)
	# Взгляд по сторонам (вариант ожидания).
	_A("idle_look", [[0.0, base], [0.9, _add(base, {"Head": Vector3(2, 45, 0), "Neck": Vector3(0, 12, 0), "Chest": Vector3(0, 6, 0)})],
		[1.8, _add(base, {"Head": Vector3(2, 45, 0), "Neck": Vector3(0, 12, 0), "Chest": Vector3(0, 6, 0)})],
		[2.8, _add(base, {"Head": Vector3(4, -42, 0), "Neck": Vector3(0, -10, 0), "Chest": Vector3(0, -5, 0)})],
		[3.6, _add(base, {"Head": Vector3(4, -42, 0), "Neck": Vector3(0, -10, 0)})], [4.5, base]], 4.5)
	# Приземления.
	var soft := _add(_squat(base, 30, 50), {"Spine": Vector3(10, 0, 0), "UpperArmL": Vector3(-10, 0, 8), "UpperArmR": Vector3(-10, 0, -8)})
	_A("land_soft", [[0.0, soft], [0.32, base]], 0.32)
	var heavy := _add(_squat(base, 62, 100), {"Spine": Vector3(26, 0, 0), "Chest": Vector3(8, 0, 0), "Head": Vector3(-18, 0, 0),
		"UpperArmL": Vector3(-25, 0, 22), "UpperArmR": Vector3(-25, 0, -22), "Ponytail": Vector3(30, 0, 0)})
	_A("land_heavy", [[0.0, _add(heavy, {"y": 0.05})], [0.08, heavy], [0.3, heavy], [0.62, base]], 0.62)
	# С высоты: «героическое» приземление на колено с опорой рукой, затем подъём.
	var hero_land := _pose(_kneel_pose(base), {"Spine": Vector3(32, 0, 0), "Chest": Vector3(10, 0, 0), "Head": Vector3(-25, 0, 0),
		"UpperArmL": Vector3(-35, 0, 14), "ForearmL": Vector3(-8, 0, 0), "HandL": Vector3(-40, 0, 0)})
	_A("land_high", [[0.0, _add(heavy, {"y": 0.05})], [0.1, hero_land], [0.6, hero_land], [0.95, _add(_squat(base, 35, 55), {"Spine": Vector3(12, 0, 0)})],
		[1.2, base]], 1.2)


func _kneel_pose(base: Dictionary) -> Dictionary:
	var q := base.duplicate()
	q["ThighL"] = Vector3(-86, 0, 6)
	q["ShinL"] = Vector3(84, 0, 0)
	q["FootL"] = Vector3(2, 0, 0)
	q["ThighR"] = Vector3(8, 0, -4)
	q["ShinR"] = Vector3(88, 0, 0)
	q["FootR"] = Vector3(40, 0, 0)
	q["y"] = -_lt() * (1.0 - cos(deg_to_rad(86.0))) - 0.01
	q["z"] = -0.04 * _sc()
	q["Spine"] = Vector3(6, 0, 0)
	return q


# ================================================================ ПРИСЕД, СИДЕНИЕ, КОЛЕНО

func _body_states(base: Dictionary) -> void:
	var cr := _add(_squat(base, 72, 112, 9), {"Spine": Vector3(24, 0, 0), "Chest": Vector3(6, 0, 0), "Head": Vector3(-24, 0, 0),
		"UpperArmL": Vector3(-12, 0, 6), "UpperArmR": Vector3(-12, 0, -6)})
	_A("crouch_idle", [[0.0, cr], [1.2, _add(cr, {"Chest": Vector3(-1.5, 0, 0), "y": 0.006})], [2.4, cr]], 2.4, true)
	var keys := []
	for i in 5:
		var ph := i / 4.0
		var s := sin(ph * TAU)
		var c := cos(ph * TAU)
		var p := cr.duplicate()
		p["ThighL"] = Vector3(-72 - 16 * s, 0, 9)
		p["ThighR"] = Vector3(-72 + 16 * s, 0, -9)
		p["ShinL"] = Vector3(112 + 14 * maxf(0.0, -c), 0, 0)
		p["ShinR"] = Vector3(112 + 14 * maxf(0.0, c), 0, 0)
		p["FootL"] = Vector3(-40 + 16 * s, 0, 0)
		p["FootR"] = Vector3(-40 - 16 * s, 0, 0)
		p["Spine"] = Vector3(24, 5 * s, 0)
		p["Hips"] = Vector3(0, 6 * s, 0)
		p["y"] = float(cr["y"]) - 0.015 * absf(c)
		keys.append([ph * 1.1, p])
	_A("crouch_walk", keys, 1.1, true)
	# Сидение на земле: колени вверх, руки на коленях.
	var sit := base.duplicate()
	sit["ThighL"] = Vector3(-78, 0, 16)
	sit["ThighR"] = Vector3(-78, 0, -16)
	sit["ShinL"] = Vector3(112, 0, 0)
	sit["ShinR"] = Vector3(112, 0, 0)
	sit["FootL"] = Vector3(-30, 0, 0)
	sit["FootR"] = Vector3(-30, 0, 0)
	sit["Spine"] = Vector3(8, 0, 0)
	sit["Chest"] = Vector3(6, 0, 0)
	sit["Head"] = Vector3(-8, 0, 0)
	sit["UpperArmL"] = Vector3(-46, 0, 14)
	sit["ForearmL"] = Vector3(-38, 0, 0)
	sit["UpperArmR"] = Vector3(-46, 0, -14)
	sit["ForearmR"] = Vector3(-38, 0, 0)
	sit["y"] = -(origin("Hips").y - 0.13 * _sc())
	sit["z"] = -0.1 * _sc()
	var mid := _add(_squat(base, 80, 120, 10), {"Spine": Vector3(30, 0, 0), "UpperArmL": Vector3(-30, 0, 10), "UpperArmR": Vector3(-30, 0, -10)})
	_A("sit_down", [[0.0, base], [0.5, mid], [1.0, sit]], 1.0)
	_A("sit_idle", [[0.0, sit], [1.6, _add(sit, {"Head": Vector3(0, 35, 0), "Chest": Vector3(-2, 6, 0)})], [3.0, _add(sit, {"Head": Vector3(0, 35, 0)})],
		[4.4, _add(sit, {"Head": Vector3(4, -30, 0), "Chest": Vector3(-1, -5, 0)})], [5.6, _add(sit, {"Head": Vector3(4, -30, 0)})], [7.0, sit]], 7.0, true)
	_A("get_up", [[0.0, sit], [0.45, _add(mid, {"Spine": Vector3(10, 0, 0)})], [0.8, _add(_squat(base, 30, 45), {"Spine": Vector3(8, 0, 0)})], [1.05, base]], 1.05)
	var kn := _pose(_kneel_pose(base), {"Head": Vector3(14, 0, 0), "UpperArmL": Vector3(-40, 0, 6), "ForearmL": Vector3(-50, 0, 0)})
	_A("kneel_down", [[0.0, base], [0.35, _add(_squat(base, 50, 80), {"Spine": Vector3(14, 0, 0)})], [0.7, kn]], 0.7)
	_A("kneel", [[0.0, kn], [1.5, _add(kn, {"Chest": Vector3(-1.5, 0, 0), "y": 0.004})], [3.0, kn]], 3.0, true)
	_A("kneel_up", [[0.0, kn], [0.4, _add(_squat(base, 45, 70), {"Spine": Vector3(12, 0, 0)})], [0.75, base]], 0.75)


# ================================================================ УРОН, ПАДЕНИЕ, СМЕРТЬ

func _lying(base: Dictionary, arms_out: bool) -> Dictionary:
	var q := base.duplicate()
	q["Hips"] = Vector3(-84, 0, 0)
	q["Spine"] = Vector3(-4, 0, 0)
	q["Chest"] = Vector3(-2, 0, 0)
	q["Head"] = Vector3(10, 18, 0)
	q["ThighL"] = Vector3(-8, 0, 10)
	q["ThighR"] = Vector3(-16, 0, -6)
	q["ShinL"] = Vector3(14, 0, 0)
	q["ShinR"] = Vector3(30, 0, 0)
	q["FootL"] = Vector3(20, 0, 0)
	q["FootR"] = Vector3(10, 0, 0)
	if arms_out:
		q["UpperArmL"] = Vector3(-20, 0, 70)
		q["UpperArmR"] = Vector3(-30, 0, -60)
		q["ForearmL"] = Vector3(-15, 0, 0)
		q["ForearmR"] = Vector3(-30, 0, 0)
	else:
		q["UpperArmL"] = Vector3(-10, 0, 30)
		q["UpperArmR"] = Vector3(-10, 0, -30)
	q["y"] = -(origin("Hips").y - 0.14 * _sc())
	q["z"] = -0.42 * _sc()
	return q


func _reactions(base: Dictionary) -> void:
	_A("hit", [[0.0, base], [0.07, _add(base, {"Spine": Vector3(-9, 0, 4), "Chest": Vector3(-10, 8, 0), "Head": Vector3(-16, -10, 0),
		"UpperArmL": Vector3(-14, 0, 10), "UpperArmR": Vector3(-8, 0, -8), "z": -0.04, "Ponytail": Vector3(20, 0, 0)})], [0.4, base]], 0.4)
	var st := _add(base, {"Spine": Vector3(-18, 0, 0), "Chest": Vector3(-10, 0, 0), "Head": Vector3(-20, 0, 0), "ThighL": Vector3(-28, 0, 4),
		"ShinL": Vector3(30, 0, 0), "ThighR": Vector3(22, 0, -6), "ShinR": Vector3(20, 0, 0), "UpperArmL": Vector3(-40, 0, 30),
		"UpperArmR": Vector3(-30, 0, -30), "y": -0.06, "z": -0.1, "Ponytail": Vector3(35, 0, 0)})
	_A("stagger", [[0.0, base], [0.1, st], [0.35, _add(st, {"Spine": Vector3(26, 0, 0), "Head": Vector3(12, 0, 0), "z": -0.08})],
		[0.6, _add(_squat(base, 25, 40), {"Spine": Vector3(10, 0, 0)})], [0.85, base]], 0.85)
	var lie := _lying(base, true)
	var mid := _add(base, {"Hips": Vector3(-30, 0, 0), "Spine": Vector3(-14, 0, 0), "Head": Vector3(-20, 0, 0), "ThighL": Vector3(-40, 0, 8),
		"ShinL": Vector3(60, 0, 0), "UpperArmL": Vector3(-60, 0, 40), "UpperArmR": Vector3(-60, 0, -40), "y": -0.35 * _sc(), "z": -0.25})
	_A("knockdown", [[0.0, base], [0.12, st], [0.35, mid], [0.6, lie], [0.75, _add(lie, {"y": 0.02})], [0.9, lie]], 0.9)
	var situp := _add(_pose(lie, {"Hips": Vector3(-40, 0, 0), "Spine": Vector3(20, 0, 0), "ThighL": Vector3(-50, 0, 10), "ShinL": Vector3(110, 0, 0),
		"UpperArmL": Vector3(10, 0, 30), "UpperArmR": Vector3(10, 0, -30)}), {"y": 0.08, "z": 0.12})
	_A("knock_up", [[0.0, lie], [0.35, situp], [0.8, _add(_kneel_pose(base), {"Spine": Vector3(20, 0, 0)})], [1.25, base]], 1.25)
	var dead := _lying(base, true)
	dead["Head"] = Vector3(4, 50, 0)
	_A("death", [[0.0, base], [0.15, st], [0.45, _add(_kneel_pose(base), {"Spine": Vector3(30, 0, 0), "Head": Vector3(30, 0, 0),
		"UpperArmL": Vector3(-10, 0, 10), "UpperArmR": Vector3(-10, 0, -10)})], [0.85, mid], [1.15, dead], [1.3, _add(dead, {"y": 0.015})], [1.45, dead]], 1.45)


# ================================================================ ДЕЙСТВИЯ

func _actions(base: Dictionary) -> void:
	var cls: String = P["cls"]
	# Взаимодействие: левая рука тянется вперёд (открыть, нажать, повернуть).
	var reach := _add(base, {"Spine": Vector3(14, 8, 0), "Chest": Vector3(6, 6, 0), "UpperArmL": Vector3(-70, 0, -10), "ForearmL": Vector3(-6, 0, 0),
		"HandL": Vector3(-10, 0, 0), "ThighL": Vector3(-18, 0, 0), "ShinL": Vector3(14, 0, 0), "z": 0.06})
	_A("interact", [[0.0, base], [0.3, reach], [0.45, _add(reach, {"HandL": Vector3(0, 0, 40)})], [0.6, _add(reach, {"HandL": Vector3(0, 0, 40)})], [0.95, base]], 0.95)
	# Подбор предмета с земли.
	var low := _add(_squat(base, 55, 85), {"Spine": Vector3(40, 0, 0), "Chest": Vector3(10, 0, 0), "Head": Vector3(-20, 0, 0),
		"UpperArmL": Vector3(-30, 0, -6), "ForearmL": Vector3(-6, 0, 0)})
	_A("pickup", [[0.0, base], [0.4, low], [0.55, low], [0.8, _add(base, {"UpperArmL": Vector3(-50, 0, -10), "ForearmL": Vector3(-80, 0, 0), "Head": Vector3(10, 0, 0)})],
		[1.15, base]], 1.15)
	# Открыть сундук: присесть на колено и поднять крышку обеими руками.
	var lid := _pose(_kneel_pose(base), {"Spine": Vector3(25, 0, 0), "UpperArmL": Vector3(-60, 0, -12), "ForearmL": Vector3(-20, 0, 0),
		"Head": Vector3(-10, 0, 0)})
	if cls != "archer":
		lid["UpperArmR"] = Vector3(-55, 0, 10)
	_A("open", [[0.0, base], [0.35, lid], [0.75, _add(lid, {"UpperArmL": Vector3(-60, 0, 0), "ForearmL": Vector3(-40, 0, 0), "Spine": Vector3(-15, 0, 0)})],
		[1.1, _add(lid, {"Spine": Vector3(-5, 0, 0)})], [1.5, base]], 1.5)
	# Победа.
	var vic: Dictionary
	match cls:
		"archer":
			vic = _add(base, {"Chest": Vector3(-10, 0, 0), "Head": Vector3(-18, 0, 0), "UpperArmL": Vector3(-150, 0, -10), "ForearmL": Vector3(-10, 0, 0),
				"WeaponL": Vector3(0, -40, 0), "UpperArmR": Vector3(-10, 0, -20)})
		_:
			vic = _pose(base, {"Chest": Vector3(-10, 0, 0), "Head": Vector3(-18, 0, 0), "UpperArmR": Vector3(-168, 0, -8), "ForearmR": Vector3(-8, 0, 0),
				"WeaponR": Vector3(-80, 0, 0), "UpperArmL": Vector3(-12, 0, 18), "ForearmL": Vector3(-40, 0, 0)})
	_A("victory", [[0.0, base], [0.25, _add(_squat(base, 25, 40), {"Spine": Vector3(12, 0, 0)})], [0.6, vic], [1.6, _add(vic, {"Chest": Vector3(-3, 0, 0)})],
		[2.2, base]], 2.2)
	# Осмотр оружия: поднести к глазам и повернуть.
	var insp: Dictionary
	if cls == "archer":
		insp = _add(base, {"UpperArmL": Vector3(-45, -30, -14), "ForearmL": Vector3(-80, 0, 0), "WeaponL": Vector3(0, -40, 0), "Head": Vector3(14, 12, 0),
			"Chest": Vector3(4, 8, 0)})
	else:
		insp = _pose(base, {"UpperArmR": Vector3(-40, -10, -8), "ForearmR": Vector3(-95, 0, 0), "HandR": Vector3(0, 0, 0), "WeaponR": Vector3(-20, 80, 0),
			"Head": Vector3(14, -14, 0), "Chest": Vector3(4, -8, 0), "UpperArmL": Vector3(-34, 0, -8), "ForearmL": Vector3(-70, 0, 0)})
	var hand := "HandL" if cls == "archer" else "HandR"
	_A("inspect", [[0.0, base], [0.5, insp], [1.1, _add(insp, {hand: Vector3(0, 35, 0)})], [1.7, _add(insp, {hand: Vector3(0, -30, 0)})], [2.2, insp],
		[2.7, base]], 2.7)
	# Убрать / достать оружие: рука уходит к ножнам (на пояс или за спину) и возвращается.
	var sheath: Dictionary
	match cls:
		"swordsman":
			sheath = _pose(base, {"UpperArmR": Vector3(-15, -35, 24), "ForearmR": Vector3(-60, 0, 0), "WeaponR": Vector3(80, 30, 0), "Chest": Vector3(0, 18, 0),
				"UpperArmL": Vector3(-14, 0, -4), "ForearmL": Vector3(-50, 0, 0)})
		"paladin":
			sheath = _pose(base, {"UpperArmR": Vector3(-175, 0, 10), "ForearmR": Vector3(-70, 0, 0), "WeaponR": Vector3(-60, 0, 0), "Chest": Vector3(-6, -10, 0)})
		_:
			sheath = _add(base, {"UpperArmL": Vector3(-140, 0, -20), "ForearmL": Vector3(-80, 0, 0), "Chest": Vector3(-6, 10, 0)})
	_A("sheathe", [[0.0, base], [0.35, sheath], [0.5, sheath], [0.85, _add(base, {"UpperArmR": Vector3(0, 0, 4)})]], 0.85)
	_A("draw", [[0.0, base], [0.3, sheath], [0.42, sheath], [0.8, base]], 0.8)


# ================================================================ УКЛОНЕНИЯ

func _dodges(base: Dictionary) -> void:
	var cls: String = P["cls"]
	var tuck := _add(_squat(base, 95, 125, 6), {"Spine": Vector3(40, 0, 0), "Chest": Vector3(14, 0, 0), "Head": Vector3(10, 0, 0),
		"UpperArmL": Vector3(-30, 0, -6), "UpperArmR": Vector3(-30, 0, 6)})
	var h0 := float(tuck["y"])
	if cls == "paladin":
		# Тяжёлый шаг вперёд с плечом.
		var lunge := _add(base, {"Spine": Vector3(20, 0, 0), "ThighL": Vector3(-50, 0, 4), "ShinL": Vector3(40, 0, 0), "ThighR": Vector3(30, 0, -4),
			"ShinR": Vector3(20, 0, 0), "y": -0.12, "z": 0.1})
		_A("dodge_f", [[0.0, base], [0.12, lunge], [0.38, lunge], [0.6, base]], 0.6)
	else:
		# Кувырок вперёд. Последний ключ переходит с 360° на 0° мгновенно (поза та же).
		var r1 := _pose(tuck, {"Hips": Vector3(90, 0, 0), "y": h0 - 0.15, "z": 0.25})
		var r2 := _pose(tuck, {"Hips": Vector3(200, 0, 0), "y": h0 - 0.38 * _sc(), "z": 0.45})
		var r3 := _pose(tuck, {"Hips": Vector3(300, 0, 0), "y": h0 - 0.15, "z": 0.55})
		var r4 := _add(_squat(base, 40, 60), {"Hips": Vector3(360, 0, 0), "Spine": Vector3(18, 0, 0)})
		var r5 := r4.duplicate()
		r5["Hips"] = Vector3(0, 0, 0)
		_A("dodge_f", [[0.0, _add(_squat(base, 35, 50), {"Spine": Vector3(25, 0, 0)})], [0.1, r1], [0.2, r2], [0.3, r3], [0.42, r4], [0.421, r5], [0.6, base]], 0.6)
	var slow := 1.25 if cls == "paladin" else 1.0
	var back := _add(base, {"Spine": Vector3(-14, 0, 0), "Chest": Vector3(-6, 0, 0), "ThighL": Vector3(-30, 0, 0), "ShinL": Vector3(45, 0, 0),
		"ThighR": Vector3(-5, 0, 0), "ShinR": Vector3(60, 0, 0), "UpperArmL": Vector3(-20, 0, 25), "UpperArmR": Vector3(-20, 0, -25), "y": 0.04, "z": -0.15,
		"Ponytail": Vector3(-25, 0, 0)})
	var land_b := _add(_squat(base, 35, 60), {"Spine": Vector3(14, 0, 0), "ThighR": Vector3(20, 0, 0)})
	_A("dodge_b", _retime([[0.0, _add(_squat(base, 25, 40), {"Spine": Vector3(5, 0, 0)})], [0.08, back], [0.26, land_b], [0.48, base]], slow), 0.48 * slow)
	for d in [["l", 1.0], ["r", -1.0]]:
		var s: float = d[1]
		var hop := _add(base, {"Spine": Vector3(6, 0, 14 * s), "Chest": Vector3(0, 0, 6 * s), "Head": Vector3(0, 0, -12 * s),
			"ThighL": Vector3(-20, 0, 26 if s > 0 else 0), "ShinL": Vector3(45, 0, 0), "ThighR": Vector3(-20, 0, -26 if s < 0 else 0), "ShinR": Vector3(45, 0, 0),
			"UpperArmL": Vector3(-20, 0, 30), "UpperArmR": Vector3(-20, 0, -30), "y": 0.02, "x": 0.12 * s, "Ponytail": Vector3(0, 0, -30 * s)})
		var land := _add(_squat(base, 40, 70, 18), {"Spine": Vector3(14, 0, -8 * s), "x": 0.08 * s})
		_A("dodge_" + d[0], _retime([[0.0, _add(_squat(base, 25, 40), {"Spine": Vector3(8, 0, 0)})], [0.08, hop], [0.26, land], [0.48, base]], slow), 0.48 * slow)


# ================================================================ МЕЧНИК

func _swordsman(base: Dictionary) -> void:
	var atk := _attacks(base)
	var a1: Array = atk[0]
	var a2: Array = atk[2]
	var wind: Dictionary = a1[1][1]
	var cut: Dictionary = _add(a1[2][1], {"WeaponR": Vector3(70, 0, 0)})
	var up: Dictionary = a2[1][1]
	var down: Dictionary = _add(a2[2][1], {"WeaponR": Vector3(60, 0, 0)})
	# Боевая стойка с клинком перед собой.
	var ready := _pose(base, {"UpperArmR": Vector3(-34, 10, -10), "ForearmR": Vector3(-44, 0, 0), "WeaponR": Vector3(48, 10, 0),
		"UpperArmL": Vector3(-26, 0, -6), "ForearmL": Vector3(-56, 0, 0), "Chest": Vector3(2, -10, 0), "y": -0.03})
	ready = _squat(ready, 14, 22, 8)
	ready["ThighL"] = Vector3(-20, 0, 6)
	ready["ThighR"] = Vector3(8, 0, -8)
	# 1: быстрый горизонтальный рез справа налево.
	_A("combo1", [[0.0, ready], [0.07, wind], [0.16, cut], [0.24, _add(cut, {"Chest": Vector3(0, 8, 0)})], [0.5, ready]], 0.5)
	# 2: обратный рез слева направо.
	var rcut := _pose(base, {"Chest": Vector3(4, -55, 0), "Spine": Vector3(8, -18, 0), "UpperArmR": Vector3(-82, -10, -80), "ForearmR": Vector3(-6, 0, 0),
		"WeaponR": Vector3(78, 32, 0), "HandR": Vector3(0, 0, -10), "UpperArmL": Vector3(-20, 0, 30), "ForearmL": Vector3(-40, 0, 0),
		"ThighL": Vector3(-14, 0, 8), "ShinL": Vector3(16, 0, 0), "ThighR": Vector3(24, 0, -8), "ShinR": Vector3(18, 0, 0), "y": -0.05, "z": 0.1,
		"Ponytail": Vector3(-10, 0, -30)})
	var cut_wide := _add(cut, {"Chest": Vector3(0, 14, 0), "UpperArmR": Vector3(0, 0, 14)})
	_A("combo2", [[0.0, cut], [0.06, cut_wide], [0.15, rcut], [0.22, _add(rcut, {"Chest": Vector3(0, -6, 0)})], [0.5, ready]], 0.5)
	# 3: косой удар снизу вверх.
	var lowr := _pose(base, {"Chest": Vector3(10, -40, 0), "Spine": Vector3(14, -12, 0), "UpperArmR": Vector3(18, 0, -30), "ForearmR": Vector3(-14, 0, 0),
		"WeaponR": Vector3(70, 30, 0), "UpperArmL": Vector3(-30, 0, 20), "ForearmL": Vector3(-50, 0, 0), "ThighL": Vector3(-30, 0, 6),
		"ShinL": Vector3(45, 0, 0), "ThighR": Vector3(16, 0, -6), "ShinR": Vector3(30, 0, 0), "y": -0.12, "Ponytail": Vector3(10, 0, 20)})
	var highl := _pose(base, {"Chest": Vector3(-14, 40, 0), "Spine": Vector3(-6, 16, 0), "UpperArmR": Vector3(-160, -20, 20), "ForearmR": Vector3(-14, 0, 0),
		"WeaponR": Vector3(-30, -20, 0), "UpperArmL": Vector3(-30, 0, 34), "ForearmL": Vector3(-30, 0, 0), "ThighL": Vector3(-24, 0, 6),
		"ShinL": Vector3(18, 0, 0), "ThighR": Vector3(12, 0, -6), "ShinR": Vector3(14, 0, 0), "y": 0.02, "z": 0.08, "Ponytail": Vector3(-30, 0, -20)})
	_A("combo3", [[0.0, rcut], [0.09, lowr], [0.2, highl], [0.28, highl], [0.55, ready]], 0.55)
	# 4: мощный завершающий удар сверху.
	var down2 := _add(down, {"y": -0.06, "z": 0.12, "Spine": Vector3(6, 0, 0)})
	_A("combo4", [[0.0, highl], [0.12, up], [0.25, down2], [0.45, down2], [0.8, ready]], 0.8)
	# Тяжёлый удар двумя руками.
	var up_big := _add(up, {"Chest": Vector3(-14, 0, 0), "Spine": Vector3(-6, 0, 0), "ThighL": Vector3(-14, 0, 0), "y": 0.02})
	_A("heavy", [[0.0, ready], [0.38, up_big], [0.48, up_big], [0.6, _add(down, {"y": -0.12, "z": 0.18, "Spine": Vector3(10, 0, 0)})],
		[0.85, _add(down, {"y": -0.12, "z": 0.18})], [1.2, ready]], 1.2)
	# Рывок с ударом: низкий выпад, клинок вперёд.
	var lunge := _pose(base, {"Spine": Vector3(26, 0, 0), "Chest": Vector3(4, -10, 0), "Head": Vector3(-24, 0, 0), "UpperArmR": Vector3(-84, 0, -6),
		"ForearmR": Vector3(-4, 0, 0), "WeaponR": Vector3(62, 0, 0), "UpperArmL": Vector3(10, 0, 30), "ForearmL": Vector3(-20, 0, 0),
		"ThighL": Vector3(-62, 0, 4), "ShinL": Vector3(55, 0, 0), "FootL": Vector3(5, 0, 0), "ThighR": Vector3(38, 0, -4), "ShinR": Vector3(12, 0, 0),
		"y": -0.18 * _sc(), "z": 0.25, "Ponytail": Vector3(-35, 0, 0)})
	_A("dash_attack", [[0.0, ready], [0.1, _add(ready, {"y": -0.08, "Spine": Vector3(14, 0, 0)})], [0.22, lunge], [0.4, lunge],
		[0.48, _add(lunge, {"Chest": Vector3(0, 50, 0), "UpperArmR": Vector3(0, -40, 50), "WeaponR": Vector3(0, -50, 0)})], [0.8, ready]], 0.8)
	# Быстрый укол.
	var thrust := _add(lunge, {"y": 0.08, "z": -0.1, "ThighL": Vector3(25, 0, 0), "ShinL": Vector3(-20, 0, 0), "Spine": Vector3(-10, 0, 0)})
	_A("thrust", [[0.0, ready], [0.08, _add(ready, {"UpperArmR": Vector3(20, 0, 0), "ForearmR": Vector3(-40, 0, 0), "Chest": Vector3(0, -20, 0)})],
		[0.16, thrust], [0.26, thrust], [0.5, ready]], 0.5)
	# Вращение с мечом: таз проворачивается на 360°.
	var spin0 := _add(rcut, {"y": -0.06})
	var sp := []
	for i in 5:
		sp.append([0.08 + i * 0.09, _add(spin0, {"Hips": Vector3(0, -90.0 * i, 0), "Ponytail": Vector3(0, 0, -40)})])
	var spin_end := spin0.duplicate()
	_A("spin", [[0.0, ready], [0.06, cut]] + sp + [[0.441, spin_end], [0.75, ready]], 0.75)
	# Удар в прыжке вниз и атака в воздухе.
	var air_tuck := {"ThighL": Vector3(-60, 0, 6), "ShinL": Vector3(90, 0, 0), "ThighR": Vector3(-30, 0, -6), "ShinR": Vector3(80, 0, 0)}
	_A("jump_slash", [[0.0, _pose(up_big, air_tuck)], [0.22, _pose(up_big, air_tuck)], [0.36, _pose(down2, {"y": -0.2, "ThighL": Vector3(-60, 0, 4), "ShinL": Vector3(80, 0, 0)})],
		[0.6, _pose(down2, {"y": -0.2})], [0.95, ready]], 0.95)
	_A("air_attack", [[0.0, _pose(wind, air_tuck)], [0.12, _pose(cut, air_tuck)], [0.2, _pose(cut, air_tuck)], [0.45, _pose(ready, air_tuck)]], 0.45)
	# Критический удар: замах-вспышка и эффектное стряхивание крови с клинка.
	var flick := _pose(ready, {"UpperArmR": Vector3(-30, 40, -60), "ForearmR": Vector3(-20, 0, 0), "WeaponR": Vector3(80, 60, 0), "Chest": Vector3(0, -30, 0),
		"Head": Vector3(-6, 30, 0)})
	_A("critical", [[0.0, down2], [0.3, _add(down2, {"Chest": Vector3(0, 10, 0)})], [0.5, flick], [0.75, flick], [1.1, ready]], 1.1)
	# Защитная стойка: клинок поперёк перед собой (только верх тела).
	var guard := _pose(base, {"UpperArmR": Vector3(-62, -20, -36), "ForearmR": Vector3(-70, 0, 0), "HandR": Vector3(0, 0, -30), "WeaponR": Vector3(20, 80, 0),
		"UpperArmL": Vector3(-60, 0, -30), "ForearmL": Vector3(-70, 0, 0), "Chest": Vector3(-4, -6, 0), "Head": Vector3(-4, 0, 0)})
	_A("guard", [[0.0, guard], [1.0, _add(guard, {"Chest": Vector3(-1, 0, 0)})], [2.0, guard]], 2.0, true)
	_A("guard_hit", [[0.0, guard], [0.06, _add(guard, {"Chest": Vector3(-10, 0, 0), "UpperArmR": Vector3(14, 0, 0), "Head": Vector3(-8, 0, 0)})], [0.35, guard]], 0.35)
	_A("combat_idle", [[0.0, ready], [1.2, _add(ready, {"Chest": Vector3(-2, 0, 0), "y": 0.005})], [2.4, ready]], 2.4, true)


# ================================================================ ПАЛАДИН

func _paladin(base: Dictionary) -> void:
	var atk := _attacks(base)
	var raise: Dictionary = atk[0][1][1]
	var slam: Dictionary = atk[0][2][1]
	var sw0: Dictionary = atk[2][1][1]
	var sw1: Dictionary = _add(atk[2][2][1], {"WeaponR": Vector3(88, 0, 0)})
	# Щит у бедра (лицом наружу) и щит перед собой.
	var sh_low := {"UpperArmL": Vector3(-28, 0, 4), "ForearmL": Vector3(-62, 0, 0), "HandL": Vector3(0, 0, 0), "WeaponL": _shield_rot(-90.0, 35.0)}
	var ua := -48.0
	var fa := -66.0
	var sh_up := {"UpperArmL": Vector3(ua, 22, -40), "ForearmL": Vector3(fa, 0, 0), "HandL": Vector3(0, 0, 0), "WeaponL": _shield_rot(ua + fa, -14.0),
		"Chest": Vector3(-2, 12, 0), "Spine": Vector3(4, 6, 0), "Head": Vector3(6, -14, 0)}
	var ready := _pose(base, sh_low)
	# Стойка блока (верх тела) и реакции щита.
	var block := _pose(base, sh_up)
	_A("block", [[0.0, block], [1.2, _add(block, {"Chest": Vector3(-1, 0, 0)})], [2.4, block]], 2.4, true)
	var hit_b := _add(block, {"UpperArmL": Vector3(16, 0, 0), "ForearmL": Vector3(-14, 0, 0), "WeaponL": Vector3(0, 0, 0), "Chest": Vector3(-8, 0, 0),
		"Spine": Vector3(-4, 0, 0), "Head": Vector3(-8, 0, 0)})
	hit_b["WeaponL"] = _shield_rot(ua + 16.0 + fa - 14.0, -14.0)
	_A("block_hit", [[0.0, block], [0.05, hit_b], [0.4, block]], 0.4)
	var heavy_b := _add(hit_b, {"Chest": Vector3(-6, 0, 0), "Spine": Vector3(-6, 0, 0)})
	_A("block_heavy", [[0.0, block], [0.06, heavy_b], [0.25, heavy_b], [0.7, block]], 0.7)
	# Пробитая защита: щит отброшен в сторону, паладин отступает.
	var broken := _add(base, {"UpperArmL": Vector3(-30, 0, 62), "ForearmL": Vector3(-20, 0, 0), "Chest": Vector3(-14, 24, 0), "Spine": Vector3(-8, 0, 0),
		"Head": Vector3(-16, 0, 0), "ThighL": Vector3(-24, 0, 6), "ShinL": Vector3(30, 0, 0), "ThighR": Vector3(24, 0, -6), "ShinR": Vector3(25, 0, 0),
		"UpperArmR": Vector3(-20, 0, -24), "y": -0.08, "z": -0.14})
	broken["WeaponL"] = _shield_rot(-50.0, 60.0)
	_A("guard_break", [[0.0, block], [0.1, broken], [0.6, _add(broken, {"Spine": Vector3(18, 0, 0), "Chest": Vector3(10, -10, 0)})], [1.2, ready]], 1.2)
	# Удар щитом.
	var bash0 := _pose(ready, {"UpperArmL": Vector3(-30, 0, 30), "ForearmL": Vector3(-90, 0, 0), "WeaponL": _shield_rot(-120.0, 10.0), "Chest": Vector3(0, -30, 0),
		"Spine": Vector3(4, -10, 0), "ThighL": Vector3(-10, 0, 6), "ThighR": Vector3(14, 0, -6), "y": -0.05})
	var bash1 := _pose(ready, {"UpperArmL": Vector3(-80, 10, -20), "ForearmL": Vector3(-40, 0, 0), "WeaponL": _shield_rot(-120.0, -10.0), "Chest": Vector3(6, 28, 0),
		"Spine": Vector3(14, 10, 0), "Head": Vector3(-8, -20, 0), "ThighL": Vector3(-48, 0, 6), "ShinL": Vector3(45, 0, 0), "ThighR": Vector3(26, 0, -6),
		"ShinR": Vector3(14, 0, 0), "y": -0.12, "z": 0.24})
	_A("shield_bash", [[0.0, ready], [0.18, bash0], [0.3, bash1], [0.45, bash1], [0.85, ready]], 0.85)
	# Тяжёлые удары мечом (одной рукой, щит прикрывает корпус).
	_A("heavy1", [[0.0, ready], [0.32, _pose(sw0, sh_low)], [0.5, _pose(sw1, sh_low)], [0.62, _pose(sw1, sh_low)], [1.0, ready]], 1.0)
	_A("heavy2", [[0.0, ready], [0.36, _pose(raise, sh_low)], [0.52, _pose(slam, sh_low)], [0.7, _pose(slam, sh_low)], [1.1, ready]], 1.1)
	var d_hi := _pose(ready, {"Chest": Vector3(-10, -34, 0), "Spine": Vector3(-4, -10, 0), "UpperArmR": Vector3(-150, 20, -40), "ForearmR": Vector3(-40, 0, 0),
		"WeaponR": Vector3(-30, 20, 0), "ThighR": Vector3(10, 0, -6), "y": -0.02})
	var d_lo := _pose(ready, {"Chest": Vector3(22, 38, 0), "Spine": Vector3(12, 14, 0), "UpperArmR": Vector3(-56, -30, 26), "ForearmR": Vector3(-10, 0, 0),
		"WeaponR": Vector3(30, -30, 0), "ThighL": Vector3(-40, 0, 6), "ShinL": Vector3(40, 0, 0), "ThighR": Vector3(24, 0, -6), "ShinR": Vector3(24, 0, 0),
		"y": -0.14, "z": 0.14})
	_A("heavy3", [[0.0, ready], [0.36, d_hi], [0.52, d_lo], [0.72, d_lo], [1.15, ready]], 1.15)
	# Двуручный удар (левая рука со щитом тоже ложится на рукоять).
	_A("two_hand", [[0.0, ready], [0.45, _add(raise, {"Chest": Vector3(-8, 0, 0)})], [0.62, _add(slam, {"y": -0.04})], [0.85, slam], [1.3, ready]], 1.3)
	# Прыжок с ударом о землю.
	var crouch := _add(_squat(ready, 50, 80), {"Spine": Vector3(20, 0, 0)})
	var leap := _pose(_add(raise, {"Chest": Vector3(-6, 0, 0)}), {"ThighL": Vector3(-70, 0, 6), "ShinL": Vector3(90, 0, 0), "ThighR": Vector3(-30, 0, -6),
		"ShinR": Vector3(80, 0, 0), "y": 0.0})
	var impact := _add(_squat(slam, 70, 105), {"Spine": Vector3(20, 0, 0)})
	_A("ground_slam", [[0.0, ready], [0.2, crouch], [0.4, leap], [0.62, leap], [0.75, impact], [1.05, impact], [1.5, ready]], 1.5)
	# Заряд (удерживание) и заряженный удар.
	var charge := _pose(ready, {"Chest": Vector3(-6, -40, 0), "Spine": Vector3(0, -14, 0), "UpperArmR": Vector3(-130, 30, -70), "ForearmR": Vector3(-70, 0, 0),
		"WeaponR": Vector3(-40, 40, 0), "Head": Vector3(0, 30, 0)})
	charge = _squat(charge, 30, 50, 10)
	_A("charge", [[0.0, charge], [0.2, _add(charge, {"Chest": Vector3(1, 0, 0), "y": -0.005})], [0.4, charge]], 0.4, true)
	_A("charged_strike", [[0.0, charge], [0.14, d_lo], [0.24, _add(d_lo, {"y": -0.06})], [0.5, _add(d_lo, {"y": -0.06})], [1.0, ready]], 1.0)
	# Контратака после блока: толчок щитом и сразу горизонтальный удар.
	_A("counter", [[0.0, block], [0.1, bash1], [0.22, _pose(sw0, sh_low)], [0.4, _pose(sw1, sh_low)], [0.55, _pose(sw1, sh_low)], [0.9, ready]], 0.9)
	_A("combat_idle", [[0.0, ready], [1.4, _add(ready, {"Chest": Vector3(-1.5, 0, 0), "y": 0.004})], [2.8, ready]], 2.8, true)


# ================================================================ ЛУЧНИК

func _archer(base: Dictionary) -> void:
	var eb := Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0)).get_euler()
	var aim_bow := _deg(eb)
	# Прицельная стойка верха тела: корпус боком (поворот в позвоночнике и груди), лук на линии взгляда.
	var aim := _pose(base, {"Spine": Vector3(0, -40, 0), "Chest": Vector3(0, -45, 0), "Neck": Vector3(0, 18, 0), "Head": Vector3(0, 64, 0),
		"UpperArmL": Vector3(-6, 0, 84), "ForearmL": Vector3(-4, 0, 0), "HandL": Vector3(0, 0, 0), "WeaponL": aim_bow,
		"UpperArmR": Vector3(-10, 0, -78), "ForearmR": Vector3(-120, 0, 0), "HandR": Vector3(0, 0, 0)})
	var full := _pose(aim, {"UpperArmR": Vector3(-6, 0, -86), "ForearmR": Vector3(-160, 0, 0), "Chest": Vector3(-3, -47, 0)})
	var rel := _pose(aim, {"UpperArmR": Vector3(-4, 0, -92), "ForearmR": Vector3(-128, 0, 0), "HandR": Vector3(0, 0, -20), "Chest": Vector3(-4, -50, 0)})
	var quiver := _pose(aim, {"UpperArmR": Vector3(-160, 0, -24), "ForearmR": Vector3(-110, 0, 0), "Head": Vector3(0, 50, 0)})
	_A("aim_ready", [[0.0, aim], [1.0, _add(aim, {"Chest": Vector3(-0.6, 0, 0)})], [2.0, aim]], 2.0, true)
	_A("aim_full", [[0.0, full], [0.3, _add(full, {"UpperArmR": Vector3(0, 0, -1), "Chest": Vector3(0, -0.6, 0)})], [0.6, full]], 0.6, true)
	_A("release", [[0.0, full], [0.05, rel], [0.2, rel], [0.42, quiver], [0.7, aim]], 0.7)
	_A("bow_raise", [[0.0, base], [0.25, aim]], 0.25)
	# Быстрая серия выстрелов.
	var keys := [[0.0, base], [0.12, aim]]
	for i in 3:
		var t := 0.12 + i * 0.26
		keys.append([t + 0.1, full])
		keys.append([t + 0.14, rel])
		keys.append([t + 0.24, quiver if i < 2 else rel])
	keys.append([1.15, base])
	_A("rapid", keys, 1.15)
	# Особый заряженный выстрел: глубокая стойка, долгое натяжение, мощный выпуск.
	var deep := _squat(full, 30, 45, 12)
	deep["Spine"] = Vector3(-6, -42, 0)
	deep["ThighL"] = Vector3(-34, 0, 14)
	deep["ThighR"] = Vector3(10, 0, -14)
	var deep_rel := _pose(deep, {"UpperArmR": Vector3(-4, 0, -96), "ForearmR": Vector3(-120, 0, 0), "HandR": Vector3(0, 0, -30), "Spine": Vector3(-12, -46, 0),
		"z": -0.08})
	_A("special", [[0.0, base], [0.25, aim], [0.6, deep], [1.0, _add(deep, {"Chest": Vector3(-2, -2, 0)})], [1.05, deep_rel], [1.3, deep_rel], [1.7, base]], 1.7)
	# Выстрел в прыжке.
	var air := {"ThighL": Vector3(-60, 0, 10), "ShinL": Vector3(90, 0, 0), "ThighR": Vector3(-20, 0, -10), "ShinR": Vector3(70, 0, 0), "Hips": Vector3(0, -20, 0)}
	_A("jump_shot", [[0.0, _pose(aim, air)], [0.18, _pose(full, air)], [0.24, _pose(rel, air)], [0.55, _pose(aim, air)]], 0.55)
	# Достать стрелу из колчана.
	_A("reload", [[0.0, base], [0.25, _pose(base, {"UpperArmR": Vector3(-160, 0, -24), "ForearmR": Vector3(-110, 0, 0)})], [0.6, base]], 0.6)
	_A("combat_idle", [[0.0, aim], [1.0, _add(aim, {"Chest": Vector3(-0.6, 0, 0)})], [2.0, aim]], 2.0, true)

extends RefCounted
## Параметры шести героев: пропорции тела, черты лица, причёска, палитра, крой.

static func all() -> Array:
	return [kai(), mei(), ryujin(), hana(), ren(), yuna()]


static func by_id(id: String) -> Dictionary:
	for d in all():
		if d["id"] == id:
			return d
	return {}


static func _sword_colors(skin: Color, hair: Color) -> Dictionary:
	return {
		"skin": skin, "lips": skin.lerp(Color(0.78, 0.42, 0.4), 0.35), "hair": hair, "iris": Color(0.2, 0.11, 0.06),
		"cloth_a": Color(0.075, 0.1, 0.19), "cloth_b": Color(0.1, 0.1, 0.115), "cloth_c": Color(0.06, 0.08, 0.15),
		"leather_a": Color(0.085, 0.075, 0.075), "leather_b": Color(0.16, 0.12, 0.1),
		"steel": Color(0.72, 0.74, 0.78), "steel_dark": Color(0.2, 0.21, 0.24), "gold": Color(0.7, 0.72, 0.76),
		"wrap": Color(0.05, 0.06, 0.09), "rune": Color(0.35, 0.72, 1.0), "wood": Color(0.05, 0.05, 0.06),
	}


static func _paladin_colors(skin: Color, hair: Color) -> Dictionary:
	return {
		"skin": skin, "lips": skin.lerp(Color(0.75, 0.4, 0.36), 0.32), "hair": hair, "iris": Color(0.17, 0.09, 0.05),
		"cloth_a": Color(0.05, 0.09, 0.24), "cloth_b": Color(0.1, 0.1, 0.12), "cloth_c": Color(0.78, 0.76, 0.7),
		"leather_a": Color(0.12, 0.09, 0.07), "leather_b": Color(0.2, 0.14, 0.1),
		"steel": Color(0.78, 0.8, 0.83), "steel_dark": Color(0.27, 0.28, 0.31), "gold": Color(0.9, 0.68, 0.3),
		"wrap": Color(0.06, 0.08, 0.2), "rune": Color(1.0, 0.78, 0.38), "wood": Color(0.12, 0.08, 0.05),
	}


static func _archer_colors(skin: Color, hair: Color) -> Dictionary:
	return {
		"skin": skin, "lips": skin.lerp(Color(0.78, 0.44, 0.4), 0.33), "hair": hair, "iris": Color(0.22, 0.13, 0.07),
		"cloth_a": Color(0.1, 0.19, 0.11), "cloth_b": Color(0.065, 0.065, 0.07), "cloth_c": Color(0.15, 0.24, 0.13),
		"leather_a": Color(0.2, 0.125, 0.07), "leather_b": Color(0.3, 0.2, 0.12),
		"steel": Color(0.66, 0.66, 0.66), "steel_dark": Color(0.22, 0.22, 0.22), "gold": Color(0.62, 0.5, 0.28),
		"wrap": Color(0.25, 0.17, 0.1), "rune": Color(0.45, 1.0, 0.75), "wood": Color(0.13, 0.08, 0.05),
		"feather": Color(0.82, 0.8, 0.74),
	}


static func kai() -> Dictionary:
	return {
		"id": "kai", "name": "Кай", "cls": "swordsman", "female": false, "seed": 11, "height": 1.78,
		"shoulder": 0.19, "chest_w": 0.162, "chest_df": 0.102, "chest_db": 0.098, "chest_bump": 0.012,
		"waist_w": 0.13, "waist_d": 0.082, "hip_w": 0.158, "hip_d": 0.093, "neck_r": 0.054,
		"arm_r": 0.043, "fore_r": 0.037, "thigh_r": 0.078, "calf_r": 0.054,
		"face": {"jaw": 1.0, "chin": 1.0, "cheek": 1.0, "eye_w": 0.125, "eye_open": 0.92, "eye_tilt": 0.1,
			"brow": 1.15, "brow_arch": 0.3, "nose": 1.0, "nose_w": 1.0, "mouth_w": 0.1, "lip": 0.9, "lash": 0.9},
		"hair": {"style": "kai", "line": 0.8},
		"colors": _sword_colors(Color(0.85, 0.68, 0.55), Color(0.03, 0.028, 0.03)),
		"torso_mat": "cloth_b", "arm_mat": "cloth_a", "leg_mat": "cloth_b", "boot_mat": "leather_a", "boot_top": 0.27,
		"curl_r": 0.8, "curl_l": 0.45,
	}


static func mei() -> Dictionary:
	return {
		"id": "mei", "name": "Мэй", "cls": "swordsman", "female": true, "seed": 12, "height": 1.68,
		"shoulder": 0.165, "chest_w": 0.142, "chest_df": 0.098, "chest_db": 0.088, "chest_bump": 0.024,
		"waist_w": 0.112, "waist_d": 0.078, "hip_w": 0.158, "hip_d": 0.098, "neck_r": 0.045,
		"arm_r": 0.036, "fore_r": 0.031, "thigh_r": 0.074, "calf_r": 0.05,
		"face": {"jaw": 0.86, "chin": 1.2, "chin_w": 0.06, "cheek": 0.9, "eye_w": 0.132, "eye_open": 1.08, "eye_tilt": 0.13,
			"brow": 0.75, "brow_arch": 0.6, "nose": 0.85, "nose_w": 0.85, "mouth_w": 0.09, "lip": 1.1, "lash": 1.25,
			"crease": true, "width": 0.96},
		"hair": {"style": "mei", "line": 0.8},
		"colors": _sword_colors(Color(0.92, 0.77, 0.66), Color(0.035, 0.03, 0.032)),
		"torso_mat": "cloth_b", "arm_mat": "cloth_a", "leg_mat": "cloth_b", "boot_mat": "leather_a", "boot_top": 0.28,
		"curl_r": 0.8, "curl_l": 0.45,
	}


static func ryujin() -> Dictionary:
	return {
		"id": "ryujin", "name": "Рюдзин", "cls": "paladin", "female": false, "seed": 21, "height": 1.92,
		"shoulder": 0.235, "chest_w": 0.205, "chest_df": 0.132, "chest_db": 0.124, "chest_bump": 0.022,
		"waist_w": 0.162, "waist_d": 0.1, "hip_w": 0.185, "hip_d": 0.105, "neck_r": 0.072,
		"arm_r": 0.064, "fore_r": 0.052, "thigh_r": 0.1, "calf_r": 0.07,
		"face": {"jaw": 1.12, "chin": 1.3, "chin_w": 0.1, "cheek": 1.2, "eye_w": 0.12, "eye_open": 0.85, "eye_tilt": 0.05,
			"brow": 1.35, "brow_arch": 0.2, "nose": 1.1, "nose_w": 1.12, "mouth_w": 0.105, "lip": 0.85, "lash": 0.8,
			"scar": true, "width": 1.03},
		"hair": {"style": "ryujin", "line": 0.78},
		"colors": _paladin_colors(Color(0.8, 0.62, 0.48), Color(0.03, 0.028, 0.03)),
		"torso_mat": "cloth_b", "arm_mat": "cloth_b", "leg_mat": "cloth_b", "boot_mat": "steel_dark", "boot_top": 0.24,
		"palm_mat": "leather_a", "finger_mat": "steel_dark", "hand_k": 1.08, "hand_w": 1.08, "foot_w": 1.08,
		"curl_r": 0.8, "curl_l": 0.75,
	}


static func hana() -> Dictionary:
	return {
		"id": "hana", "name": "Хана", "cls": "paladin", "female": true, "seed": 22, "height": 1.78,
		"shoulder": 0.2, "chest_w": 0.17, "chest_df": 0.11, "chest_db": 0.104, "chest_bump": 0.026,
		"waist_w": 0.135, "waist_d": 0.088, "hip_w": 0.172, "hip_d": 0.104, "neck_r": 0.054,
		"arm_r": 0.05, "fore_r": 0.042, "thigh_r": 0.088, "calf_r": 0.06,
		"face": {"jaw": 0.95, "chin": 1.1, "cheek": 1.15, "eye_w": 0.125, "eye_open": 0.95, "eye_tilt": 0.1,
			"brow": 0.95, "brow_arch": 0.4, "nose": 0.95, "nose_w": 0.92, "mouth_w": 0.095, "lip": 1.0, "lash": 1.1},
		"hair": {"style": "hana", "line": 0.8},
		"colors": _paladin_colors(Color(0.88, 0.72, 0.6), Color(0.035, 0.03, 0.032)),
		"torso_mat": "cloth_b", "arm_mat": "cloth_b", "leg_mat": "cloth_b", "boot_mat": "steel_dark", "boot_top": 0.25,
		"palm_mat": "leather_a", "finger_mat": "steel_dark", "hand_k": 1.04,
		"curl_r": 0.8, "curl_l": 0.75,
	}


static func ren() -> Dictionary:
	return {
		"id": "ren", "name": "Рэн", "cls": "archer", "female": false, "seed": 31, "height": 1.75,
		"shoulder": 0.183, "chest_w": 0.156, "chest_df": 0.1, "chest_db": 0.095, "chest_bump": 0.01,
		"waist_w": 0.128, "waist_d": 0.08, "hip_w": 0.155, "hip_d": 0.092, "neck_r": 0.051,
		"arm_r": 0.041, "fore_r": 0.035, "thigh_r": 0.076, "calf_r": 0.053,
		"face": {"jaw": 0.97, "chin": 0.9, "cheek": 0.95, "eye_w": 0.125, "eye_open": 1.0, "eye_tilt": 0.09,
			"brow": 1.0, "brow_arch": 0.45, "nose": 0.95, "nose_w": 0.96, "mouth_w": 0.098, "lip": 0.9, "lash": 0.9,
			"crease": true},
		"hair": {"style": "ren", "line": 0.8},
		"colors": _archer_colors(Color(0.87, 0.7, 0.57), Color(0.09, 0.06, 0.04)),
		"torso_mat": "cloth_b", "arm_mat": "cloth_a", "leg_mat": "cloth_b", "boot_mat": "leather_b", "boot_top": 0.29,
		"palm_mat": "leather_a", "finger_mat_r": "leather_a", "curl_r": 0.55, "curl_l": 0.8,
	}


static func yuna() -> Dictionary:
	return {
		"id": "yuna", "name": "Юна", "cls": "archer", "female": true, "seed": 32, "height": 1.65,
		"shoulder": 0.16, "chest_w": 0.138, "chest_df": 0.094, "chest_db": 0.086, "chest_bump": 0.024,
		"waist_w": 0.108, "waist_d": 0.075, "hip_w": 0.152, "hip_d": 0.096, "neck_r": 0.043,
		"arm_r": 0.034, "fore_r": 0.029, "thigh_r": 0.071, "calf_r": 0.048,
		"face": {"jaw": 0.84, "chin": 1.1, "chin_w": 0.055, "cheek": 0.9, "eye_w": 0.135, "eye_open": 1.12, "eye_tilt": 0.1,
			"brow": 0.75, "brow_arch": 0.55, "nose": 0.82, "nose_w": 0.82, "mouth_w": 0.088, "lip": 1.1, "lash": 1.3,
			"width": 0.95, "crease": true},
		"hair": {"style": "yuna", "line": 0.79},
		"colors": _archer_colors(Color(0.93, 0.79, 0.68), Color(0.1, 0.065, 0.045)),
		"torso_mat": "cloth_b", "arm_mat": "cloth_a", "leg_mat": "cloth_b", "boot_mat": "leather_b", "boot_top": 0.3,
		"palm_mat": "leather_a", "finger_mat_r": "leather_a", "curl_r": 0.55, "curl_l": 0.8,
	}

extends RefCounted
## PBR-материалы аукционного дома (metallic/roughness — переносятся в glTF как есть).
## Цвет вершин хранит только лёгкое "рисованное" затенение граней.


static func create_all(t: Dictionary) -> Dictionary:
	var glass := _m(Color(0.78, 0.9, 0.95, 0.3), null, null, 0.05, 0.0)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return {
		"glass_clear": glass,
		"clay": _m(Color(0.74, 0.44, 0.3), t.cloth, null, 0.9),
		"planks": _m(Color(0.78, 0.64, 0.54), t.planks, t.planks_n, 0.88),
		"floor": _m(Color(0.92, 0.76, 0.6), t.planks, t.planks_n, 0.8),
		"beam": _m(Color(0.5, 0.39, 0.32), t.grain, t.grain_n, 0.85),
		"wood": _m(Color(0.95, 0.8, 0.62), t.grain, t.grain_n, 0.8),
		"wood_red": _m(Color(0.72, 0.3, 0.22), t.grain, t.grain_n, 0.75),
		"shingle": _m(Color(0.66, 0.58, 0.55), t.grain, t.grain_n, 0.9),
		"stone": _m(Color(1.0, 0.97, 0.92), t.stone, t.stone_n, 0.95),
		"iron": _m(Color(0.26, 0.25, 0.25), t.metal, null, 0.5, 0.85),
		"steel": _m(Color(0.78, 0.8, 0.84), t.metal, null, 0.28, 0.95),
		# Золото чуть светится: в тёмном зале оно не должно отражать голубое небо и зеленеть.
		"gold": _m(Color(1.0, 0.76, 0.32), t.metal, null, 0.32, 0.7, Color(0.9, 0.6, 0.15), 0.12),
		"brass": _m(Color(0.82, 0.58, 0.3), t.metal, null, 0.4, 0.7),
		"rope": _m(Color(0.82, 0.66, 0.44), t.fiber, null, 1.0),
		"net": _m(Color(0.42, 0.36, 0.28), t.fiber, null, 1.0),
		"canvas": _m(Color(0.93, 0.87, 0.72), t.cloth, null, 0.95),
		"cloth_red": _m(Color(0.62, 0.1, 0.12), t.cloth, null, 0.85),
		"cloth_black": _m(Color(0.1, 0.09, 0.09), t.cloth, null, 0.9),
		# Флаг белый: чёрный фон и череп "нарисованы" цветом вершин.
		"flag": _m(Color(0.95, 0.93, 0.88), t.cloth, null, 0.9),
		"lantern_glow": _m(Color(1.0, 0.72, 0.38), null, null, 0.3, 0.0, Color(1.0, 0.55, 0.18), 3.2),
		"glass_dark": _m(Color(0.07, 0.09, 0.11), null, null, 0.15, 0.3),
		"bottle": _m(Color(0.16, 0.42, 0.26), null, null, 0.12, 0.2),
		"gem_red": _m(Color(0.9, 0.08, 0.12), null, null, 0.08, 0.1, Color(0.8, 0.05, 0.1), 0.7),
		"gem_green": _m(Color(0.1, 0.85, 0.35), null, null, 0.08, 0.1, Color(0.05, 0.7, 0.3), 0.7),
		"gem_blue": _m(Color(0.15, 0.45, 1.0), null, null, 0.08, 0.1, Color(0.1, 0.35, 0.95), 0.7),
		"orb": _m(Color(0.45, 0.95, 0.9), null, null, 0.1, 0.0, Color(0.25, 0.85, 0.95), 2.6),
		"bone": _m(Color(0.9, 0.85, 0.72), t.grain, null, 0.8),
		"parchment": _m(Color(0.9, 0.8, 0.6), t.cloth, null, 0.9),
		"leather": _m(Color(0.42, 0.22, 0.13), t.cloth, null, 0.8),
		"dark": _m(Color(0.04, 0.035, 0.03), null, null, 0.9),
	}


static func _m(color: Color, albedo: Texture2D, normal: Texture2D, roughness: float,
		metallic: float = 0.0, emission: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.vertex_color_use_as_albedo = true
	m.roughness = roughness
	m.metallic = metallic
	if albedo != null:
		m.albedo_texture = albedo
	if normal != null:
		m.normal_enabled = true
		m.normal_texture = normal
		m.normal_scale = 0.8
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m

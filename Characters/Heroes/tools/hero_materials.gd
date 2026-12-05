extends RefCounted
## Материалы героев: кожа лица (с подповерхностным рассеянием), волосы, ткани, кожа (leather),
## сталь, золото, светящиеся руны. Детали поверхности — процедурные текстуры с трипланарной
## проекцией в локальных координатах (не «плывут» при анимации).

var textures := {}


func _noise_img(seed_v: int, freq: float, octaves: int, size: int, stretch: Vector2 = Vector2.ONE) -> Image:
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = octaves
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			# Бесшовность: смешиваем 4 сдвинутых копии.
			var fx := float(x) / size
			var fy := float(y) / size
			var a := n.get_noise_2d(x * stretch.x, y * stretch.y)
			var b := n.get_noise_2d((x - size) * stretch.x, y * stretch.y)
			var c := n.get_noise_2d(x * stretch.x, (y - size) * stretch.y)
			var d := n.get_noise_2d((x - size) * stretch.x, (y - size) * stretch.y)
			var v := lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)
			v = clampf(v * 0.5 + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	return img


func _weave_img(size: int) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for y in size:
		for x in size:
			var cx := float(x % 8) / 8.0
			var cy := float(y % 8) / 8.0
			var over := ((x / 8) + (y / 8)) % 2 == 0
			var v := 0.5 + 0.35 * (sin(cx * PI) if over else sin(cy * PI)) + rng.randf_range(-0.06, 0.06)
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	return img


func _tex(img: Image, normal_strength: float = -1.0) -> ImageTexture:
	var im := img.duplicate() as Image
	if normal_strength > 0.0:
		im.bump_map_to_normal_map(normal_strength)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


func make_textures() -> void:
	var leather := _noise_img(11, 0.09, 4, 256)
	var grain := _noise_img(23, 0.03, 3, 256)
	var brushed := _noise_img(37, 0.06, 3, 256, Vector2(0.08, 2.5))
	var weave := _weave_img(128)
	var skin := _noise_img(51, 0.25, 2, 128)
	textures["leather_n"] = _tex(leather, 4.0)
	textures["leather_a"] = _tex(_lighten(leather, 0.78))
	textures["grain_a"] = _tex(_lighten(grain, 0.85))
	textures["metal_n"] = _tex(brushed, 1.6)
	textures["metal_r"] = _tex(brushed)
	textures["weave_n"] = _tex(weave, 3.0)
	textures["skin_n"] = _tex(skin, 0.6)
	for k in textures:
		textures[k].resource_name = k


func _lighten(img: Image, lo: float) -> Image:
	var im := img.duplicate() as Image
	for y in im.get_height():
		for x in im.get_width():
			var v := im.get_pixel(x, y).r
			var w := lerpf(lo, 1.0, v)
			im.set_pixel(x, y, Color(w, w, w, 1.0))
	return im


func _base(color: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	m.vertex_color_use_as_albedo = true
	return m


func _tri(m: StandardMaterial3D, scale: float) -> void:
	m.uv1_triplanar = true
	m.uv1_world_triplanar = false
	m.uv1_scale = Vector3(scale, scale, scale)
	m.uv1_triplanar_sharpness = 2.0


func cloth(color: Color, rough: float = 0.92) -> StandardMaterial3D:
	var m := _base(color, rough)
	m.normal_enabled = true
	m.normal_texture = textures["weave_n"]
	m.normal_scale = 0.5
	_tri(m, 28.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.rim_enabled = true
	m.rim = 0.25
	m.rim_tint = 0.6
	return m


func leather(color: Color, rough: float = 0.62) -> StandardMaterial3D:
	var m := _base(color, rough)
	m.albedo_texture = textures["leather_a"]
	m.normal_enabled = true
	m.normal_texture = textures["leather_n"]
	m.normal_scale = 0.45
	_tri(m, 7.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.clearcoat_enabled = true
	m.clearcoat = 0.1
	m.clearcoat_roughness = 0.6
	return m


func metal(color: Color, rough: float = 0.32) -> StandardMaterial3D:
	var m := _base(color, rough, 0.92)
	m.normal_enabled = true
	m.normal_texture = textures["metal_n"]
	m.normal_scale = 0.25
	m.roughness_texture = textures["metal_r"]
	_tri(m, 5.0)
	return m


func glow(color: Color, energy: float) -> StandardMaterial3D:
	var m := _base(color, 0.3)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


func skin(color: Color) -> StandardMaterial3D:
	var m := _base(color, 0.52)
	m.subsurf_scatter_enabled = true
	m.subsurf_scatter_strength = 0.22
	m.subsurf_scatter_skin_mode = true
	m.normal_enabled = true
	m.normal_texture = textures["skin_n"]
	m.normal_scale = 0.12
	_tri(m, 40.0)
	m.rim_enabled = true
	m.rim = 0.18
	m.rim_tint = 0.7
	return m


func hair(color: Color) -> StandardMaterial3D:
	var m := _base(color, 0.55)
	m.normal_enabled = true
	m.normal_texture = textures["metal_n"]
	m.normal_scale = 0.6
	_tri(m, 14.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.4
	return m


func simple(color: Color, rough: float = 0.5, unshaded: bool = false) -> StandardMaterial3D:
	var m := _base(color, rough)
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


## Полный набор материалов героя по палитре P.
func make_set(P: Dictionary) -> Dictionary:
	var c: Dictionary = P["colors"]
	var mats := {
		"skin": skin(c["skin"]),
		"lips": skin(c["lips"]),
		"brow": hair(c["hair"].darkened(0.15)),
		"hair": hair(c["hair"]),
		"eye_white": simple(Color(0.92, 0.9, 0.87), 0.25),
		"iris": simple(c["iris"], 0.2),
		"pupil": simple(Color(0.02, 0.015, 0.01), 0.15),
		"eye_hi": simple(Color(1, 1, 1), 0.1, true),
		"lash": simple(Color(0.04, 0.03, 0.03), 0.6),
		"mouth": simple(Color(0.35, 0.12, 0.12), 0.6),
		"scar": skin(c["skin"].darkened(0.12).lerp(Color(0.8, 0.45, 0.4), 0.3)),
		"cloth_a": cloth(c["cloth_a"]),
		"cloth_b": cloth(c["cloth_b"]),
		"cloth_c": cloth(c.get("cloth_c", c["cloth_b"])),
		"leather_a": leather(c["leather_a"]),
		"leather_b": leather(c["leather_b"]),
		"steel": metal(c.get("steel", Color(0.72, 0.74, 0.78)), 0.28),
		"steel_dark": metal(c.get("steel_dark", Color(0.26, 0.27, 0.3)), 0.38),
		"gold": metal(c.get("gold", Color(0.86, 0.66, 0.3)), 0.3),
		"blade": metal(Color(0.85, 0.87, 0.9), 0.12),
		"wood": leather(c.get("wood", Color(0.18, 0.11, 0.07)), 0.55),
		"wrap": cloth(c.get("wrap", Color(0.1, 0.1, 0.12)), 0.8),
		"rune": glow(c["rune"], 2.6),
		"string": simple(Color(0.85, 0.82, 0.72), 0.6),
		"feather": cloth(c.get("feather", Color(0.85, 0.85, 0.82))),
	}
	for k in mats:
		mats[k].resource_name = k
	return mats

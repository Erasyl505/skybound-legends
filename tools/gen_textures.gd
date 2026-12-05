extends SceneTree
# Generates tileable helper textures for the island (detail, normals, clouds, waterfall, soot, banners).
const D := "res://island/textures/"
func noise(freq: float, oct: int, seed: int, t := FastNoiseLite.TYPE_SIMPLEX_SMOOTH) -> FastNoiseLite:
	var n := FastNoiseLite.new(); n.seed = seed; n.frequency = freq; n.fractal_octaves = oct; n.noise_type = t
	n.fractal_type = FastNoiseLite.FRACTAL_FBM; return n
func _init() -> void:
	var s := 512
	# ground detail: light grayscale with clumpy variation (vertex colour carries the hue)
	var n1 := noise(0.02, 5, 11); var n2 := noise(0.09, 3, 12)
	var a: Image = n1.get_seamless_image(s, s, false, false, 0.1)
	var b: Image = n2.get_seamless_image(s, s, false, false, 0.1)
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	for y in s:
		for x in s:
			var v := 0.70 + 0.2 * a.get_pixel(x, y).r + 0.12 * b.get_pixel(x, y).r
			img.set_pixel(x, y, Color(v * 1.0, v * 0.98, v * 0.93))
	img.save_png(D + "ground_detail.png")
	var nn := noise(0.05, 5, 13)
	var nm: Image = nn.get_seamless_image(s, s, false, true, 0.1, true); nm.save_png(D + "ground_normal.png")
	var wn := noise(0.03, 4, 14)
	var wm: Image = wn.get_seamless_image(s, s, false, true, 0.1, true); wm.save_png(D + "water_normal.png")
	# clouds: white with fbm alpha
	var cn := noise(0.005, 5, 15); var ci: Image = cn.get_seamless_image(1024, 1024, false, false, 0.1)
	var cl := Image.create(1024, 1024, false, Image.FORMAT_RGBA8)
	for y in 1024:
		for x in 1024:
			var v := clampf((ci.get_pixel(x, y).r - 0.3) * 1.6, 0.0, 1.0)
			v = v * v * (3.0 - 2.0 * v)
			cl.set_pixel(x, y, Color(0.8 + 0.16 * v, 0.8 + 0.14 * v, 0.84 + 0.12 * v, 0.35 + v * 0.62))
	cl.save_png(D + "cloud_sea.png")
	# waterfall streaks
	var wf := Image.create(256, 512, false, Image.FORMAT_RGBA8)
	var sn := FastNoiseLite.new(); sn.seed = 16; sn.frequency = 1.0; sn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	for y in 512:
		for x in 256:
			var u := float(x) / 256.0; var v := float(y) / 512.0
			var st := sn.get_noise_3d(cos(u * TAU) * 3.0, sin(u * TAU) * 3.0, v * 2.5) * 0.5 + 0.5
			var fine := sn.get_noise_3d(cos(u * TAU) * 14.0, sin(u * TAU) * 14.0, v * 6.0 + 40.0) * 0.5 + 0.5
			var al := clampf(0.35 + st * 0.55 + fine * 0.25, 0.0, 1.0)
			wf.set_pixel(x, y, Color(0.80 + 0.18 * fine, 0.88 + 0.1 * fine, 0.92 + 0.06 * fine, al))
	wf.save_png(D + "waterfall_streaks.png")
	# soot / scorch blob
	var so := Image.create(256, 256, false, Image.FORMAT_RGBA8); var sn2 := noise(0.03, 4, 17)
	for y in 256:
		for x in 256:
			var d := Vector2(x - 128, y - 128).length() / 128.0
			var al := clampf((1.0 - d) * 1.6 + sn2.get_noise_2d(x, y) * 0.8 - 0.2, 0.0, 0.92)
			so.set_pixel(x, y, Color(0.03, 0.025, 0.02, al))
	so.save_png(D + "soot.png")
	# faded heraldic banner: tattered dark red cloth with a pale tower-and-ring emblem
	var bw := 256; var bh := 512; var bn := noise(0.02, 4, 18)
	var bi := Image.create(bw, bh, false, Image.FORMAT_RGBA8)
	for y in bh:
		for x in bw:
			var u := float(x) / bw; var v := float(y) / bh
			var fade := 0.75 + 0.25 * bn.get_noise_2d(x, y)
			var c := Color(0.36, 0.09, 0.07) * fade
			if u < 0.06 or u > 0.94 or v < 0.04: c = Color(0.42, 0.33, 0.16) * fade
			var p := Vector2(u - 0.5, (v - 0.42) * 0.5)
			var r := p.length()
			if r > 0.17 and r < 0.2: c = Color(0.62, 0.54, 0.38) * fade
			if absf(p.x) < 0.05 and v > 0.3 and v < 0.52: c = Color(0.62, 0.54, 0.38) * fade
			if absf(p.x) < 0.09 and v > 0.28 and v < 0.31: c = Color(0.62, 0.54, 0.38) * fade
			var al := 1.0
			var tear := 0.86 + 0.1 * sin(u * 31.0) + 0.06 * bn.get_noise_2d(x * 3, 7)
			if v > tear: al = 0.0
			if bn.get_noise_2d(x * 2, y * 2) > 0.55: al = 0.0
			bi.set_pixel(x, y, Color(c.r, c.g, c.b, al))
	bi.save_png(D + "banner_faded.png")
	print("TEXTURES OK")
	quit()

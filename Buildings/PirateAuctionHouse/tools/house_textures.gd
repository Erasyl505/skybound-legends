extends RefCounted
## Процедурные бесшовные текстуры для аукционного дома: доски, древесина, камень, ткань, верёвка, металл.
## Генерируются кодом (без сторонних картинок) и сохраняются как ресурсы ImageTexture.


## Бесшовный шум: смешивание четырёх сдвинутых копий.
static func _tn(n: FastNoiseLite, x: float, y: float, s: float, fx: float, fy: float) -> float:
	var wx := x / s
	var wy := y / s
	var a := n.get_noise_2d(x * fx, y * fy)
	var b := n.get_noise_2d((x - s) * fx, y * fy)
	var c := n.get_noise_2d(x * fx, (y - s) * fy)
	var d := n.get_noise_2d((x - s) * fx, (y - s) * fy)
	return lerpf(lerpf(a, b, wx), lerpf(c, d, wx), wy)


static func _noise(seed_value: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = 1.0
	return n


static func _tex(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _normal_from(height: Image, strength: float) -> ImageTexture:
	var nm := height.duplicate() as Image
	nm.bump_map_to_normal_map(strength)
	nm.convert(Image.FORMAT_RGB8)
	return _tex(nm)


## Доски: горизонтальные ряды, стыки, гвозди. planks — число досок на текстуру.
static func planks(size: int, planks_count: int, seed_value: int) -> Array:
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var hgt := Image.create(size, size, false, Image.FORMAT_RGB8)
	var n1 := _noise(seed_value)
	var n2 := _noise(seed_value + 7)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var ph := size / planks_count
	var tints: Array[float] = []
	var joints: Array[int] = []
	for p in planks_count:
		tints.append(rng.randf_range(0.8, 1.06))
		joints.append(rng.randi_range(0, size - 1))
	var base := Color(0.64, 0.48, 0.34)
	var s := float(size)
	for y in size:
		var p := y / ph
		var ly := y % ph
		var t: float = tints[p]
		var jx: int = joints[p]
		for x in size:
			var g := _tn(n1, x, y, s, 0.012, 0.32)
			var f := _tn(n2, x, y, s, 0.006, 0.04)
			var v := t * (0.8 + 0.16 * g + 0.12 * f)
			var h := 0.62 + 0.22 * g
			if ly < 2 or ly >= ph - 1:
				v *= 0.32
				h = 0.0
			elif ly < 4 or ly >= ph - 3:
				v *= 0.72
				h = 0.35
			var dx := absi(x - jx)
			dx = mini(dx, size - dx)
			if dx < 2:
				v *= 0.38
				h = 0.05
			for nx in [jx - 7, jx + 7]:
				for ny in [ph / 4, ph - ph / 4]:
					var ddx := absi(x - posmod(nx, size))
					ddx = mini(ddx, size - ddx)
					if ddx * ddx + (ly - ny) * (ly - ny) <= 4:
						v = 0.22
						h = 0.9
			img.set_pixel(x, y, Color(base.r * v, base.g * v, base.b * v))
			hgt.set_pixel(x, y, Color(h, h, h))
	return [_tex(img), _normal_from(hgt, 6.0)]


## Древесина без стыков (балки, мебель, черепица): волокна вдоль X и сучки.
static func grain(size: int, seed_value: int) -> Array:
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var hgt := Image.create(size, size, false, Image.FORMAT_RGB8)
	var n1 := _noise(seed_value)
	var n2 := _noise(seed_value + 3)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var knots: Array[Vector2] = []
	for i in 3:
		knots.append(Vector2(rng.randf_range(0, size), rng.randf_range(0, size)))
	var base := Color(0.62, 0.47, 0.33)
	var s := float(size)
	for y in size:
		for x in size:
			var g := _tn(n1, x, y, s, 0.015, 0.4)
			var f := _tn(n2, x, y, s, 0.01, 0.05)
			var v := 0.82 + 0.15 * g + 0.12 * f
			var h := 0.5 + 0.3 * g
			for k in knots:
				var dx := absf(x - k.x)
				dx = minf(dx, s - dx)
				var dy := absf(y - k.y)
				dy = minf(dy, s - dy)
				var d := sqrt(dx * dx * 0.12 + dy * dy)
				if d < 7.0:
					var rr := 0.72 + 0.28 * smoothstep(0.0, 7.0, d)
					v *= rr
					h *= rr
			img.set_pixel(x, y, Color(base.r * v, base.g * v, base.b * v))
			hgt.set_pixel(x, y, Color(h, h, h))
	return [_tex(img), _normal_from(hgt, 4.0)]


## Каменная кладка фундамента.
static func stone(size: int, seed_value: int) -> Array:
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var hgt := Image.create(size, size, false, Image.FORMAT_RGB8)
	var n1 := _noise(seed_value)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var rows := 4
	var rh := size / rows
	var bounds: Array = []
	var tints: Array = []
	for r in rows:
		var b: Array[int] = []
		var tt: Array[float] = []
		var x0 := rng.randi_range(0, size / 4)
		var cur := x0
		while cur < x0 + size:
			b.append(cur % size)
			tt.append(rng.randf_range(0.78, 1.08))
			cur += rng.randi_range(size / 5, size / 3)
		bounds.append(b)
		tints.append(tt)
	var s := float(size)
	for y in size:
		var r := y / rh
		var ly := y % rh
		var b: Array[int] = bounds[r]
		var tt: Array[float] = tints[r]
		for x in size:
			var idx := -1
			var edge := size
			for i in b.size():
				var dx := absi(x - b[i])
				dx = mini(dx, size - dx)
				edge = mini(edge, dx)
				var start := b[i]
				var off := posmod(x - start, size)
				var nxt := b[(i + 1) % b.size()]
				var span := posmod(nxt - start, size)
				if span == 0:
					span = size
				if off < span and idx < 0:
					idx = i
			if idx < 0:
				idx = 0
			var t: float = tt[idx]
			var g := _tn(n1, x, y, s, 0.05, 0.05)
			var v := t * (0.86 + 0.14 * g)
			var h := 0.6 + 0.3 * g
			var ey := mini(ly, rh - 1 - ly)
			var e := mini(edge, ey)
			if e < 2:
				v = 0.3
				h = 0.0
			elif e < 5:
				v *= 0.8
				h *= 0.75
			img.set_pixel(x, y, Color(0.55 * v, 0.53 * v, 0.5 * v))
			hgt.set_pixel(x, y, Color(h, h, h))
	return [_tex(img), _normal_from(hgt, 5.0)]


## Холст / ткань: плетение и потёртости.
static func cloth(size: int, seed_value: int) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var n1 := _noise(seed_value)
	var s := float(size)
	for y in size:
		for x in size:
			var weave := 0.94 + 0.06 * sin(x * PI * 0.5) * sin(y * PI * 0.5)
			var f := _tn(n1, x, y, s, 0.02, 0.02)
			var v := weave * (0.9 + 0.1 * f)
			img.set_pixel(x, y, Color(v, v, v))
	return _tex(img)


## Верёвка: косые пряди.
static func fiber(size: int) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var v := 0.78 + 0.22 * sin((x + y) * TAU / 16.0)
			img.set_pixel(x, y, Color(v, v * 0.97, v * 0.92))
	return _tex(img)


## Металл: мелкая неоднородность и потёртости.
static func metal(size: int, seed_value: int) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var n1 := _noise(seed_value)
	var n2 := _noise(seed_value + 11)
	var s := float(size)
	for y in size:
		for x in size:
			var a := _tn(n1, x, y, s, 0.03, 0.03)
			var b := _tn(n2, x, y, s, 0.2, 0.2)
			var v := 0.88 + 0.08 * a + 0.04 * b
			img.set_pixel(x, y, Color(v, v, v))
	return _tex(img)


static func create_all() -> Dictionary:
	var pl := planks(512, 8, 11)
	var gr := grain(256, 23)
	var st := stone(256, 37)
	return {
		"planks": pl[0], "planks_n": pl[1],
		"grain": gr[0], "grain_n": gr[1],
		"stone": st[0], "stone_n": st[1],
		"cloth": cloth(128, 51),
		"fiber": fiber(64),
		"metal": metal(128, 61),
	}

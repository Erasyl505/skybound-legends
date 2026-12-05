extends RefCounted
## Общий стиль интерфейса игры: свиток-пергамент для сообщений, «книжный» шрифт, тёмно-золотые панели и кнопки.
## Текстуры рисуются кодом (без внешних картинок) и кэшируются.

const INK := Color(0.23, 0.13, 0.05)
const INK_SOFT := Color(0.36, 0.22, 0.1)
const GOLD := Color(0.96, 0.8, 0.45)
const GOLD_DIM := Color(0.72, 0.58, 0.32)

static var _cache := {}


## Шрифт с засечками (есть в Windows, с кириллицей); если нет — стандартный.
static func font(bold: bool = false) -> Font:
	var key := "font_b" if bold else "font"
	if _cache.has(key):
		return _cache[key]
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Georgia", "Times New Roman", "serif"])
	f.font_weight = 700 if bold else 400
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_cache[key] = f
	return f


static func _hash(x: int, y: int, s: int) -> float:
	var h := (x * 374761393 + y * 668265263 + s * 2147483647) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h % 10000) / 10000.0


static func _noise(x: float, y: float, s: int) -> float:
	var xi := int(floor(x))
	var yi := int(floor(y))
	var fx := x - xi
	var fy := y - yi
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var a := lerpf(_hash(xi, yi, s), _hash(xi + 1, yi, s), fx)
	var b := lerpf(_hash(xi, yi + 1, s), _hash(xi + 1, yi + 1, s), fx)
	return lerpf(a, b, fy)


## Текстура свитка: пергамент с потёртыми краями и свёрнутыми валиками слева и справа.
static func scroll_texture() -> Texture2D:
	if _cache.has("scroll_tex"):
		return _cache["scroll_tex"]
	var w := 512
	var h := 160
	var roll := 34
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var paper := Color(0.92, 0.84, 0.64)
	var dark := Color(0.62, 0.46, 0.25)
	for y in h:
		for x in w:
			var c := Color(0, 0, 0, 0)
			if x < roll or x >= w - roll:
				# валик: цилиндр с тенью
				var lx := float(x if x < roll else w - 1 - x) / float(roll)
				var cy := absf(float(y) - h * 0.5) / (h * 0.5)
				if cy < 0.97:
					var shade := 0.55 + 0.45 * sin(lx * PI)
					var n := _noise(x * 0.5, y * 0.08, 7) * 0.12
					c = Color(0.68, 0.52, 0.3).lerp(Color(0.35, 0.22, 0.1), 1.0 - shade) * (0.94 + n)
					c.a = 1.0
					# торцы валика — тёмные деревянные ручки
					if cy > 0.86:
						c = Color(0.25, 0.14, 0.06) * (0.8 + 0.3 * shade)
						c.a = 1.0
			else:
				var ex := minf(float(x - roll), float(w - roll - 1 - x)) / 22.0
				var ey := minf(float(y - 10), float(h - 11 - y)) / 16.0
				# рваный нижний и верхний край
				var tear := _noise(x * 0.09, 0.0, 3) * 7.0 + _noise(x * 0.4, 1.0, 5) * 2.0
				if y < 6 + tear * 0.6 or y > h - 7 - tear * 0.6:
					continue
				var e := clampf(minf(ex, ey), 0.0, 1.0)
				var n2 := _noise(x * 0.035, y * 0.05, 1) * 0.6 + _noise(x * 0.2, y * 0.2, 2) * 0.4
				c = dark.lerp(paper, smoothstep(0.0, 1.0, e)) * (0.9 + n2 * 0.16)
				# пятна времени
				var spot := _noise(x * 0.012, y * 0.03, 9)
				if spot > 0.72:
					c = c.lerp(dark, (spot - 0.72) * 1.4)
				c.a = 1.0
			img.set_pixel(x, y, c)
	var t := ImageTexture.create_from_image(img)
	_cache["scroll_tex"] = t
	return t


## Стиль «свиток» для Label/Panel: тянется по ширине, валики остаются по краям.
static func scroll_box(pad_x: float = 58.0, pad_y: float = 22.0) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = scroll_texture()
	s.texture_margin_left = 40
	s.texture_margin_right = 40
	s.texture_margin_top = 24
	s.texture_margin_bottom = 24
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


## Подпись в стиле свитка (тёмные чернила по пергаменту).
static func scroll_label(l: Label, size: int = 22) -> void:
	l.add_theme_stylebox_override("normal", scroll_box())
	l.add_theme_font_override("font", font(true))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", INK)
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_color_override("font_shadow_color", Color(1, 0.95, 0.8, 0.35))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## Тёмная панель с золотой рамкой (меню, настройки).
static func dark_panel(alpha: float = 0.78) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.05, 0.045, 0.06, alpha)
	s.border_color = Color(GOLD_DIM, 0.85)
	s.set_border_width_all(2)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(22)
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 12
	return s


static func _btn_box(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(4)
	s.content_margin_left = 26
	s.content_margin_right = 26
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


## Кнопка меню: тёмная, золотая надпись, при наведении — подсветка.
static func menu_button(b: Button, size: int = 26) -> void:
	b.add_theme_font_override("font", font(true))
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", GOLD)
	b.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.78))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 0.9))
	b.add_theme_color_override("font_focus_color", Color(1, 0.95, 0.78))
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.45, 0.38))
	b.add_theme_stylebox_override("normal", _btn_box(Color(0.06, 0.05, 0.06, 0.55), Color(GOLD_DIM, 0.35), 1))
	b.add_theme_stylebox_override("hover", _btn_box(Color(0.22, 0.15, 0.06, 0.85), GOLD, 2))
	b.add_theme_stylebox_override("pressed", _btn_box(Color(0.35, 0.24, 0.08, 0.95), GOLD, 2))
	b.add_theme_stylebox_override("focus", _btn_box(Color(0, 0, 0, 0), Color(GOLD, 0.6), 1))
	b.add_theme_stylebox_override("disabled", _btn_box(Color(0.05, 0.05, 0.05, 0.4), Color(0.3, 0.3, 0.3, 0.3), 1))
	b.add_theme_stylebox_override("hover_pressed", _btn_box(Color(0.35, 0.24, 0.08, 0.95), GOLD, 2))
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.focus_mode = Control.FOCUS_NONE


## Обычная подпись на тёмной панели.
static func text(l: Label, size: int = 18, c: Color = Color(0.93, 0.88, 0.78), bold: bool = false) -> void:
	l.add_theme_font_override("font", font(bold))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 4)

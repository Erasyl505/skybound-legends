extends RefCounted
## Боевые эффекты без внешних файлов: искры, ударная волна, всплывающий текст
## и звуки, синтезированные прямо в коде (звон металла, глухой удар, свист клинка, тетива).

static var _sounds := {}


## Сноп искр в точке pos.
static func sparks(at: Node, pos: Vector3, color: Color = Color(1.0, 0.75, 0.3), amount: int = 26, speed: float = 6.0) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = amount
	p.lifetime = 0.45
	p.explosiveness = 1.0
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -12, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var m := BoxMesh.new()
	m.size = Vector3(0.012, 0.012, 0.05)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.0
	m.material = mat
	p.mesh = m
	p.particle_flag_align_y = true
	_spawn(at, p, pos, 1.2)
	p.emitting = true
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = 0.8
	l.omni_range = 1.4
	_spawn(at, l, pos, 0.15)


## Кольцевая ударная волна по земле.
static func shockwave(at: Node, pos: Vector3, radius: float, color: Color = Color(1.0, 0.8, 0.4)) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.0
	mi.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.0
	mi.material_override = mat
	mi.scale = Vector3(0.3, 0.2, 0.3)
	_spawn(at, mi, pos + Vector3(0, 0.08, 0), 0.6)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(radius, 0.3, radius), 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.45)
	sparks(at, pos + Vector3(0, 0.2, 0), color, 40, 8.0)


## Всплывающая надпись (урон, «Блок!», «Пробит!»).
static func popup(at: Node, pos: Vector3, text: String, color: Color = Color(1, 0.9, 0.4), size: int = 64) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 12
	l.modulate = color
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	_spawn(at, l, pos, 1.0)
	var tw := l.create_tween()
	tw.tween_property(l, "global_position:y", pos.y + 0.7, 0.8)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8)


static func _spawn(at: Node, n: Node3D, pos: Vector3, life: float) -> void:
	var scene := at.get_tree().current_scene if at.get_tree().current_scene else at.get_tree().root
	scene.add_child(n)
	n.global_position = pos
	at.get_tree().create_timer(life).timeout.connect(n.queue_free)


## Звук в точке. kind: clang (металл), clang_heavy, thud (удар по телу), whoosh (взмах), bow (тетива), boom (удар о землю).
static func sound(at: Node, pos: Vector3, kind: String, volume_db: float = 0.0) -> void:
	var s := AudioStreamPlayer3D.new()
	s.stream = _get_sound(kind)
	s.volume_db = volume_db
	s.pitch_scale = randf_range(0.94, 1.06)
	s.unit_size = 6.0
	_spawn(at, s, pos, 1.6)
	s.play()


static func _get_sound(kind: String) -> AudioStreamWAV:
	if _sounds.has(kind):
		return _sounds[kind]
	var rate := 22050
	var dur := 0.5
	match kind:
		"thud":
			dur = 0.25
		"whoosh":
			dur = 0.28
		"bow":
			dur = 0.35
		"boom":
			dur = 0.9
		"clang_heavy":
			dur = 0.8
	var n := int(rate * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		var v := 0.0
		match kind:
			"clang", "clang_heavy":
				var heavy := kind == "clang_heavy"
				var base := 520.0 if heavy else 760.0
				for f in [1.0, 1.52, 2.31, 3.17, 4.43]:
					v += sin(TAU * base * f * t) * exp(-t * (6.0 + f * 3.0)) / f
				v += rng.randf_range(-1, 1) * exp(-t * 70.0) * 0.8
				v *= 0.55
			"thud":
				lp = lerpf(lp, rng.randf_range(-1, 1), 0.08)
				v = (lp * 3.0 + sin(TAU * 90.0 * t) * 0.6) * exp(-t * 22.0)
			"whoosh":
				lp = lerpf(lp, rng.randf_range(-1, 1), 0.18 + 0.3 * sin(PI * t / dur))
				v = lp * sin(PI * t / dur) * 1.6
			"bow":
				v = (sin(TAU * 140.0 * t) * 0.7 + sin(TAU * 285.0 * t) * 0.3) * exp(-t * 14.0) + rng.randf_range(-1, 1) * exp(-t * 90.0) * 0.4
			"boom":
				lp = lerpf(lp, rng.randf_range(-1, 1), 0.04)
				v = (lp * 4.0 + sin(TAU * 55.0 * t) * 0.7) * exp(-t * 5.0)
		var sv := int(clampf(v, -1.0, 1.0) * 30000.0)
		data.encode_s16(i * 2, sv)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	_sounds[kind] = w
	return w

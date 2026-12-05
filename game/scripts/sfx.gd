extends RefCounted
## Простые звуки, синтезированные в коде (без внешних файлов): тон с затуханием и низкий гул.

static func tone(freq: float, seconds: float = 0.9, harmonics: Array = [1.0, 0.5, 0.25], vol: float = 0.5) -> AudioStreamWAV:
	var rate := 22050
	var n := int(seconds * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var env := minf(1.0, t * 40.0) * exp(-t * 3.2 / seconds)
		var v := 0.0
		for h in harmonics.size():
			v += sin(TAU * freq * (h + 1) * t) * float(harmonics[h])
		v *= env * vol / maxf(1.0, harmonics.size() * 0.6)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.data = data
	return s


static func rumble(seconds: float = 3.0, vol: float = 0.55) -> AudioStreamWAV:
	var rate := 22050
	var n := int(seconds * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var lp := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in n:
		var t := float(i) / rate
		var env := minf(1.0, t * 3.0) * minf(1.0, (seconds - t) * 1.5)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.02)
		var v := (lp * 3.0 + sin(TAU * 38.0 * t) * 0.35) * env * vol
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.data = data
	return s


static func play(at: Node3D, stream: AudioStream, db: float = 0.0) -> void:
	if at == null or not at.is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = db
	p.unit_size = 18.0
	p.max_distance = 220.0
	at.add_child(p)
	p.play()
	p.finished.connect(p.queue_free)

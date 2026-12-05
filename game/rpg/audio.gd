extends Node
## Audio (автозагрузка): музыка локаций с плавной сменой, звуковые эффекты (2D/3D), озвученные реплики
## с субтитрами. Шины: Music, SFX, Voice (громкость — в настройках звука).
## Все звуки и музыка — оригинальные, синтезированы инструментами проекта (tools/audio).

signal line_finished(id: String)

const MUSIC_DIR := "res://game/audio/music/"
const SFX_DIR := "res://game/audio/sfx/"
const VOICE_DIR := "res://game/audio/voice/"
const LINES_PATH := "res://game/data/voice_lines.json"
const UIStyle := preload("res://game/scripts/ui_style.gd")

const SPEAKERS := {
	"narrator": "Рассказчик", "azrak": "Азрак", "giant": "", "elder": "", "old_woman": "",
}

var lines := {}
var current_music := ""
var _music: Array[AudioStreamPlayer] = []
var _mi := 0
var _cache := {}
var _voice: AudioStreamPlayer
var _queue: Array = []
var _cur_line := ""
var _sub_layer: CanvasLayer
var _sub_panel: PanelContainer
var _sub_name: Label
var _sub_text: Label
var _sub_t := 0.0
var _pool: Array[AudioStreamPlayer] = []
var _duck := 0.0
var _music_base_db := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = -80.0
		add_child(p)
		_music.append(p)
	_voice = AudioStreamPlayer.new()
	_voice.bus = "Voice"
	add_child(_voice)
	_voice.finished.connect(_on_voice_done)
	for i in 10:
		var s := AudioStreamPlayer.new()
		s.bus = "SFX"
		add_child(s)
		_pool.append(s)
	if FileAccess.file_exists(LINES_PATH):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(LINES_PATH))
		if d is Dictionary:
			lines = d.get("lines", {})
	_build_subs()
	apply_volumes()


func _ensure_buses() -> void:
	for b: String in ["Music", "SFX", "Voice"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")


func apply_volumes() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	var st: Dictionary = gs.get("settings")
	for e: Array in [["Music", "music_vol", 0.7], ["SFX", "sfx_vol", 0.9], ["Voice", "voice_vol", 1.0]]:
		var v := clampf(float(st.get(e[1], e[2])), 0.0, 1.0)
		var i := AudioServer.get_bus_index(String(e[0]))
		if i >= 0:
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
			if String(e[0]) == "Music":
				_music_base_db = linear_to_db(maxf(v, 0.0001))
			AudioServer.set_bus_mute(i, v <= 0.001)


func _load(path: String) -> AudioStream:
	if _cache.has(path):
		return _cache[path]
	if not ResourceLoader.exists(path):
		_cache[path] = null
		return null
	var s := load(path) as AudioStream
	_cache[path] = s
	return s


# ---------------------------------------------------------------- музыка

func music(name: String, fade: float = 2.0) -> void:
	if name == current_music:
		return
	current_music = name
	var old := _music[_mi]
	_mi = 1 - _mi
	var nw := _music[_mi]
	if old.playing:
		var tw := create_tween()
		tw.tween_property(old, "volume_db", -60.0, fade)
		tw.tween_callback(old.stop)
	if name == "":
		return
	var s := _load(MUSIC_DIR + name + ".wav")
	if s == null:
		return
	if s is AudioStreamWAV:
		var w := s as AudioStreamWAV
		if w.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * w.mix_rate)
	nw.stream = s
	nw.volume_db = -50.0
	nw.play()
	var tw2 := create_tween()
	tw2.tween_property(nw, "volume_db", -4.0, fade)


func _process(dt: float) -> void:
	# приглушать музыку, пока звучит голос
	var want := -7.0 if _voice.playing else 0.0
	_duck = lerpf(_duck, want, minf(1.0, dt * 4.0))
	var mi := AudioServer.get_bus_index("Music")
	if mi >= 0:
		AudioServer.set_bus_volume_db(mi, _music_base_db + _duck)
	if _sub_t > 0.0:
		_sub_t -= dt
		_sub_panel.modulate.a = clampf(_sub_t * 3.0, 0.0, 1.0)
		if _sub_t <= 0.0:
			_sub_panel.visible = false


# ---------------------------------------------------------------- эффекты

## Звук без позиции (интерфейс) либо в точке мира (pos).
func sfx(name: String, pos: Variant = null, db: float = 0.0, pitch: float = 1.0) -> void:
	var s := _load(SFX_DIR + name + ".wav")
	if s == null:
		return
	if pos is Vector3:
		var tree := get_tree()
		if tree == null or tree.current_scene == null:
			return
		var p := AudioStreamPlayer3D.new()
		p.stream = s
		p.bus = "SFX"
		p.volume_db = db
		p.pitch_scale = pitch * randf_range(0.95, 1.05)
		p.unit_size = 10.0
		p.max_distance = 90.0
		tree.current_scene.add_child(p)
		p.global_position = pos
		p.play()
		p.finished.connect(p.queue_free)
		return
	for pl in _pool:
		if not pl.playing:
			pl.stream = s
			pl.volume_db = db
			pl.pitch_scale = pitch
			pl.play()
			return


# ---------------------------------------------------------------- голос и субтитры

func has_line(id: String) -> bool:
	return lines.has(id)


func line_text(id: String) -> String:
	return String((lines.get(id, {}) as Dictionary).get("text", ""))


## Сыграть реплику с субтитрами. speaker — имя говорящего (пусто — из голоса). Реплики встают в очередь.
func say(id: String, speaker: String = "", text_override: String = "") -> void:
	_queue.append([id, speaker, text_override])
	if not _voice.playing and _cur_line == "":
		_next()


## Сколько секунд длится реплика.
func line_length(id: String) -> float:
	var s := _load(VOICE_DIR + id + ".wav")
	return s.get_length() if s != null else maxf(2.0, line_text(id).length() * 0.06)


func stop_voice() -> void:
	_queue.clear()
	_voice.stop()
	_cur_line = ""
	_sub_t = minf(_sub_t, 0.3)


func is_speaking() -> bool:
	return _voice.playing or _cur_line != "" or not _queue.is_empty()


func _next() -> void:
	if _queue.is_empty():
		_cur_line = ""
		return
	var e: Array = _queue.pop_front()
	var id := String(e[0])
	_cur_line = id
	var l: Dictionary = lines.get(id, {})
	var text := String(e[2]) if String(e[2]) != "" else String(l.get("text", ""))
	var who := String(e[1])
	if who == "":
		who = String(SPEAKERS.get(String(l.get("voice", "")), ""))
	subtitle(who, text, line_length(id) + 0.6)
	var s := _load(VOICE_DIR + id + ".wav")
	if s != null:
		_voice.stream = s
		_voice.play()
	else:
		get_tree().create_timer(line_length(id)).timeout.connect(_on_voice_done)


func _on_voice_done() -> void:
	var id := _cur_line
	_cur_line = ""
	line_finished.emit(id)
	_next()


func subtitle(who: String, text: String, seconds: float) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and not bool(gs.get("settings").get("subtitles", true)):
		return
	_sub_name.text = who
	_sub_name.visible = who != ""
	_sub_text.text = text
	_sub_panel.visible = true
	_sub_panel.modulate.a = 1.0
	_sub_t = seconds


func _build_subs() -> void:
	_sub_layer = CanvasLayer.new()
	_sub_layer.layer = 60
	add_child(_sub_layer)
	_sub_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.02, 0.03, 0.72)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	_sub_panel.add_theme_stylebox_override("panel", sb)
	_sub_panel.anchor_left = 0.5
	_sub_panel.anchor_right = 0.5
	_sub_panel.anchor_top = 1.0
	_sub_panel.anchor_bottom = 1.0
	_sub_panel.offset_left = -470
	_sub_panel.offset_right = 470
	_sub_panel.offset_top = -205
	_sub_panel.offset_bottom = -140
	_sub_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_sub_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub_panel.visible = false
	_sub_layer.add_child(_sub_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	_sub_panel.add_child(v)
	_sub_name = Label.new()
	UIStyle.text(_sub_name, 17, UIStyle.GOLD, true)
	v.add_child(_sub_name)
	_sub_text = Label.new()
	UIStyle.text(_sub_text, 21, Color(0.97, 0.95, 0.9))
	_sub_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_text.custom_minimum_size = Vector2(900, 0)
	v.add_child(_sub_text)

extends Node3D
## Зал последней битвы — один огромный зал. Отвечает за «живое» окружение:
##  • парящие обломки кружат вокруг центра (во второй фазе — быстрее);
##  • кольца платформы вращаются, во время вступления платформа пробуждается и Азрак поднимается из неё;
##  • во второй фазе свет зала меняется на багрово-фиолетовый, каналы в полу пульсируют;
##  • после победы в центре открывается путь назад, игра запоминает победу.
## Узлы: Arena (dungeon_arena.gd, в ней Boss), Floaters, Rings, Channels, PhaseLights, ExitPortal, ExitFX.

var _t := 0.0
var _phase := 1
var _boss: Node3D
var _arena: Node
var _rise_from := 0.0
var _boss_home := Vector3.ZERO
var _float_data: Array = []
var _base_cols := {}


func _ready() -> void:
	_arena = get_node_or_null("Arena")
	_boss = get_node_or_null("Arena/Boss") as Node3D
	if _arena != null and _arena.has_signal("won"):
		_arena.connect("won", _on_won)
	for f in _kids("Floaters"):
		var p := f.position
		_float_data.append([Vector2(p.x, p.z).length(), atan2(p.z, p.x), p.y, randf_range(0.6, 1.2), f])
	for l in _kids("PhaseLights"):
		_base_cols[l] = (l as Light3D).light_color
	_exit(false)
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.call("get_flag", "final_boss_defeated", false):
		_exit(true)
	elif _boss != null:
		_boss_home = _boss.global_position
		_boss.global_position = _boss_home - Vector3(0, 7.0, 0)


func _kids(path: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var n := get_node_or_null(path)
	if n != null:
		for c in n.get_children():
			if c is Node3D:
				out.append(c)
	return out


func _exit(on: bool) -> void:
	var p := get_node_or_null("ExitPortal")
	if p != null:
		p.set("enabled", on)
	var fx := get_node_or_null("ExitFX") as Node3D
	if fx != null:
		fx.visible = on


func _process(delta: float) -> void:
	_t += delta
	var speed := 1.0 if _phase == 1 else 2.2
	for d: Array in _float_data:
		var f := d[4] as Node3D
		var a: float = d[1] + _t * 0.05 * float(d[3]) * speed
		f.position = Vector3(cos(a) * float(d[0]), float(d[2]) + sin(_t * 0.6 + float(d[1])) * 1.2, sin(a) * float(d[0]))
		f.rotation += Vector3(0.05, 0.11, 0.03) * delta * speed
	var astate := String(_arena.get("state")) if _arena != null else ""
	var awake := astate == "fight" or astate == "won" or astate == "intro"
	var rings := _kids("Rings")
	for i in rings.size():
		rings[i].rotation.y += delta * (0.05 + 0.08 * i) * (1.0 if i % 2 == 0 else -1.0) * (3.0 if awake else 1.0)
	for c in _kids("Channels"):
		c.visible = awake or fmod(_t, 4.0) < 2.0
	# Азрак поднимается из платформы во время облёта камеры (до своего пробуждения)
	if _boss != null and astate == "intro" and String(_boss.get("state")) == "sleep":
		var k := clampf(float(_arena.get("_t")) / (float(_arena.get("intro_time")) * 0.45), 0.0, 1.0)
		_boss.global_position = _boss_home - Vector3(0, 7.0 * (1.0 - k * k * (3.0 - 2.0 * k)), 0)
	elif _boss != null and astate == "wait" and String(_boss.get("state")) == "sleep" and bool(_arena.get("_seen_intro")):
		_boss.global_position = _boss_home
	# вторая фаза
	if _boss != null and _phase == 1 and astate == "fight" and float(_boss.get("hp")) < float(_boss.get("max_hp")) * 0.5:
		_phase = 2
	if _phase == 2:
		for l in _kids("PhaseLights"):
			var base: Color = _base_cols[l]
			(l as Light3D).light_color = base.lerp(Color(1.0, 0.25, 0.45), 0.6 + 0.2 * sin(_t * 3.0))
	if astate == "wait" and _phase == 2:
		_phase = 1
		for l in _kids("PhaseLights"):
			(l as Light3D).light_color = _base_cols[l]


func _on_won() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.call("set_flag", "final_boss_defeated", true)
		gs.call("notify", "Азрак повержен. Легенда рода AURELION восстановлена — в центре зала открылся путь назад.", 8.0)
	_exit(true)
	_phase = 1
	for l in _kids("PhaseLights"):
		(l as Light3D).light_color = _base_cols[l]

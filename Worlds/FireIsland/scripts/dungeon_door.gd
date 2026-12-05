extends StaticBody3D
## Каменная дверь или потайная стена данжа: open() плавно опускает её в пол и убирает коллизию,
## close() поднимает обратно (двери зала стражей и арены захлопываются во время боя).

signal opened

@export var drop := 7.5
@export var duration := 2.6
@export var is_open := false
## Подсказка, если подойти к закрытой двери (пусто — без подсказки).
@export var locked_hint := ""

var _t := -1.0
var _dir := 1.0
var _dur := 2.6
var _y0 := 0.0
var _x0 := 0.0
var _hint_cd := 0.0


func _ready() -> void:
	_y0 = position.y
	_x0 = position.x
	_dur = duration
	if is_open:
		_finish()
	set_process(true)


func open() -> void:
	if is_open and _t < 0.0:
		return
	if _t >= 0.0:
		_t = _t / _dur * duration
	else:
		_t = 0.0
	_dir = 1.0
	_dur = duration
	visible = true


func close(fast: float = 0.7) -> void:
	if not is_open and _t < 0.0:
		return
	_dir = -1.0
	visible = true
	_set_shapes(true)
	is_open = false
	var d := maxf(0.3, fast)
	_t = d if _t < 0.0 else _t / _dur * d
	_dur = d
	_dir = -1.0


func _process(delta: float) -> void:
	_hint_cd = maxf(0.0, _hint_cd - delta)
	if locked_hint != "" and not is_open and _t < 0.0 and _hint_cd <= 0.0:
		var dg := get_tree().get_first_node_in_group("volcano_dungeon")
		var pl: Node3D = dg.call("player") if dg != null else null
		if pl != null and pl.global_position.distance_to(global_position + Vector3(0, 1.0, 0)) < 3.6:
			dg.call("toast", locked_hint, 2.5)
			_hint_cd = 4.0
	if _t < 0.0:
		return
	_t += delta * _dir
	var k := clampf(_t / _dur, 0.0, 1.0)
	position.y = _y0 - drop * k * k * (3.0 - 2.0 * k)
	position.x = _x0 + sin(_t * 47.0) * 0.03 * (1.0 - k) * k
	if _dir > 0.0 and k >= 1.0:
		_finish()
	elif _dir < 0.0 and k <= 0.0:
		_t = -1.0
		position.y = _y0
		position.x = _x0


func _set_shapes(on: bool) -> void:
	for c in get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", not on)


func _finish() -> void:
	is_open = true
	_t = -1.0
	position.y = _y0 - drop
	visible = false
	_set_shapes(false)
	opened.emit()

extends Node3D
## Головоломка данжа. Дочерние узлы с dungeon_interact.gd — её части, дочерние двери (dungeon_door.gd) открываются при решении.
## sequence — рычаги/плиты нужно задействовать по порядку их number (1, 2, 3…); ошибка сбрасывает всё;
## match — повернуть рунные колонны так, чтобы знаки совпали с подсказкой (target);
## all — включить все части в любом порядке;
## secret — нажать на камень, открывающий потайную стену;
## beam — решается, когда луч света (dungeon_beam.gd) попал в кристалл-приёмник.
## Часть с именем "Reset…" возвращает головоломку в начальное состояние.
## После решения: дочерний узел OnSolved становится видимым (свечение, энергия в стенах), пол дрожит (shake),
## головоломка с feeds передаёт энергию механизму (dungeon_mechanism.gd).

signal solved_now

@export_enum("sequence", "match", "all", "secret", "beam") var mode := "sequence"
@export var target := PackedInt32Array()
@export var solved_text := "Где-то открылась дверь."
@export var solved := false
@export var shake := 0.0
@export var feeds: NodePath
@export var door_time := 0.0

var _parts: Array = []
var _start: Array = []
var _next := 1
var _reset_t := -1.0


func _ready() -> void:
	for c in get_children():
		if c.has_signal("used"):
			c.connect("used", _on_used.bind(c))
			if not String(c.name).begins_with("Reset"):
				_parts.append(c)
	_parts.sort_custom(func(a: Node, b: Node) -> bool: return String(a.name) < String(b.name))
	for p in _parts:
		_start.append(int(p.get("value")))
	var fx := get_node_or_null("OnSolved") as Node3D
	if fx != null:
		fx.visible = solved


func _toast(t: String) -> void:
	var d := get_tree().get_first_node_in_group("volcano_dungeon")
	if d != null:
		d.call("toast", t)


func reset() -> void:
	if solved:
		return
	_next = 1
	for i in _parts.size():
		var p: Node = _parts[i]
		p.call("set_on", false)
		p.set("locked", false)
		p.set("value", _start[i])


func _on_used(_who: Node3D, part: Node) -> void:
	if solved:
		return
	if String(part.name).begins_with("Reset"):
		reset()
		part.call("set_on", false)
		_toast("Механизм щёлкнул — всё вернулось в начальное положение.")
		return
	match mode:
		"sequence":
			if not part.get("on"):
				part.call("set_on", true)
				return
			var n := int(part.get("number"))
			if n == _next:
				_next += 1
				part.set("locked", true)
				if _next > _parts.size():
					_solve()
				else:
					_toast("Знак %d засветился. Камень под ногами дрогнул." % n)
			else:
				_toast("Неверный порядок! Плиты возвращаются назад…")
				for p in _parts:
					p.set("locked", true)
				_reset_t = 1.2
		"match":
			var ok := true
			for i in _parts.size():
				if i >= target.size() or int(_parts[i].get("value")) != target[i]:
					ok = false
			if ok:
				_solve()
		"all":
			var count := 0
			for p in _parts:
				if p.get("on"):
					count += 1
					p.set("locked", true)
			if count >= _parts.size():
				_solve()
			elif _parts.size() > 1:
				_toast("Механизм заработал: %d из %d." % [count, _parts.size()])
		"secret":
			_solve()


## Вызывает луч света, когда он попал в приёмник.
func beam_hit() -> void:
	if mode == "beam" and not solved:
		_solve()


func _process(delta: float) -> void:
	if _reset_t < 0.0:
		return
	_reset_t -= delta
	if _reset_t < 0.0:
		_next = 1
		for p in _parts:
			p.call("set_on", false)
			p.set("locked", false)


func _solve() -> void:
	solved = true
	for p in _parts:
		p.set("locked", true)
	for c in get_children():
		if c.has_method("open"):
			if door_time > 0.0:
				c.set("duration", door_time)
			c.call("open")
		elif String(c.name).begins_with("Reset"):
			c.set("locked", true)
	var fx := get_node_or_null("OnSolved") as Node3D
	if fx != null:
		fx.visible = true
	var d := get_tree().get_first_node_in_group("volcano_dungeon")
	if d != null and shake > 0.0:
		d.call("shake", shake, 2.5)
	_toast(solved_text)
	if not feeds.is_empty():
		var m := get_node_or_null(feeds)
		if m != null:
			m.call("power", String(name))
	solved_now.emit()

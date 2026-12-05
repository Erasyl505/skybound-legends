extends Node3D
## Аукционный дом пиратского торговца. Готов к размещению на локации:
## у здания есть коллизия (узел Collision), фонари светятся, пламя слегка мерцает.

@export var lanterns_on := true:
	set(value):
		lanterns_on = value
		_apply_lanterns()
@export var flicker := true
@export_range(0.0, 0.5) var flicker_strength := 0.12

var _lights: Array[OmniLight3D] = []
var _base: Array[float] = []
var _t := 0.0


func _ready() -> void:
	for n in find_children("*", "OmniLight3D", true, false):
		var l := n as OmniLight3D
		_lights.append(l)
		_base.append(l.light_energy)
	_t = randf() * 10.0
	_apply_lanterns()


func _process(delta: float) -> void:
	if not flicker or not lanterns_on:
		return
	_t += delta
	for i in _lights.size():
		var k := 1.0 + flicker_strength * (0.6 * sin(_t * 7.0 + i * 1.9) + 0.4 * sin(_t * 13.0 + i * 4.1))
		_lights[i].light_energy = _base[i] * k


func _apply_lanterns() -> void:
	for l in _lights:
		l.visible = lanterns_on

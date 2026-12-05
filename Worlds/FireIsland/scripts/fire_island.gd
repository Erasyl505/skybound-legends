extends Node3D
## Огненный остров (корень сцены): мерцание огней и пепел с искрами вокруг текущей камеры.

@export var flicker_enabled := true
@export var ambient_fx_follow_camera := true
@export var floating_rocks_bob := true

var _lights: Array[OmniLight3D] = []
var _base := PackedFloat32Array()
var _amp := PackedFloat32Array()
var _phase := PackedFloat32Array()
var _rocks: Array[Node3D] = []
var _rock_y := PackedFloat32Array()
var _t := 0.0
@onready var _ambient: Node3D = get_node_or_null("AmbientFX")


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for n in find_children("*", "OmniLight3D", true, false):
		var l := n as OmniLight3D
		if not l.is_in_group("fire_lights"):
			continue
		_lights.append(l)
		_base.append(l.light_energy)
		_amp.append(float(l.get_meta("flick", 0.15)))
		_phase.append(rng.randf() * TAU)
	for n in get_tree().get_nodes_in_group("floating_rocks"):
		if is_ancestor_of(n):
			_rocks.append(n as Node3D)
			_rock_y.append((n as Node3D).position.y)


func _process(delta: float) -> void:
	_t += delta
	if flicker_enabled:
		for i in _lights.size():
			var p := _phase[i]
			var f := 0.6 * sin(_t * 7.1 + p) + 0.3 * sin(_t * 13.7 + p * 2.3) + 0.1 * sin(_t * 23.0 + p * 4.1)
			_lights[i].light_energy = _base[i] * (1.0 + _amp[i] * f)
	if floating_rocks_bob:
		for i in _rocks.size():
			var r := _rocks[i]
			r.position.y = _rock_y[i] + sin(_t * 0.25 + i * 1.7) * float(r.get_meta("bob", 1.0)) * 1.5
	if ambient_fx_follow_camera and _ambient != null:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			_ambient.global_position = cam.global_position

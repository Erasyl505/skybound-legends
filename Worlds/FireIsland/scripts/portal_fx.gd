extends Node3D
## Портал в центре деревни: вращение рунных камней, пульсация света и сигнал входа.
## Подключите сигнал player_entered, чтобы, например, сменить уровень.

signal player_entered(body: Node3D)

@export var spin_speed := 0.25
@export var pulse_speed := 2.0

var _t := 0.0
var _base := 8.0
@onready var _orbit: Node3D = get_node_or_null("Orbit")
@onready var _light: OmniLight3D = get_node_or_null("PortalLight")
@onready var _area: Area3D = get_node_or_null("PortalTrigger")


func _ready() -> void:
	if _light != null:
		_base = _light.light_energy
	if _area != null:
		_area.body_entered.connect(func(b: Node3D) -> void: player_entered.emit(b))


func _process(delta: float) -> void:
	_t += delta
	if _orbit != null:
		_orbit.rotate_y(spin_speed * delta)
	if _light != null:
		_light.light_energy = _base * (0.85 + 0.15 * sin(_t * pulse_speed))

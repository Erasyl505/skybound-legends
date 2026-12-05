extends Node3D
## Просмотр домов деревни: ЛКМ + мышь — облёт, колесо — приближение,
## 1 / 2 / 3 — к дому, 0 — все дома, R — автоповорот, N — день / вечер.

@export var auto_rotate := true

var target := Vector3(0, 2.5, 0)
var distance := 24.0
var _yaw := 0.35
var _pitch := -0.25
var _dragging := false
var _evening := false

@onready var _cam: Camera3D = $Camera3D
@onready var _sun: DirectionalLight3D = $Sun
@onready var _env: WorldEnvironment = $WorldEnvironment


func _process(delta: float) -> void:
	if auto_rotate and not _dragging:
		_yaw += delta * 0.12
	var dir := Vector3(sin(_yaw) * cos(_pitch), -sin(_pitch), cos(_yaw) * cos(_pitch))
	_cam.position = target + dir * distance
	_cam.look_at(target, Vector3.UP)


func _focus(house: String, dist: float) -> void:
	var n := get_node_or_null(house) as Node3D
	target = (n.position if n else Vector3.ZERO) + Vector3(0, 2.5, 0)
	distance = dist


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			distance = maxf(3.0, distance * 0.9)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			distance = minf(50.0, distance * 1.1)
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_yaw -= mm.relative.x * 0.006
		_pitch = clampf(_pitch - mm.relative.y * 0.006, -1.3, 0.3)
	elif event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_1:
				_focus("VillageHouse_Cottage", 11.0)
			KEY_2:
				_focus("VillageHouse_TwoStory", 12.0)
			KEY_3:
				_focus("VillageHouse_Fisher", 10.0)
			KEY_0:
				target = Vector3(0, 2.5, 0)
				distance = 24.0
			KEY_R:
				auto_rotate = not auto_rotate
			KEY_N:
				_set_evening(not _evening)


func _set_evening(on: bool) -> void:
	_evening = on
	_sun.light_energy = 0.25 if on else 1.4
	_sun.light_color = Color("9fb3ff") if on else Color("ffe6c4")
	_env.environment.background_energy_multiplier = 0.25 if on else 1.0
	_env.environment.ambient_light_energy = 0.25 if on else 0.8

extends Node3D
## Просмотр аукционного дома: ЛКМ + мышь — облёт, колесо — приближение,
## 1 — снаружи, 2 — внутри, R — автоповорот, N — день / вечер.

@export var target := Vector3(0, 3.0, 0)
@export var distance := 19.0
@export var auto_rotate := true

var _yaw := 0.45
var _pitch := -0.22
var _dragging := false
var _evening := false

@onready var _cam: Camera3D = $Camera3D
@onready var _sun: DirectionalLight3D = $Sun
@onready var _env: WorldEnvironment = $WorldEnvironment


func _ready() -> void:
	_update_camera()


func _process(delta: float) -> void:
	if auto_rotate and not _dragging:
		_yaw += delta * 0.15
	_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			distance = maxf(2.0, distance * 0.9)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			distance = minf(40.0, distance * 1.1)
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_yaw -= mm.relative.x * 0.006
		_pitch = clampf(_pitch - mm.relative.y * 0.006, -1.3, 0.35)
	elif event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_1:
				target = Vector3(0, 3.0, 0)
				distance = 19.0
				_pitch = -0.22
			KEY_2:
				target = Vector3(0, 1.6, -0.6)
				distance = 3.2
				_pitch = -0.12
				_yaw = 0.0
				auto_rotate = false
			KEY_R:
				auto_rotate = not auto_rotate
			KEY_N:
				_set_evening(not _evening)


func _update_camera() -> void:
	var dir := Vector3(sin(_yaw) * cos(_pitch), -sin(_pitch), cos(_yaw) * cos(_pitch))
	_cam.position = target + dir * distance
	_cam.look_at(target, Vector3.UP)


func _set_evening(on: bool) -> void:
	_evening = on
	_sun.light_energy = 0.25 if on else 1.4
	_sun.light_color = Color("9fb3ff") if on else Color("ffe6c4")
	_env.environment.background_energy_multiplier = 0.25 if on else 1.0
	_env.environment.ambient_light_energy = 0.25 if on else 0.8

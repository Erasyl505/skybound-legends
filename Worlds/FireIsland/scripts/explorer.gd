extends CharacterBody3D
## Простой персонаж для прогулки по острову.
## WASD — ходьба, Shift — бег, Space — прыжок, F — полёт (Space/Ctrl — вверх/вниз),
## Esc — освободить мышь, клик — снова захватить.

@export var walk_speed := 5.0
@export var run_speed := 9.0
@export var fly_speed := 25.0
@export var jump_velocity := 6.5
@export var gravity := 20.0
@export var mouse_sensitivity := 0.0025

var flying := false
var _spawn := Vector3.ZERO
@onready var _head: Node3D = $Head


func _ready() -> void:
	_spawn = global_position
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	($Head/Camera3D as Camera3D).make_current()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := e as InputEventMouseMotion
		rotate_y(-mm.relative.x * mouse_sensitivity)
		_head.rotation.x = clampf(_head.rotation.x - mm.relative.y * mouse_sensitivity, -1.45, 1.45)
	elif e is InputEventKey and e.pressed and not e.echo:
		var k := (e as InputEventKey).physical_keycode
		if k == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif k == KEY_F:
			flying = not flying
			velocity = Vector3.ZERO
	elif e is InputEventMouseButton and e.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	var ix := float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	var iz := float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	var fast := Input.is_physical_key_pressed(KEY_SHIFT)
	if flying:
		var dir := _head.global_transform.basis * Vector3(ix, 0, iz)
		dir.y += float(Input.is_physical_key_pressed(KEY_SPACE)) - float(Input.is_physical_key_pressed(KEY_CTRL))
		velocity = dir.normalized() * fly_speed * (3.0 if fast else 1.0) if dir.length() > 0.01 else Vector3.ZERO
		move_and_slide()
		return
	var wish := transform.basis * Vector3(ix, 0, iz)
	if wish.length() > 1.0:
		wish = wish.normalized()
	var speed := run_speed if fast else walk_speed
	velocity.x = wish.x * speed
	velocity.z = wish.z * speed
	if is_on_floor():
		if Input.is_physical_key_pressed(KEY_SPACE):
			velocity.y = jump_velocity
	else:
		velocity.y -= gravity * delta
	move_and_slide()
	if global_position.y < -200.0:
		global_position = _spawn
		velocity = Vector3.ZERO

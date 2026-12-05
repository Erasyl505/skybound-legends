extends CharacterBody3D
## Игрок от первого лица. WASD — ходьба, Shift — бег, Space — прыжок, E — действие, ЛКМ — удар мечом,
## Tab — артефакты, F5 — сохранить, Esc — освободить мышь (клик — снова захватить).
## При входе в сцену встаёт на точку GameState.spawn_point (если такая есть в сцене).

@export var walk_speed := 5.5
@export var run_speed := 10.0
@export var jump_velocity := 6.5
@export var gravity := 20.0
@export var mouse_sensitivity := 0.0025

var _spawn := Vector3.ZERO
@onready var _head: Node3D = $Head


func _ready() -> void:
	add_to_group("player")
	var gs := get_node_or_null("/root/GameState")
	if gs != null and String(gs.get("spawn_point")) != "":
		var sp := get_tree().current_scene.find_child(String(gs.get("spawn_point")), true, false) as Node3D
		if sp != null:
			global_position = sp.global_position + Vector3(0, 0.1, 0)
			rotation.y = sp.global_rotation.y
		gs.set("spawn_point", "")
	_spawn = global_position
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	($Head/Camera3D as Camera3D).make_current()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := e as InputEventMouseMotion
		rotate_y(-mm.relative.x * mouse_sensitivity)
		_head.rotation.x = clampf(_head.rotation.x - mm.relative.y * mouse_sensitivity, -1.45, 1.45)
	elif e is InputEventKey and e.pressed and not e.echo:
		if (e as InputEventKey).physical_keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif e is InputEventMouseButton and e.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	var ix := float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	var iz := float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	var wish := transform.basis * Vector3(ix, 0, iz)
	if wish.length() > 1.0:
		wish = wish.normalized()
	var speed := run_speed if Input.is_physical_key_pressed(KEY_SHIFT) else walk_speed
	velocity.x = wish.x * speed
	velocity.z = wish.z * speed
	if is_on_floor():
		if Input.is_physical_key_pressed(KEY_SPACE):
			velocity.y = jump_velocity
	else:
		velocity.y -= gravity * delta
	move_and_slide()
	if global_position.y < -150.0:
		global_position = _spawn
		velocity = Vector3.ZERO

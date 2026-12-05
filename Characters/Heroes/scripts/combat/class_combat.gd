extends Node
## Базовый боевой компонент класса. Игрок (hero_player.gd) вызывает эти методы,
## конкретные классы (мечник, паладин, лучник) переопределяют нужные.

const HeroFx := preload("res://Characters/Heroes/scripts/hero_fx.gd")

var p: CharacterBody3D
## Нажата ли ЛКМ сейчас (для удержания).
var held := false
var _held_t := 0.0
var _buffer := false


func setup(player: CharacterBody3D) -> void:
	p = player


## ЛКМ нажата / отпущена.
func primary(pressed: bool) -> void:
	held = pressed
	if pressed:
		_held_t = 0.0


## ПКМ нажата / отпущена.
func secondary(_pressed: bool) -> void:
	pass


## Q.
func special() -> void:
	pass


## F.
func ability() -> void:
	pass


func update(dt: float) -> void:
	if held:
		_held_t += dt


## Повернуться лицом к камере и двигаться приставным шагом (прицел, щит, стойка).
func strafing() -> bool:
	return false


## Доля скорости ходьбы в режиме strafing.
func move_factor() -> float:
	return 0.6


## Смещение разворота относительно камеры (радианы).
func yaw_offset() -> float:
	return 0.0


## "", "aim" или "guard" — режим камеры.
func camera_mode() -> String:
	return ""


## Держит ли защиту (замедляет восстановление выносливости).
func guarding() -> bool:
	return false


func can_dodge() -> bool:
	return true


## Прервать текущие боевые режимы (уклон, оглушение, смерть).
func cancel() -> void:
	held = false
	_buffer = false


## Обработка входящего урона: {"blocked": bool, "factor": множитель урона, "broken": bool}.
func guard(_amount: float, _from: Node, _heavy: bool) -> Dictionary:
	return {}


## Приземление: true — класс сам обработал (например, удар в прыжке).
func on_land(_impact: float) -> bool:
	return false


## Информация для интерфейса.
func hud() -> Dictionary:
	return {}


## Удар идёт спереди? (по горизонтали, в пределах угла half_deg от взгляда героя).
func is_front(from: Node, half_deg: float) -> bool:
	if not (from is Node3D):
		return true
	var d: Vector3 = (from as Node3D).global_position - p.global_position
	d.y = 0
	if d.length() < 0.01:
		return true
	return p.forward().dot(d.normalized()) >= cos(deg_to_rad(half_deg))


## Высота героя над землёй (для атак в воздухе).
func height_above_ground() -> float:
	var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP * 0.1, p.global_position + Vector3.DOWN * 50.0)
	q.exclude = [p.get_rid()]
	var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
	return 50.0 if hit.is_empty() else p.global_position.y - float(hit["position"].y)

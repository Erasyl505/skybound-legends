extends Node3D
## Зона появления врагов. Сами враги здесь не создаются — только данные и точки появления.
## Дочерние Marker3D — готовые точки на ровной земле.

@export var zone_name := ""
## Тип врага (например, "griffin"). Пусто — задайте в своей игре.
@export var enemy_type := ""
@export var radius := 60.0
@export var max_enemies := 8


## Все точки появления в мировых координатах.
func get_spawn_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for c in get_children():
		if c is Marker3D:
			out.append((c as Marker3D).global_position)
	return out


## Случайная точка появления (или центр зоны, если точек нет).
func random_point() -> Vector3:
	var pts := get_spawn_points()
	if pts.is_empty():
		return global_position
	return pts[randi() % pts.size()]

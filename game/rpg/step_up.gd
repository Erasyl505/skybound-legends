extends RefCounted
## Подъём на невысокие уступы (камни тропы, стыки настила, ступени) для CharacterBody3D.
## Вызывается после move_and_slide(): если тело упёрлось в стену, пробует «перешагнуть» —
## вверх на высоту шага, вперёд, вниз до опоры. Высокие стены не перешагиваются.


static func try(b: CharacterBody3D, want: Vector3, dt: float, height: float = 0.45) -> bool:
	var hv := Vector3(want.x, 0, want.z)
	if hv.length() < 0.4 or not b.is_on_wall():
		return false
	var got := Vector3(b.velocity.x, 0, b.velocity.z)
	if got.length() > hv.length() * 0.85:
		return false
	var motion := hv.normalized() * maxf(hv.length() * dt, 0.15)
	var from := b.global_transform
	var col := KinematicCollision3D.new()
	var up := Vector3(0, height, 0)
	if b.test_move(from, up, col):
		up = col.get_travel()
		if up.y < 0.1:
			return false
	var t1 := from.translated(up)
	if b.test_move(t1, motion):
		return false
	var t2 := t1.translated(motion)
	if not b.test_move(t2, Vector3(0, -(up.y + 0.1), 0), col):
		return false
	if col.get_normal().angle_to(Vector3.UP) > b.floor_max_angle:
		return false
	var drop := col.get_travel()
	if (up + drop).y < 0.02:
		return false
	b.global_position = t2.origin + drop
	b.velocity.x = want.x
	b.velocity.z = want.z
	return true

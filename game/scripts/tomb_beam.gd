extends "res://Worlds/FireIsland/scripts/dungeon_beam.gd"
## Луч гробницы: тот же луч-отражатель, но тонкий и холодный (бирюзовый), без слепящего белого свечения.


func _ready() -> void:
	super._ready()
	_mat.albedo_color = Color(0.45, 0.95, 1.0, 0.7)
	_mat.emission = Color(0.25, 0.85, 0.95)
	_mat.emission_energy_multiplier = 2.4
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_hit_fx.light_color = Color(0.35, 0.9, 1.0)
	_hit_fx.light_energy = 1.6


func _seg(i: int) -> MeshInstance3D:
	var s := super._seg(i)
	var bm := s.mesh as BoxMesh
	if bm != null and bm.size.x > 0.05:
		bm.size = Vector3(0.045, 0.045, 1.0)
	return s

extends Node3D
## Добыча на земле: монеты (подбираются сами), предметы (самоцветы — модели из набора Gems & Treasure,
## остальное — светящийся мешочек с цветом редкости). Подойти — подобрать автоматически; E — тоже работает.

const DB := preload("res://game/rpg/rpg_db.gd")
const FX := preload("res://game/rpg/fx.gd")
const GEM_DIR := "res://assets/gems/"

var item_id := ""
var amount := 1
var gold := 0
var _t := 0.0
var _model: Node3D
var _taken := false
var _vel := Vector3.ZERO
var _ground := 0.0
var _life := 180.0


static func drop(at: Node, pos: Vector3, id: String, n: int = 1, coins: int = 0) -> Node3D:
	var p := Node3D.new()
	p.set_script(load("res://game/rpg/pickup.gd"))
	p.set("item_id", id)
	p.set("amount", n)
	p.set("gold", coins)
	p.position = pos + Vector3(0, 0.8, 0)
	at.get_tree().current_scene.add_child(p)
	return p


func _ready() -> void:
	_vel = Vector3(randf_range(-2.5, 2.5), 4.5, randf_range(-2.5, 2.5))
	_model = Node3D.new()
	add_child(_model)
	var c := Color(1.0, 0.82, 0.3)
	var glb := ""
	if gold > 0 and item_id == "":
		glb = GEM_DIR + ("TREASURE_01_SmallGoldCoinPile.glb" if gold < 60 else "TREASURE_06_CoinBag.glb")
	else:
		var d := DB.item(item_id)
		c = DB.rarity_color(String(d.get("rarity", "common")))
		if d.has("gem"):
			glb = GEM_DIR + String(d["gem"]) + ".glb"
	var built := false
	if glb != "" and ResourceLoader.exists(glb):
		var inst := (load(glb) as PackedScene).instantiate() as Node3D
		_model.add_child(inst)
		inst.scale = Vector3.ONE * (0.55 if gold > 0 else 0.45)
		built = true
	if not built:
		var bag := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.22
		s.height = 0.4
		bag.mesh = s
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.55, 0.38, 0.2)
		m.roughness = 0.9
		bag.material_override = m
		_model.add_child(bag)
		var tie := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.07
		tm.outer_radius = 0.11
		tie.mesh = tm
		tie.position.y = 0.2
		tie.material_override = FX.mat(c)
		_model.add_child(tie)
	# луч редкости
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.02
	cm.bottom_radius = 0.12
	cm.height = 2.2
	beam.mesh = cm
	beam.position.y = 1.1
	beam.material_override = FX.mat(c, true, 0.35)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = 0.8
	l.omni_range = 2.5
	l.position.y = 0.5
	add_child(l)
	_ground = _ground_y(global_position)


func _ground_y(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.5, 0), p + Vector3(0, -40, 0))
	q.collision_mask = 1
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return float(r["position"].y) if not r.is_empty() else p.y - 0.8


func _process(dt: float) -> void:
	_t += dt
	_life -= dt
	if _life <= 0.0:
		queue_free()
		return
	if _vel != Vector3.ZERO:
		_vel.y -= 18.0 * dt
		global_position += _vel * dt
		if global_position.y <= _ground + 0.25 and _vel.y < 0.0:
			global_position.y = _ground + 0.25
			_vel = Vector3.ZERO
	_model.rotation.y += dt * 1.6
	_model.position.y = 0.15 + sin(_t * 2.5) * 0.08
	if _taken:
		return
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl == null or _t < 0.6:
		return
	var d := pl.global_position.distance_to(global_position)
	if d < 1.8 or (d < 3.0 and Input.is_action_just_pressed("interact")):
		_take(pl)
	elif d < 5.0 and gold > 0:
		global_position = global_position.move_toward(pl.global_position + Vector3(0, 0.5, 0), dt * 9.0)


func _take(pl: Node3D) -> void:
	var rpg := get_node_or_null("/root/RPG")
	if rpg == null:
		return
	if item_id != "":
		if not rpg.call("add_item", item_id, amount):
			_t = -2.0  # инвентарь полон — попробуем позже
			return
	if gold > 0:
		rpg.call("add_gold", gold)
	_taken = true
	var au := get_node_or_null("/root/Audio")
	if au != null:
		au.call("sfx", "coin" if item_id == "" else "pickup", null, -3.0)
	FX.burst(self, global_position + Vector3(0, 0.4, 0), Color(1, 0.85, 0.4), 10, 3.0, 0.4, 0.06)
	var tw := create_tween()
	tw.tween_property(self, "global_position", pl.global_position + Vector3(0, 1.2, 0), 0.18)
	tw.tween_callback(queue_free)

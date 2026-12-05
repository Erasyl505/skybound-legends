extends CharacterBody3D
## Моб открытого мира: уровень, здоровье, урон, опыт, добыча, анимации, ИИ.
## Состояния: idle (бродит у дома) → chase (заметил героя) → windup/strike (атака с замахом — её видно и
## можно уклониться) → recover; leash — далеко от дома: возвращается и восстанавливается; dead — добыча и исчезновение.
## Совместим с боем героев: группа "enemies", take_damage(amount, from, crit), stagger(push).

signal died(mob: Node)

const DB := preload("res://game/rpg/rpg_db.gd")
const FX := preload("res://game/rpg/fx.gd")
const StepUp := preload("res://game/rpg/step_up.gd")
const Model := preload("res://game/rpg/mob_model.gd")
const Pickup := preload("res://game/rpg/pickup.gd")
const Projectile := preload("res://game/rpg/projectile.gd")

var mob_id := "wolf"
var level := 1
var data := {}
var title := ""
var max_hp := 50.0
var hp := 50.0
var damage := 8.0
var speed := 4.0
var aggro := 14.0
var reach := 2.0
var ranged := ""
var flying := false
var home := Vector3.ZERO
var wander_r := 10.0
var state := "idle"
var model: Node3D
var is_boss := false

var _t := 0.0
var _cd := 0.0
var _target := Vector3.ZERO
var _wait := 1.0
var _slow := 0.0
var _slow_t := 0.0
var _hit_done := false
var _tele: Node3D
var _bar: MeshInstance3D
var _bar_bg: MeshInstance3D
var _label: Label3D
var _push := Vector3.ZERO
var _last_hit := 0.0
var _charge_dir := Vector3.ZERO
var _special_cd := 3.0
var _snd_t := 0.0


func setup(id: String, lvl: int, at: Vector3) -> void:
	mob_id = id
	data = DB.MOBS[id]
	level = lvl
	title = String(data["name"])
	max_hp = DB.mob_hp(level, float(data["hp"]))
	hp = max_hp
	damage = DB.mob_dmg(level, float(data["dmg"]))
	speed = float(data["speed"])
	aggro = float(data["aggro"])
	reach = float(data["reach"])
	ranged = String(data.get("ranged", ""))
	flying = bool(data.get("flying", false))
	home = at
	position = at


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("mobs")
	collision_layer = 1
	collision_mask = 1
	floor_snap_length = 0.6
	floor_max_angle = deg_to_rad(55.0)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	model = Node3D.new()
	model.set_script(Model)
	add_child(model)
	model.call("setup", String(data["model"]), data["color"], data.get("glow", Color(0, 0, 0, 0)), float(data.get("scale", 1.0)))
	model.call("fit")
	var h: float = float(model.get("height"))
	cap.radius = clampf(h * 0.3, 0.35, 0.9)
	cap.height = maxf(h, cap.radius * 2.0)
	cs.shape = cap
	cs.position.y = h * 0.5 + (1.2 if flying else 0.0)
	add_child(cs)
	_build_bar(h + (1.3 if flying else 0.25))
	_wait = randf_range(0.5, 3.0)
	_target = home


func _build_bar(y: float) -> void:
	_label = Label3D.new()
	_label.text = "Ур. %d  %s" % [level, title]
	_label.font_size = 40
	_label.outline_size = 8
	_label.pixel_size = 0.005
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position.y = y + 0.28
	_label.visible = false
	add_child(_label)
	for i in 2:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.2, 0.11)
		mi.mesh = q
		var m := FX.mat(Color(0.12, 0.05, 0.05) if i == 0 else Color(0.85, 0.15, 0.12), true, 0.9 if i == 0 else 1.0)
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.no_depth_test = true
		m.render_priority = i
		mi.material_override = m
		mi.position.y = y
		mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		if i == 0:
			_bar_bg = mi
		else:
			_bar = mi


func _level_color() -> Color:
	var rpg := get_node_or_null("/root/RPG")
	var pl := int(rpg.get("level")) if rpg != null else 1
	var d := level - pl
	if d >= 5:
		return Color(1.0, 0.25, 0.25)
	if d >= 2:
		return Color(1.0, 0.6, 0.2)
	if d >= -2:
		return Color(1.0, 0.95, 0.6)
	return Color(0.6, 0.9, 0.6)


func _player() -> CharacterBody3D:
	return get_tree().get_first_node_in_group("player") as CharacterBody3D


# ---------------------------------------------------------------- урон

func take_damage(amount: float, from: Node = null, crit: bool = false) -> void:
	if state == "dead":
		return
	hp -= amount
	_last_hit = 0.0
	model.call("play", "hit")
	FX.number(self, global_position + Vector3(0, float(model.get("height")) + 0.4, 0), str(int(round(amount))) + ("!" if crit else ""), Color(1, 0.35, 0.2) if crit else Color(1, 0.95, 0.75), 64 if crit else 48)
	_show_bar()
	if state in ["idle", "leash"]:
		_start("chase")
	# стая: соседи того же вида тоже нападают
	if data.get("pack", false):
		for m in get_tree().get_nodes_in_group("mobs"):
			if m != self and String(m.get("mob_id")) == mob_id and (m as Node3D).global_position.distance_to(global_position) < 14.0 and String(m.get("state")) == "idle":
				m.call("_start", "chase")
	if hp <= 0.0:
		_die(from)


func stagger(push: Vector3) -> void:
	if state == "dead":
		return
	_push = push * (0.4 if float(model.get("height")) > 2.0 else 1.0)
	if state in ["windup"]:
		_start("recover")


func apply_slow(k: float, sec: float) -> void:
	_slow = k
	_slow_t = sec


func _show_bar() -> void:
	_bar.visible = true
	_bar_bg.visible = true
	_label.visible = true
	_label.modulate = _level_color()
	var k := clampf(hp / max_hp, 0.0, 1.0)
	_bar.scale = Vector3(maxf(k, 0.001), 1, 1)
	_bar.position.x = 0.0


func _die(from: Node) -> void:
	state = "dead"
	_t = 0.0
	velocity = Vector3.ZERO
	if _tele != null and is_instance_valid(_tele):
		_tele.queue_free()
	model.call("play", "die")
	_bar.visible = false
	_bar_bg.visible = false
	_label.visible = false
	for c in get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", true)
	remove_from_group("enemies")
	var au := get_node_or_null("/root/Audio")
	if au != null:
		au.call("sfx", "mob_death" if mob_id.find("skel") < 0 else "bones", global_position, -2.0)
	var rpg := get_node_or_null("/root/RPG")
	var gain := {"xp": 0, "gold": 0}
	if rpg != null:
		gain = rpg.call("on_kill", mob_id, level)
	FX.number(self, global_position + Vector3(0, float(model.get("height")) + 0.9, 0), "+%d опыта" % int(gain["xp"]), Color(0.75, 0.6, 1.0), 40)
	# добыча
	var pos := global_position
	for l: Array in data.get("loot", []):
		if randf() < float(l[1]):
			Pickup.drop(self, pos, String(l[0]), randi_range(int(l[2]), int(l[3])))
	if randf() < 0.25:
		Pickup.drop(self, pos, "", 0, maxi(1, int(gain["gold"]) / 2 + randi_range(1, 4)))
	if randf() < 0.06:
		Pickup.drop(self, pos, "p_hp_s" if level < 10 else ("p_hp_m" if level < 18 else "p_hp_l"), 1)
	died.emit(self)


# ---------------------------------------------------------------- ИИ

func _start(s: String) -> void:
	state = s
	_t = 0.0


func _physics_process(dt: float) -> void:
	_t += dt
	_cd = maxf(0.0, _cd - dt)
	_special_cd = maxf(0.0, _special_cd - dt)
	_last_hit += dt
	_snd_t -= dt
	if _slow_t > 0.0:
		_slow_t -= dt
		if _slow_t <= 0.0:
			_slow = 0.0
	if state == "dead":
		if _t > 2.2:
			global_position.y -= dt * 0.8
		if _t > 4.0:
			queue_free()
		return
	if _bar.visible and _last_hit > 8.0 and state == "idle":
		_bar.visible = false
		_bar_bg.visible = false
		_label.visible = false
	var pl := _player()
	var to := Vector3.ZERO
	var dist := 1e9
	var pl_ok := pl != null and pl.is_visible_in_tree() and String(pl.get("state")) != "dead" and not bool(pl.get("frozen") if "frozen" in pl else false)
	if pl_ok:
		to = pl.global_position - global_position
		dist = Vector2(to.x, to.z).length()
	var spd := speed * (1.0 - _slow)
	var hv := Vector3.ZERO
	var home_d := Vector2(global_position.x - home.x, global_position.z - home.z).length()
	match state:
		"idle":
			if pl_ok and dist < aggro and absf(to.y) < 8.0:
				_start("chase")
				if _snd_t <= 0.0:
					_snd_t = 4.0
					var au := get_node_or_null("/root/Audio")
					if au != null:
						au.call("sfx", String(data.get("sfx", "growl")), global_position, -4.0)
			else:
				var d := _target - global_position
				d.y = 0
				if _wait > 0.0:
					_wait -= dt
					if _wait <= 0.0:
						var a := randf() * TAU
						_target = home + Vector3(cos(a), 0, sin(a)) * randf_range(2.0, wander_r)
				elif d.length() < 0.8:
					_wait = randf_range(2.0, 6.0)
				else:
					hv = d.normalized() * spd * 0.35
					_face(d, dt, 5.0)
		"chase":
			if not pl_ok or home_d > 55.0 or dist > aggro * 2.8:
				_start("leash")
			elif ranged != "" and dist < reach and dist > 3.0 and _cd <= 0.0:
				_start("windup")
			elif ranged == "" and dist < reach + 0.4 and _cd <= 0.0:
				_start("windup")
			elif data.get("charge", false) and _special_cd <= 0.0 and dist > 6.0 and dist < 16.0:
				_start("charge_wind")
			elif ranged != "" and dist < 5.0:
				hv = -Vector3(to.x, 0, to.z).normalized() * spd * 0.7  # держит дистанцию
				_face(to, dt, 8.0)
			elif ranged != "" and dist < reach * 0.8:
				_face(to, dt, 8.0)
			else:
				hv = Vector3(to.x, 0, to.z).normalized() * spd
				_face(to, dt, 8.0)
		"windup":
			_face(to, dt, 10.0)
			var wl := 0.55 if ranged == "" else 0.7
			if _t == dt or _t < dt * 1.5:
				model.call("play", "attack", wl + 0.35)
				if ranged == "" and float(model.get("height")) > 1.8:
					_tele = FX.telegraph(self, global_position + _fwd() * reach * 0.6, reach * 0.75, wl, Color(1.0, 0.3, 0.1))
			if _t > wl:
				_strike(pl, to, dist)
				_start("recover")
		"charge_wind":
			_face(to, dt, 10.0)
			if _t < dt * 1.5:
				model.call("play", "attack", 0.9)
			if _t > 0.6:
				_charge_dir = Vector3(to.x, 0, to.z).normalized()
				_hit_done = false
				_start("charge")
		"charge":
			hv = _charge_dir * spd * 3.0
			_face(_charge_dir, dt, 20.0)
			if pl_ok and not _hit_done and dist < 2.2:
				_hit_done = true
				_hurt(pl, damage * 1.3, true)
			if _t > 1.0 or (is_on_wall() and _t > 0.2):
				_special_cd = 6.0
				_start("recover")
		"recover":
			if _t > (0.55 if ranged == "" else 0.4):
				_cd = randf_range(1.0, 1.6)
				_start("chase")
		"leash":
			var d := home - global_position
			d.y = 0
			hv = d.normalized() * spd * 1.3
			_face(d, dt, 8.0)
			hp = minf(max_hp, hp + max_hp * 0.4 * dt)
			if _bar.visible:
				_show_bar()
			if d.length() < 2.0:
				hp = max_hp
				_start("idle")
	# движение
	velocity.x = hv.x + _push.x
	velocity.z = hv.z + _push.z
	_push = _push.move_toward(Vector3.ZERO, 14.0 * dt)
	if flying:
		var gy := _ground_y()
		var want_y := gy + 0.2
		velocity.y = (want_y - global_position.y) * 3.0
	elif not is_on_floor():
		velocity.y -= 22.0 * dt
	else:
		velocity.y = -0.5
	var pre_v := velocity
	var was_floor := is_on_floor()
	move_and_slide()
	if was_floor and not flying:
		StepUp.try(self, pre_v, dt, 0.5)
	model.set("speed", Vector2(velocity.x, velocity.z).length())
	if global_position.y < home.y - 60.0:
		global_position = home + Vector3(0, 1, 0)
		velocity = Vector3.ZERO


func _ground_y() -> float:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 3, 0), global_position + Vector3(0, -30, 0))
	q.collision_mask = 1
	q.exclude = [get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return float(r["position"].y) if not r.is_empty() else global_position.y


func _fwd() -> Vector3:
	return Vector3(sin(rotation.y), 0, cos(rotation.y))


func _face(dir: Vector3, dt: float, rate: float) -> void:
	if Vector2(dir.x, dir.z).length() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1.0, rate * dt))


func _strike(pl: CharacterBody3D, to: Vector3, dist: float) -> void:
	if pl == null:
		return
	var au := get_node_or_null("/root/Audio")
	if ranged != "":
		var c := Color(1, 0.5, 0.15) if ranged == "fire" else (Color(0.55, 0.85, 1.0) if ranged == "ice" else Color(0.9, 0.85, 0.7))
		var from := global_position + Vector3(0, float(model.get("height")) * 0.7 + (1.2 if flying else 0.0), 0) + _fwd() * 0.6
		var aim := pl.global_position + Vector3(0, 1.0, 0) + pl.velocity * 0.25
		Projectile.spawn(self, from, aim - from, {"speed": 24.0 if ranged == "arrow" else 16.0, "damage": damage, "color": c, "kind": "arrow" if ranged == "arrow" else "orb", "source": self, "radius": 0.8})
		if au != null:
			au.call("sfx", "arrow" if ranged == "arrow" else ("fire_cast" if ranged == "fire" else "ice_cast"), global_position, -5.0)
		return
	if au != null:
		au.call("sfx", "swing", global_position, -6.0)
	var f := _fwd()
	var flat := Vector3(to.x, 0, to.z)
	if dist < reach + 0.8 and (flat.length() < 0.5 or f.dot(flat.normalized()) > 0.3):
		_hurt(pl, damage, float(model.get("height")) > 2.0)


func _hurt(pl: CharacterBody3D, amount: float, heavy: bool) -> void:
	var dg := get_tree().get_first_node_in_group("volcano_dungeon")
	if dg != null and dg.has_method("damage_player"):
		dg.call("damage_player", amount, self)
	elif pl.has_method("take_damage"):
		pl.call("take_damage", amount, self, heavy)
	var au := get_node_or_null("/root/Audio")
	if au != null:
		au.call("sfx", "hit_flesh", pl.global_position, -4.0)

extends CharacterBody3D
## Босс SKYBOUND LEGENDS: Магмовый Голем, Магма-Лорд, Ледяной Титан, Азрак.
## Совместим с аренами подземелий (dungeon_arena.gd): сигнал died, activate(), reset_enemy(), is_dead(), state, hp, max_hp.
## Может работать и сам по себе (standalone): просыпается, когда герой подходит.
## Фазы по здоровью, телеграфируемые атаки: удар, сотрясение земли, рывок, залп снарядов, «дождь» из зон, призыв слуг.

signal died(enemy: Node)

const DB := preload("res://game/rpg/rpg_db.gd")
const FX := preload("res://game/rpg/fx.gd")
const Projectile := preload("res://game/rpg/projectile.gd")
const Mob := preload("res://game/rpg/mob.gd")

const CFG := {
	"magma_golem": {"model": "res://assets/bosses/magma_golem.glb", "height": 5.2, "speed": 3.2, "reach": 4.2,
		"color": Color(1.0, 0.45, 0.1), "proj": "fire", "adds": "magma_slime", "phases": [0.5],
		"attacks": ["strike", "strike", "slam", "charge", "hazard"], "intro": "golem_intro", "music": "boss", "sfx": "hit_stone"},
	"magma_lord": {"model": "res://assets/bosses/magma_lord.glb", "height": 5.0, "speed": 3.8, "reach": 3.8,
		"color": Color(1.0, 0.35, 0.05), "proj": "fire", "adds": "fire_imp", "phases": [0.6, 0.3],
		"attacks": ["strike", "volley", "slam", "hazard", "charge"], "intro": "lord_intro", "phase_voice": ["lord_phase2", ""], "music": "boss", "sfx": "fire_burst"},
	"frost_titan": {"model": "res://assets/bosses/frost_titan.glb", "height": 6.5, "speed": 3.6, "reach": 4.8,
		"color": Color(0.55, 0.85, 1.0), "proj": "ice", "adds": "ice_skeleton", "phases": [0.6, 0.3],
		"attacks": ["strike", "slam", "volley", "charge", "hazard"], "intro": "titan_intro", "phase_voice": ["titan_phase2", ""], "music": "boss", "sfx": "ice_shatter"},
	"stone_colossus": {"model": "res://assets/bosses/stone_golem.glb", "height": 6.2, "speed": 3.4, "reach": 4.6,
		"color": Color(0.3, 0.8, 1.0), "proj": "stone", "adds": "skel_warrior", "phases": [0.5],
		"attacks": ["strike", "strike", "slam", "charge", "volley"], "intro": "", "music": "boss", "sfx": "hit_stone"},
	"azrak": {"model": "res://assets/bosses/azrak.glb", "height": 3.4, "speed": 5.2, "reach": 3.4,
		"color": Color(0.65, 0.3, 1.0), "proj": "void", "adds": "shade", "phases": [0.66, 0.33],
		"attacks": ["strike", "strike", "volley", "hazard", "charge", "slam"], "intro": "", "phase_voice": ["az_phase2", "az_phase3"], "music": "final", "sfx": "magic_hit"},
}

var boss_id := "magma_golem"
var title := ""
var max_hp := 1000.0
var hp := 1000.0
var damage := 30.0
var speed := 3.5
var level := 10
var state := "sleep"
var phase := 0
var standalone := false
var wake_range := 26.0
var leash := 70.0
var cfg: Dictionary = {}

var model: Node3D
var _home := Transform3D.IDENTITY
var _t := 0.0
var _cd := 2.0
var _act := ""
var _act_t := 0.0
var _act_len := 0.0
var _hit_done := false
var _tele: Node3D
var _charge_dir := Vector3.ZERO
var _ap: AnimationPlayer
var _sk: Skeleton3D
var _rest := {}
var _clip := ""
var _flash := 0.0
var _mats: Array = []
var _adds: Array = []
var _pick := 0
var _invuln := 0.0
var _aura: CPUParticles3D
var _body_old: Node3D
var _hazard_pts: Array = []
var _dead_t := 0.0
var _last_hit_by: Node


func setup(id: String) -> void:
	boss_id = id
	cfg = CFG[id]
	var b: Dictionary = DB.BOSSES[id]
	title = String(b["name"])
	max_hp = float(b["hp"])
	hp = max_hp
	damage = float(b["dmg"])
	level = int(b["level"])
	speed = float(cfg["speed"])


func _ready() -> void:
	if cfg.is_empty():
		setup(boss_id)
	add_to_group("enemies")
	add_to_group("bosses")
	collision_layer = 1
	collision_mask = 1
	_home = global_transform
	_build_model()
	if not has_node("BossShape"):
		var cs := CollisionShape3D.new()
		cs.name = "BossShape"
		var cap := CapsuleShape3D.new()
		var h := float(cfg["height"])
		cap.radius = clampf(h * 0.22, 0.7, 1.6)
		cap.height = maxf(h * 0.8, cap.radius * 2.2)
		cs.shape = cap
		cs.position.y = cap.height * 0.5
		add_child(cs)
	# старые формы коллизии старого босса (если скрипт подменён) оставляем;
	# у Колосса Колизея прежняя капсула (r 2.2, h 8.5) больше новой модели — оставляем только форму по модели
	if boss_id == "stone_colossus":
		for c in get_children():
			if c is CollisionShape3D and c.name != "BossShape":
				(c as CollisionShape3D).disabled = true
	_set_visible_model(state != "sleep" or standalone or boss_id != "azrak")


## Скрыть меши прежней модели босса (узел Body) и поставить новую.
func _build_model() -> void:
	_body_old = get_node_or_null("Body") as Node3D
	var path := String(cfg["model"])
	if path == "":
		# запасной вариант без модели: прежнее тело Стража, перекрашенное в раскалённый базальт
		if _body_old != null:
			for mi in _body_old.find_children("*", "MeshInstance3D", true, false):
				var m := mi as MeshInstance3D
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color(0.16, 0.1, 0.09)
				mat.roughness = 0.75
				mat.emission_enabled = true
				mat.emission = Color(1.0, 0.32, 0.05)
				mat.emission_energy_multiplier = 0.9
				m.material_override = mat
				_mats.append(mat)
			model = _body_old
		_aura = FX.aura(self, Color(1.0, 0.45, 0.1), 1.8, 40, 3.5, 0.12)
		return
	if _body_old != null:
		_body_old.visible = false
	var ps := load(path) as PackedScene
	if ps == null:
		return
	var holder := Node3D.new()
	holder.name = "BossModel"
	add_child(holder)
	var inst := ps.instantiate() as Node3D
	holder.add_child(inst)
	model = holder
	# размер по высоте модели
	var aabb := AABB()
	var first := true
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var a := m.get_aabb()
		a = (inst.global_transform.affine_inverse() * m.global_transform) * a if m.is_inside_tree() else a
		aabb = a if first else aabb.merge(a)
		first = false
	var h := maxf(aabb.size.y, 0.1)
	var k := float(cfg["height"]) / h
	inst.scale = Vector3.ONE * k
	inst.position.y = -aabb.position.y * k
	inst.rotation.y = PI if boss_id != "magma_golem" else 0.0
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for s in m.mesh.get_surface_count():
			var src := m.get_active_material(s) as StandardMaterial3D
			if src == null:
				continue
			var mat := src.duplicate() as StandardMaterial3D
			if boss_id == "magma_lord" and not mat.emission_enabled:
				# лавовые трещины светятся сами
				mat.emission_enabled = true
				mat.emission = Color(1.0, 0.4, 0.08)
				mat.emission_energy_multiplier = 0.5
				if mat.albedo_texture != null:
					mat.emission_texture = mat.albedo_texture
					mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
					mat.emission_energy_multiplier = 0.9
			elif boss_id == "magma_golem":
				mat.emission_enabled = true
				mat.emission = Color(1.0, 0.38, 0.06)
				mat.emission_energy_multiplier = 0.6
				if mat.albedo_texture != null:
					mat.emission_texture = mat.albedo_texture
					mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
					mat.emission_energy_multiplier = 1.8
			elif boss_id == "stone_colossus":
				# мрачный камень и светящиеся рунические трещины/ядро
				var mn := String(src.resource_name).to_lower()
				if mn.contains("glow") or mn.contains("crystal"):
					mat.emission_enabled = true
					mat.emission = Color(0.3, 0.85, 1.0)
					mat.emission_energy_multiplier = 2.6 if mn.contains("glow") else 1.4
				else:
					mat.albedo_color = mat.albedo_color * Color(0.62, 0.64, 0.7)
					mat.roughness = maxf(mat.roughness, 0.85)
					mat.rim_enabled = true
					mat.rim = 0.35
					mat.rim_tint = 0.6
			elif boss_id == "azrak":
				mat.emission_enabled = true
				mat.emission = Color(0.35, 0.1, 0.6)
				mat.emission_energy_multiplier = 0.25
			m.set_surface_override_material(s, mat)
			_mats.append(mat)
	var aps := inst.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		_ap = aps[0]
		_ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for n in _ap.get_animation_list():
			if n in ["Idle", "Walk", "Run"]:
				_ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	var sks := inst.find_children("*", "Skeleton3D", true, false)
	if sks.size() > 0:
		_sk = sks[0]
		for i in _sk.get_bone_count():
			_rest[_sk.get_bone_name(i)] = i
	var c: Color = cfg["color"]
	_aura = FX.aura(self, c, float(cfg["height"]) * 0.3, 36, float(cfg["height"]) * 0.7, 0.1)
	var light := OmniLight3D.new()
	light.light_color = c
	light.light_energy = 2.0
	light.omni_range = 12.0
	light.position.y = float(cfg["height"]) * 0.6
	add_child(light)
	_play("Idle")


func _set_visible_model(v: bool) -> void:
	if model != null:
		model.visible = v
	if _aura != null:
		_aura.emitting = v


# ---------------------------------------------------------------- интерфейс арены

func activate() -> void:
	if state == "dead":
		return
	state = "wake"
	_t = 0.0
	_set_visible_model(true)
	_play("Roar")
	var w := get_node_or_null("/root/World")
	if w != null:
		w.call("boss_awake", self)


func reset_enemy() -> void:
	for a in _adds:
		if is_instance_valid(a):
			(a as Node).queue_free()
	_adds.clear()
	global_transform = _home
	hp = max_hp
	phase = 0
	speed = float(cfg["speed"])
	state = "sleep"
	_act = ""
	_clear_tele()
	velocity = Vector3.ZERO
	_hud("hide_boss")


func is_dead() -> bool:
	return state == "dead"


func _player() -> CharacterBody3D:
	return get_tree().get_first_node_in_group("player") as CharacterBody3D


func _hud(m: String, a: Variant = null, b: Variant = null) -> void:
	var h := get_tree().get_first_node_in_group("rpg_hud")
	if h == null:
		return
	if a == null:
		h.call(m)
	elif b == null:
		h.call(m, a)
	else:
		h.call(m, a, b)


func take_damage(amount: float, from: Node = null, crit: bool = false) -> void:
	if state == "dead" or state == "sleep" or state == "wake" or _invuln > 0.0:
		return
	if from != null:
		_last_hit_by = from
	hp = maxf(0.0, hp - amount)
	_flash = 0.15
	FX.number(self, global_position + Vector3(0, float(cfg["height"]) + 0.4, 0), str(int(round(amount))), Color(1, 0.35, 0.2) if crit else Color(1, 0.95, 0.8), 64 if crit else 50)
	_hud("boss_hp", hp, max_hp)
	var phases: Array = cfg["phases"]
	if phase < phases.size() and hp / max_hp <= float(phases[phase]) and hp > 0.0:
		_phase_up()
	if hp <= 0.0:
		_die()


func stagger(_push: Vector3) -> void:
	pass


func _phase_up() -> void:
	phase += 1
	speed *= 1.18
	_invuln = 2.2
	_act = ""
	_clear_tele()
	_play("Roar")
	var c: Color = cfg["color"]
	FX.ring(self, global_position + Vector3(0, 0.2, 0), 14.0, c, 0.9)
	FX.burst(self, global_position + Vector3(0, float(cfg["height"]) * 0.5, 0), c, 60, 10.0, 1.2, 0.2)
	_shake(0.8)
	var pv: Array = cfg.get("phase_voice", [])
	var au := get_node_or_null("/root/Audio")
	if phase - 1 < pv.size() and String(pv[phase - 1]) != "" and au != null:
		au.call("say", String(pv[phase - 1]), title)
	if au != null:
		au.call("sfx", "roar_big", global_position, 3.0)
	_hud("banner", "%s — фаза %d" % [title, phase + 1], ["Ярость растёт!", "Последний рубеж!", ""][mini(phase - 1, 2)])
	# призыв слуг
	_summon(2 + phase)


func _die() -> void:
	state = "dead"
	_dead_t = 0.0
	_act = ""
	_clear_tele()
	for a in _adds:
		if is_instance_valid(a) and a.has_method("take_damage"):
			a.call("take_damage", 99999.0, null, false)
	_adds.clear()
	for c in get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", true)
	_play("Die")
	_hud("hide_boss")
	var c: Color = cfg["color"]
	FX.burst(self, global_position + Vector3(0, float(cfg["height"]) * 0.5, 0), c, 90, 12.0, 1.6, 0.25)
	_shake(1.0)
	var au := get_node_or_null("/root/Audio")
	if au != null:
		au.call("sfx", "roar_big", global_position, 2.0, 0.7)
		if boss_id == "azrak":
			au.call("say", "az_defeat", title)
	var rpg := get_node_or_null("/root/RPG")
	if rpg != null:
		var b: Dictionary = DB.BOSSES[boss_id]
		rpg.call("add_xp", int(b["xp"]), title)
		rpg.call("add_gold", int(b["gold"]))
		var Pickup := load("res://game/rpg/pickup.gd")
		for l: Array in b["loot"]:
			if randf() <= maxf(float(l[1]), 0.0001) and float(l[1]) > 0.0:
				for i in randi_range(int(l[2]), int(l[3])):
					Pickup.call("drop", self, global_position + Vector3(randf_range(-2, 2), 1.0, randf_range(-2, 2)), String(l[0]), 1, 0)
	var w := get_node_or_null("/root/World")
	if w != null:
		w.call("boss_defeated", self)
	died.emit(self)


func _shake(a: float) -> void:
	var pl := _player()
	if pl != null and pl.has_method("shake"):
		pl.call("shake", a)


# ---------------------------------------------------------------- ИИ

func _physics_process(dt: float) -> void:
	_t += dt
	_cd = maxf(0.0, _cd - dt)
	_invuln = maxf(0.0, _invuln - dt)
	_flash = maxf(0.0, _flash - dt)
	_update_flash()
	var pl := _player()
	if state == "dead":
		_dead_t += dt
		if model != null and _ap == null:
			model.rotation.x = lerpf(model.rotation.x, -1.3, dt * 2.0)
			model.position.y = lerpf(model.position.y, -float(cfg["height"]) * 0.2, dt)
		if _dead_t > 6.0:
			visible = false
			set_physics_process(false)
		_animate(dt, 0.0)
		return
	if state == "sleep":
		# спящего босса арены держит сцена (Азрак поднимается из платформы) — без гравитации
		velocity = Vector3.ZERO
		if standalone:
			if pl != null and pl.global_position.distance_to(global_position) < wake_range:
				activate()
			if not is_on_floor():
				velocity.y = -6.0
			move_and_slide()
		_animate(dt, 0.0)
		return
	if not is_on_floor():
		velocity.y -= 22.0 * dt
	else:
		velocity.y = -0.5
	if state == "wake":
		velocity.x = 0
		velocity.z = 0
		if _t > 2.2:
			state = "fight"
			_cd = 1.2
			_hud("show_boss", title, level)
			_hud("boss_hp", hp, max_hp)
		move_and_slide()
		_animate(dt, 0.0)
		return
	if pl == null:
		return
	if String(pl.get("state")) == "dead":
		velocity.x = 0
		velocity.z = 0
		move_and_slide()
		_animate(dt, 0.0)
		if standalone:
			reset_enemy()
		return
	var to := pl.global_position - global_position
	to.y = 0
	var dist := to.length()
	if standalone and _home.origin.distance_to(pl.global_position) > leash:
		reset_enemy()
		return
	var mv := 0.0
	if _act != "":
		mv = _do_action(dt, pl, to, dist)
	else:
		var reach := float(cfg["reach"])
		_face(to, dt, 3.0)
		if _cd <= 0.0:
			_choose(dist)
		if _act == "" and dist > reach * 0.85:
			var dir := to.normalized()
			velocity.x = dir.x * speed
			velocity.z = dir.z * speed
			mv = speed
		else:
			velocity.x = move_toward(velocity.x, 0, dt * 20)
			velocity.z = move_toward(velocity.z, 0, dt * 20)
	move_and_slide()
	_animate(dt, mv)


func _choose(dist: float) -> void:
	var list: Array = cfg["attacks"]
	var reach := float(cfg["reach"])
	var a := String(list[_pick % list.size()])
	_pick += 1 + (randi() % 2)
	if a == "strike" and dist > reach * 1.3:
		a = "charge" if list.has("charge") and dist < 26.0 else "volley"
	if a == "slam" and dist > 9.0:
		a = "hazard"
	if a == "volley" and not list.has("volley"):
		a = "hazard"
	_start(a)


func _start(a: String) -> void:
	_act = a
	_act_t = 0.0
	_hit_done = false
	var fast := 1.0 - phase * 0.12
	match a:
		"strike":
			_act_len = 1.25 * fast
			_tele = FX.telegraph(self, global_position + _fwd() * float(cfg["reach"]) * 0.7, float(cfg["reach"]) * 0.75, 0.6 * fast, cfg["color"])
			_play("Attack")
		"slam":
			_act_len = 1.9 * fast
			_tele = FX.telegraph(self, global_position, 7.5 + phase, 1.1 * fast, cfg["color"])
			_play("Roar")
		"charge":
			_act_len = 2.2
			_play("Roar")
		"volley":
			_act_len = 1.6
			_play("Attack")
		"hazard":
			_act_len = 2.4
			_hazard_pts.clear()
			var pl := _player()
			if pl != null:
				var n := 3 + phase * 2
				for i in n:
					var p := pl.global_position + (Vector3(randf_range(-7, 7), 0, randf_range(-7, 7)) if i > 0 else Vector3.ZERO)
					p.y = _ground_at(p)
					_hazard_pts.append(p)
					FX.telegraph(self, p, 2.8, 1.3, cfg["color"])
			_play("Roar")


func _do_action(dt: float, pl: CharacterBody3D, to: Vector3, dist: float) -> float:
	_act_t += dt
	var mv := 0.0
	match _act:
		"strike":
			velocity.x = 0
			velocity.z = 0
			if _act_t < _act_len * 0.4:
				_face(to, dt, 4.0)
			if not _hit_done and _act_t >= _act_len * 0.48:
				_hit_done = true
				_clear_tele()
				var reach := float(cfg["reach"])
				var front := _fwd()
				if dist < reach * 1.35 and (dist < 1.5 or front.dot(to.normalized()) > 0.25):
					_hurt(pl, damage, false)
				FX.burst(self, global_position + front * reach * 0.7 + Vector3(0, 0.5, 0), cfg["color"], 24, 6.0)
				_sfx(String(cfg["sfx"]))
				_shake(0.25)
		"slam":
			velocity.x = 0
			velocity.z = 0
			if not _hit_done and _act_t >= _act_len * 0.6:
				_hit_done = true
				_clear_tele()
				var r := 7.5 + phase
				if dist < r and bool(pl.is_on_floor()):
					_hurt(pl, damage * 1.35, true)
				FX.ring(self, global_position + Vector3(0, 0.2, 0), r, cfg["color"], 0.6)
				FX.burst(self, global_position + Vector3(0, 0.4, 0), cfg["color"], 50, 9.0, 1.0, 0.18)
				_sfx("ground_slam")
				_shake(0.7)
		"charge":
			if _act_t < 0.7:
				velocity.x = 0
				velocity.z = 0
				_face(to, dt, 6.0)
				_charge_dir = to.normalized()
			elif _act_t < 1.7:
				velocity.x = _charge_dir.x * speed * 4.0
				velocity.z = _charge_dir.z * speed * 4.0
				mv = speed * 4.0
				if not _hit_done and dist < float(cfg["reach"]) * 0.9:
					_hit_done = true
					_hurt(pl, damage * 1.2, true)
					var push := _charge_dir * 8.0
					pl.velocity += Vector3(push.x, 4.0, push.z)
				if get_slide_collision_count() > 0 and _act_t > 0.9:
					for i in get_slide_collision_count():
						var c := get_slide_collision(i)
						if absf(c.get_normal().y) < 0.4 and c.get_collider() != pl:
							_shake(0.4)
							_act_t = 1.7
							break
			else:
				velocity.x = move_toward(velocity.x, 0, dt * 30)
				velocity.z = move_toward(velocity.z, 0, dt * 30)
		"volley":
			velocity.x = 0
			velocity.z = 0
			_face(to, dt, 5.0)
			var shots := 3 + phase * 2
			if not _hit_done and _act_t >= 0.55:
				_hit_done = true
				var base := to.normalized()
				var spread := 0.9
				for i in shots:
					var a := -spread * 0.5 + spread * (float(i) / maxf(1.0, float(shots - 1)))
					var d := base.rotated(Vector3.UP, a)
					Projectile.spawn(self, global_position + Vector3(0, float(cfg["height"]) * 0.55, 0) + d * 1.5, d,
						{"speed": 17.0 + phase * 2.0, "damage": damage * 0.6, "color": cfg["color"], "friendly": false, "radius": 1.0, "life": 3.5, "source": self, "slow": 0.4 if String(cfg["proj"]) == "ice" else 0.0})
				_sfx("fire_cast" if String(cfg["proj"]) == "fire" else ("ice_cast" if String(cfg["proj"]) == "ice" else "magic_cast"))
		"hazard":
			velocity.x = 0
			velocity.z = 0
			if not _hit_done and _act_t >= 1.3:
				_hit_done = true
				for p: Vector3 in _hazard_pts:
					FX.pillar(self, p, cfg["color"], 6.0, 0.8, 1.3)
					var d2 := Vector2(pl.global_position.x - p.x, pl.global_position.z - p.z).length()
					if d2 < 2.8:
						_hurt(pl, damage * 0.9, false)
				_sfx("fire_burst" if String(cfg["proj"]) == "fire" else ("ice_shatter" if String(cfg["proj"]) == "ice" else "thunder"))
				_shake(0.35)
	if _act_t >= _act_len:
		_act = ""
		_clear_tele()
		_cd = maxf(0.4, 1.4 - phase * 0.3) + randf() * 0.6
		_play("Idle")
	return mv


func _summon(n: int) -> void:
	var alive := 0
	for a in _adds:
		if is_instance_valid(a) and String(a.get("state")) != "dead":
			alive += 1
	n = mini(n, 5 - alive)
	var id := String(cfg["adds"])
	for i in n:
		var ang := TAU * float(i) / maxf(1.0, float(n)) + randf()
		var p := global_position + Vector3(cos(ang), 0, sin(ang)) * 6.0
		p.y = _ground_at(p) + 0.3
		var m := CharacterBody3D.new()
		m.set_script(Mob)
		m.call("setup", id, maxi(1, level - 3), p)
		m.set("aggro", 60.0)
		m.set("wander_r", 4.0)
		get_parent().add_child(m)
		_adds.append(m)
		FX.burst(self, p + Vector3(0, 0.5, 0), cfg["color"], 20, 5.0)


func _hurt(pl: CharacterBody3D, amount: float, heavy: bool) -> void:
	var dg := get_tree().get_first_node_in_group("volcano_dungeon")
	if dg != null and dg.has_method("damage_player"):
		dg.call("damage_player", amount, self)
	elif pl.has_method("take_damage"):
		pl.call("take_damage", amount, self, heavy)


func _ground_at(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 6, 0), p + Vector3(0, -30, 0))
	q.collision_mask = 1
	q.exclude = [get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return float(r["position"].y) if not r.is_empty() else p.y


func _clear_tele() -> void:
	if _tele != null and is_instance_valid(_tele):
		_tele.queue_free()
	_tele = null


func _fwd() -> Vector3:
	return -global_transform.basis.z


func _face(dir: Vector3, dt: float, rate: float) -> void:
	if dir.length() < 0.05:
		return
	var target := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target, minf(1.0, dt * rate))


func _sfx(n: String) -> void:
	var au := get_node_or_null("/root/Audio")
	if au != null:
		au.call("sfx", n, global_position, 2.0)


func _update_flash() -> void:
	for m: StandardMaterial3D in _mats:
		if m == null:
			continue
		if not m.has_meta("base_col"):
			m.set_meta("base_col", m.albedo_color)
		var base: Color = m.get_meta("base_col")
		m.albedo_color = base if _flash <= 0.0 else base.lerp(Color(1.8, 1.6, 1.5), 0.6)


# ---------------------------------------------------------------- анимация

func _play(n: String, blend: float = 0.25) -> void:
	_clip = n
	if _ap == null:
		return
	var name := n
	if not _ap.has_animation(name):
		name = {"Attack": "Run", "Roar": "Idle", "Die": "Idle"}.get(n, "Idle")
		if not _ap.has_animation(name):
			return
	if _ap.current_animation == name and n != "Attack":
		return
	if n in ["Attack", "Roar", "Die"] and _ap.has_animation(n):
		_ap.get_animation(n).loop_mode = Animation.LOOP_NONE
	_ap.play(name, blend)


func _animate(dt: float, mv: float) -> void:
	if model == null:
		return
	if _ap != null:
		if _act == "" and state == "fight":
			var want := "Idle" if mv < 0.5 else ("Run" if mv > speed * 1.5 else "Walk")
			if _clip in ["Idle", "Walk", "Run"] or not _ap.is_playing():
				_clip = want
				if _ap.has_animation(want) and _ap.current_animation != want:
					_ap.play(want, 0.25)
		_ap.advance(dt * (1.0 + phase * 0.12))
		if _sk != null and boss_id == "azrak":
			_azrak_pose()
		return
	# процедурная анимация цельной модели (Голем, Лорд)
	var k := _t
	var tgt_rot := Vector3.ZERO
	var tgt_y := 0.0
	if state == "sleep":
		tgt_rot.x = 0.25
	elif _act == "strike":
		var p := _act_t / maxf(0.01, _act_len)
		tgt_rot.x = -0.35 if p < 0.45 else 0.45 * (1.0 - (p - 0.45) / 0.55)
	elif _act == "slam":
		var p := _act_t / maxf(0.01, _act_len)
		tgt_y = 1.6 * sin(clampf(p / 0.6, 0.0, 1.0) * PI) if p < 0.6 else 0.0
		tgt_rot.x = -0.2 if p < 0.6 else 0.3
	elif _act == "charge":
		tgt_rot.x = 0.35 if _act_t > 0.7 else -0.15
	elif _act in ["volley", "hazard"]:
		tgt_rot.x = -0.25
		tgt_y = 0.3
	else:
		tgt_rot.z = sin(k * (6.0 if mv > 0.5 else 1.5)) * (0.08 if mv > 0.5 else 0.03)
		tgt_y = absf(sin(k * 6.0)) * 0.25 if mv > 0.5 else sin(k * 1.5) * 0.06
	if state == "dead":
		return
	var base_y := 0.0
	model.rotation.x = lerpf(model.rotation.x, tgt_rot.x, minf(1.0, dt * 8.0))
	model.rotation.z = lerpf(model.rotation.z, tgt_rot.z, minf(1.0, dt * 8.0))
	model.position.y = lerpf(model.position.y, base_y + tgt_y, minf(1.0, dt * 10.0))


## Азрак: поверх клипов Idle/Walk/Run — замах и удар двуручным оружием правой рукой, жесты магии.
func _azrak_pose() -> void:
	var p := _act_t / maxf(0.01, _act_len) if _act != "" else 0.0
	match _act:
		"strike", "charge":
			var a := -2.2 * sin(clampf(p / 0.45, 0.0, 1.0) * PI * 0.5) if p < 0.45 else -2.2 + 3.2 * clampf((p - 0.45) / 0.15, 0.0, 1.0)
			_bone("RightArm", Vector3(1, 0, 0), a)
			_bone("RightForeArm", Vector3(1, 0, 0), -0.6)
			_bone("Spine1", Vector3(0, 1, 0), 0.4 * sin(p * PI))
		"volley", "hazard", "slam":
			var lift := sin(clampf(p * 1.5, 0.0, 1.0) * PI * 0.5)
			_bone("RightArm", Vector3(1, 0, 0), -2.4 * lift)
			_bone("LeftArm", Vector3(1, 0, 0), -2.4 * lift)
			_bone("Head", Vector3(1, 0, 0), -0.3 * lift)
	if state == "wake" or phase > 0 and _invuln > 0.0:
		_bone("LeftArm", Vector3(0, 0, 1), -0.8)
		_bone("RightArm", Vector3(0, 0, 1), 0.8)
		_bone("Head", Vector3(1, 0, 0), -0.4)


func _bone(n: String, axis: Vector3, ang: float) -> void:
	if not _rest.has(n):
		return
	var i: int = _rest[n]
	var gp := _sk.get_bone_global_pose(i)
	var local_axis := (gp.basis.inverse() * axis).normalized()
	var q := _sk.get_bone_pose_rotation(i) * Quaternion(local_axis, ang)
	_sk.set_bone_pose_rotation(i, q)

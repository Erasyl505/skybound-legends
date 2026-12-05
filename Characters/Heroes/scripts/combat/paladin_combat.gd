extends "res://Characters/Heroes/scripts/combat/class_combat.gd"
## Паладин — тяжёлый защитник с настоящим щитом.
## ПКМ (держать): поднять щит. Щит — это Area3D на кости левой руки: удар врага проверяется лучом
##   от врага к груди паладина; если луч упирается в щит (или удар спереди) — атака заблокирована.
##   Блок тратит выносливость, тяжёлые удары — больше; сокрушающий удар или нехватка выносливости пробивают защиту.
##   Удары сзади щит не держит.
## ЛКМ: тяжёлое комбо (горизонтальный → вертикальный → косой). Удерживать ЛКМ после удара — заряд, отпустить — заряженный удар.
##   ЛКМ при поднятом щите — удар щитом и мечом; сразу после удачного блока — контратака с бонусом.
## F: удар щитом (отталкивает и оглушает). Q: прыжок с ударом о землю.

const COMBO := [&"heavy1", &"heavy2", &"heavy3"]
const HIT_T := [0.5, 0.52, 0.52]
const DMG_K := [1.0, 1.15, 1.25]
const ARC := [150.0, 70.0, 110.0]

var blocking := false
var broken_t := 0.0
var charging := false
var shield_area: Area3D
var step := 0
var _charge_t := 0.0
var _last_block := -10.0
var _combo_end := -10.0
var _shield: Node3D


func setup(player: CharacterBody3D) -> void:
	super.setup(player)
	_shield = p.model.call("bone", "WeaponL")
	shield_area = Area3D.new()
	shield_area.name = "ShieldGuard"
	shield_area.collision_layer = 1 << 5
	shield_area.collision_mask = 0
	shield_area.monitoring = false
	shield_area.monitorable = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var big := 0.9 if bool(p.model.get("female")) else 1.0
	box.size = Vector3(0.08, 0.6 * big, 0.56 * big)
	cs.shape = box
	cs.position = Vector3(0.055, 0.0, 0.0)
	shield_area.add_child(cs)
	shield_area.add_to_group("player_shield")
	_shield.add_child(shield_area)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func is_blocking() -> bool:
	return blocking and broken_t <= 0.0 and p.state == "free"


func primary(pressed: bool) -> void:
	super.primary(pressed)
	if not pressed:
		if charging:
			_release_charge()
		return
	if is_blocking():
		_counter()
		return
	var cur: StringName = p.action_name()
	if cur in COMBO:
		if p.action_time() > p.action_len() * 0.3:
			_buffer = true
		return
	if not p.can_act() or not p.is_on_floor():
		return
	if _now() - _combo_end > 0.7:
		step = 0
	_combo(step)


func _combo(i: int) -> void:
	step = i
	_buffer = false
	var dmg: float = p.damage * DMG_K[i]
	p.act(COMBO[i], {"face": true, "move": 0.1, "lunge": [HIT_T[i] - 0.16, HIT_T[i], 3.0],
		"events": [[HIT_T[i] - 0.1, func() -> void: HeroFx.sound(p, p.global_position + Vector3.UP, "whoosh", -2.0)],
			[HIT_T[i], func() -> void: p.melee(p.attack_range, ARC[i], dmg, {"heavy": true, "stagger": true, "push": 4.5, "crit": 0.08})]],
		"on_end": func() -> void: _after(i)})


func _after(i: int) -> void:
	_combo_end = _now()
	if held and _held_t > 0.35 and p.stamina >= 25.0:
		charging = true
		_charge_t = 0.0
		p.act(&"charge", {"face": true, "len": 99.0, "move": 0.0})
		return
	if _buffer:
		_combo((i + 1) % 3)
		return
	step = (i + 1) % 3


func _release_charge() -> void:
	charging = false
	if p.action_name() != &"charge":
		return
	var k := clampf(_charge_t / 1.0, 0.35, 1.0)
	p.use_stamina(25.0)
	p.act(&"charged_strike", {"face": true, "lunge": [0.04, 0.2, 7.0], "events": [
		[0.1, func() -> void: HeroFx.sound(p, p.global_position + Vector3.UP, "whoosh", 2.0)],
		[0.16, func() -> void:
			p.melee(p.attack_range + 0.6, 170.0, p.damage * (1.6 + 1.4 * k), {"heavy": true, "stagger": true, "push": 9.0, "crit": 0.1})
			HeroFx.shockwave(p, p.global_position + p.forward() * 1.6, 1.5 + k, Color(1.0, 0.8, 0.35))
			HeroFx.sound(p, p.global_position, "boom", -6.0)]]})


func _counter() -> void:
	if not p.can_act() or p.stamina < 12.0:
		return
	p.use_stamina(12.0)
	var bonus := _now() - _last_block < 1.0
	if bonus:
		HeroFx.popup(p, p.global_position + Vector3(0, p.hero_height + 0.3, 0), "Контратака!", Color(1, 0.85, 0.3), 56)
	var dmg: float = p.damage * (1.9 if bonus else 1.0)
	p.act(&"counter", {"face": true, "lunge": [0.02, 0.14, 5.0], "events": [
		[0.1, func() -> void:
			p.melee(1.9, 100.0, p.damage * 0.3, {"stagger": true, "push": 5.0})
			HeroFx.sound(p, _shield.global_position, "clang", -4.0)],
		[0.38, func() -> void:
			HeroFx.sound(p, p.global_position + Vector3.UP, "whoosh", -2.0)
			p.melee(p.attack_range, 150.0, dmg, {"heavy": bonus, "stagger": bonus, "push": 4.0, "crit": 0.25 if bonus else 0.05})]]})


func update(dt: float) -> void:
	super.update(dt)
	broken_t = maxf(0.0, broken_t - dt)
	var cur: StringName = p.action_name()
	if cur in COMBO and _buffer and p.action_time() >= p.action_len() * 0.72:
		_combo((COMBO.find(cur) + 1) % 3)
	if charging:
		_charge_t += dt
		if _charge_t > 0.25 and int(_charge_t * 8.0) % 4 == 0:
			p.shake(0.05)
		if _charge_t > 3.0 or p.action_name() != &"charge":
			if p.action_name() == &"charge":
				_release_charge()
			charging = false
	var up := is_blocking()
	shield_area.monitorable = up
	p.anim.set_upper(&"block", &"block", 0.0, 1.0 if up else 0.0, 7.0)


func ability() -> void:
	if not p.can_act() or p.stamina < 15.0:
		return
	p.use_stamina(15.0)
	p.act(&"shield_bash", {"face": true, "lunge": [0.18, 0.34, 6.5], "events": [
		[0.3, func() -> void:
			var n: int = p.melee(1.9, 110.0, p.damage * 0.45, {"stagger": true, "push": 8.0})
			if n > 0:
				HeroFx.sound(p, _shield.global_position, "clang_heavy", 0.0)
				HeroFx.sparks(p, _shield.global_position + p.forward() * 0.2, Color(1, 0.8, 0.4), 30, 6.0)]]})


func special() -> void:
	if not p.can_act() or p.stamina < 35.0:
		return
	p.use_stamina(35.0)
	p.act(&"ground_slam", {"face": true, "lunge": [0.22, 0.72, 4.5], "events": [
		[0.24, func() -> void: p.velocity.y = 6.2],
		[0.76, func() -> void:
			p.melee(3.4, 360.0, p.damage * 1.7, {"heavy": true, "stagger": true, "push": 10.0})
			HeroFx.shockwave(p, p.global_position, 3.6, Color(1.0, 0.78, 0.35))
			HeroFx.sound(p, p.global_position, "boom", 0.0)
			p.shake(0.8)]]})


func on_land(_impact: float) -> bool:
	return p.action_name() == &"ground_slam"


func secondary(pressed: bool) -> void:
	blocking = pressed


func strafing() -> bool:
	return is_blocking() or charging


func move_factor() -> float:
	return 0.5 if is_blocking() else 0.2


func camera_mode() -> String:
	return "guard" if is_blocking() else ""


func guarding() -> bool:
	return is_blocking()


func can_dodge() -> bool:
	return not charging


func cancel() -> void:
	super.cancel()
	charging = false


func guard(amount: float, from: Node, heavy: bool) -> Dictionary:
	if not is_blocking():
		return {}
	var front := is_front(from, 75.0)
	# Физическая проверка: луч от врага к груди паладина — упирается ли он в щит.
	if from is Node3D:
		var a: Vector3 = (from as Node3D).global_position + Vector3.UP * 1.2
		var b: Vector3 = p.global_position + Vector3.UP * p.hero_height * 0.65
		var q := PhysicsRayQueryParameters3D.create(a, b, 1 | (1 << 5))
		q.collide_with_areas = true
		if from is CollisionObject3D:
			q.exclude = [(from as CollisionObject3D).get_rid()]
		var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			if hit["collider"] == shield_area:
				front = true
			elif hit["collider"] == p and not front:
				front = false
	if not front:
		return {}
	var at: Vector3 = _shield.global_position + p.forward() * 0.1
	var cost := amount * (1.3 if heavy else 0.6)
	if (heavy and amount >= 45.0) or p.stamina < cost:
		# Защита пробита.
		p.use_stamina(p.stamina, 1.4)
		broken_t = 1.6
		blocking = false
		HeroFx.sparks(p, at, Color(1, 0.5, 0.25), 50, 9.0)
		HeroFx.sound(p, at, "clang_heavy", 4.0)
		HeroFx.popup(p, at + Vector3.UP * 0.6, "Защита пробита!", Color(1, 0.35, 0.25), 56)
		p.shake(0.8)
		p.velocity += -p.forward() * 5.0
		p.act(&"guard_break", {"face": false})
		p.notice.emit("Щит пробит — 1.6 с без блока")
		return {"factor": 0.5, "broken": true}
	p.use_stamina(cost, 0.5)
	_last_block = _now()
	HeroFx.sparks(p, at, Color(1.0, 0.8, 0.4), 34 if heavy else 22, 7.0 if heavy else 5.0)
	HeroFx.sound(p, at, "clang_heavy" if heavy else "clang", 0.0)
	HeroFx.popup(p, at + Vector3.UP * 0.5, "Блок!", Color(0.95, 0.9, 0.6), 44)
	p.anim.upper_shot(&"block_heavy" if heavy else &"block_hit")
	p.shake(0.45 if heavy else 0.22)
	p.velocity += -p.forward() * (3.5 if heavy else 1.8)
	return {"blocked": true, "factor": 0.15 if heavy else 0.0}


func hud() -> Dictionary:
	return {"guard": is_blocking(), "broken": broken_t > 0.0, "charge": clampf(_charge_t, 0.0, 1.0) if charging else -1.0}

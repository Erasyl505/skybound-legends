extends "res://Characters/Heroes/scripts/combat/class_combat.gd"
## Мечник — быстрый и точный.
## ЛКМ: комбо из 4 ударов (справа налево → слева направо → косой снизу вверх → мощный сверху).
##      Удерживать ЛКМ — тяжёлый удар двумя руками. Сразу после уклона — быстрый укол.
##      В воздухе — удар в прыжке; высоко над землёй — пикирующий удар вниз.
## ПКМ (держать): защитная стойка клинком — спереди гасит 60% урона; поднятая в момент удара — идеальное парирование.
## Q: вращение с мечом. F: рывок с ударом. Шанс критического удара 20%.

const COMBO := [&"combo1", &"combo2", &"combo3", &"combo4"]
const HIT_T := [0.14, 0.13, 0.17, 0.25]
const DMG_K := [1.0, 1.0, 1.15, 1.7]
const CRIT := 0.2

var step := 0
var guard_on := false
var _guard_t := 0.0
var _next_heavy := false
var _combo_end := -10.0


func primary(pressed: bool) -> void:
	super.primary(pressed)
	if not pressed:
		return
	var cur: StringName = p.action_name()
	if cur in COMBO:
		if p.action_time() > p.action_len() * 0.25:
			_buffer = true
		return
	if not p.can_act():
		return
	if not p.is_on_floor():
		_air_attack()
		return
	guard_on = false
	if p.since_action(&"dodge_f") < 0.35 or p.since_action(&"dodge_b") < 0.35 or p.since_action(&"dodge_l") < 0.35 or p.since_action(&"dodge_r") < 0.35:
		_thrust()
		return
	if Time.get_ticks_msec() / 1000.0 - _combo_end > 0.5:
		step = 0
	_combo(step)


func _combo(i: int) -> void:
	step = i
	var dmg: float = p.damage * DMG_K[i]
	var L: float = p.anim.length(COMBO[i])
	var heavy := i == 3
	p.act(COMBO[i], {"face": true, "move": 0.15, "lunge": [0.02, HIT_T[i], 3.2 if i < 3 else 5.0],
		"events": [[HIT_T[i] * 0.6, func() -> void: HeroFx.sound(p, p.global_position + Vector3.UP, "whoosh", -6.0)],
			[HIT_T[i], func() -> void: _hit(dmg, 120.0 if i < 2 else 80.0, heavy, i)]],
		"on_end": func() -> void: _after_combo(i)})
	_buffer = false
	if L <= 0.0:
		return


func _hit(dmg: float, arc: float, heavy: bool, i: int) -> void:
	var o := {"crit": CRIT, "heavy": heavy, "stagger": heavy, "push": 3.5}
	p.melee(p.attack_range, arc, dmg, o)
	if i == 3 and o.get("was_crit", false):
		_next_heavy = true


func _after_combo(i: int) -> void:
	_combo_end = Time.get_ticks_msec() / 1000.0
	if _next_heavy:
		_next_heavy = false
		p.act(&"critical", {"face": false, "move": 0.3, "cancel_dodge": true})
		return
	if held and _held_t > 0.3:
		_heavy()
		return
	if _buffer:
		_buffer = false
		_combo((i + 1) % 4)
		return
	step = (i + 1) % 4


func update(dt: float) -> void:
	super.update(dt)
	# Ранний переход к следующему удару комбо (без ожидания конца анимации).
	var cur: StringName = p.action_name()
	if cur in COMBO and _buffer and p.action_time() >= p.action_len() * 0.62:
		var i := COMBO.find(cur)
		_buffer = false
		_combo((i + 1) % 4)
	if guard_on:
		_guard_t += dt
		if p.state != "free":
			guard_on = false
	p.anim.set_upper(&"guard", &"guard", 0.0, 1.0 if guard_on else 0.0, 10.0)


func _heavy() -> void:
	if p.stamina < 18.0:
		return
	p.use_stamina(18.0)
	p.act(&"heavy", {"face": true, "lunge": [0.45, 0.62, 4.0],
		"events": [[0.42, func() -> void: HeroFx.sound(p, p.global_position + Vector3.UP, "whoosh", -3.0)],
			[0.6, func() -> void: p.melee(p.attack_range + 0.4, 100.0, p.damage * 2.3, {"crit": CRIT, "heavy": true, "stagger": true, "push": 6.0})]]})


func _thrust() -> void:
	p.act(&"thrust", {"face": true, "lunge": [0.06, 0.2, 7.0],
		"events": [[0.17, func() -> void: p.melee(p.attack_range + 0.6, 50.0, p.damage * 1.4, {"crit": CRIT + 0.15})]]})


func _air_attack() -> void:
	if height_above_ground() > 1.6:
		# Пикирование: зависнуть, затем вниз с ударом при касании земли.
		p.act(&"jump_slash", {"face": true, "air": true, "len": 3.0, "events": [[0.2, func() -> void: p.velocity.y = -16.0]]})
	else:
		p.act(&"air_attack", {"face": true, "air": true, "events": [[0.12, func() -> void: p.melee(p.attack_range, 140.0, p.damage, {"crit": CRIT})]]})


func on_land(_impact: float) -> bool:
	if p.action_name() == &"jump_slash":
		# Удар о землю: анимация доигрывает восстановление, затем снова свобода движений.
		p._act["len"] = p.action_time() + 0.55
		p._act["air"] = false
		p._act["face"] = false
		p.melee(2.8, 360.0, p.damage * 2.0, {"crit": CRIT, "heavy": true, "stagger": true, "push": 6.0})
		HeroFx.shockwave(p, p.global_position, 2.8, Color(0.45, 0.75, 1.0))
		HeroFx.sound(p, p.global_position, "boom", -4.0)
		return true
	return false


func secondary(pressed: bool) -> void:
	if pressed and p.state == "free":
		guard_on = true
		_guard_t = 0.0
	elif not pressed:
		guard_on = false


func special() -> void:
	if not p.can_act() or p.stamina < 25.0:
		return
	p.use_stamina(25.0)
	guard_on = false
	p.act(&"spin", {"face": true, "move": 0.4, "events": [
		[0.16, func() -> void:
			HeroFx.sound(p, p.global_position + Vector3.UP, "whoosh", -2.0)
			p.melee(p.attack_range + 0.3, 360.0, p.damage * 1.1, {"crit": CRIT, "stagger": true, "push": 4.0})],
		[0.36, func() -> void: p.melee(p.attack_range + 0.3, 360.0, p.damage * 1.1, {"crit": CRIT, "stagger": true, "push": 4.0})]]})


func ability() -> void:
	if not p.can_act() or p.stamina < 20.0:
		return
	p.use_stamina(20.0)
	guard_on = false
	p.face_camera_now()
	p._iframe = 0.3
	p.act(&"dash_attack", {"face": true, "lunge": [0.1, 0.42, 15.0],
		"events": [[0.18, func() -> void: HeroFx.sound(p, p.global_position + Vector3.UP, "whoosh", 0.0)],
			[0.3, func() -> void: p.melee(p.attack_range + 0.6, 80.0, p.damage * 1.6, {"crit": CRIT, "stagger": true, "push": 4.0})],
			[0.47, func() -> void: p.melee(p.attack_range, 140.0, p.damage * 0.8, {"crit": CRIT})]]})


func strafing() -> bool:
	return guard_on


func move_factor() -> float:
	return 0.55


func camera_mode() -> String:
	return "guard" if guard_on else ""


func guarding() -> bool:
	return guard_on


func cancel() -> void:
	super.cancel()
	guard_on = false


func guard(amount: float, from: Node, heavy: bool) -> Dictionary:
	if not guard_on or not is_front(from, 60.0):
		return {}
	var at: Vector3 = p.global_position + Vector3(0, p.hero_height * 0.75, 0) + p.forward() * 0.45
	# Идеальное парирование: защита поднята прямо перед ударом.
	if _guard_t < 0.25:
		HeroFx.sparks(p, at, Color(0.5, 0.8, 1.0), 40, 7.0)
		HeroFx.sound(p, at, "clang", 2.0)
		HeroFx.popup(p, at + Vector3.UP * 0.5, "Парирование!", Color(0.5, 0.85, 1.0), 56)
		if from and from.has_method("stagger"):
			from.call("stagger", -p.forward() * 2.0)
		p.anim.upper_shot(&"guard_hit")
		return {"blocked": true, "factor": 0.0}
	var cost := amount * (1.4 if heavy else 0.7)
	if p.stamina < cost:
		guard_on = false
		p.use_stamina(p.stamina)
		HeroFx.popup(p, at + Vector3.UP * 0.5, "Защита пробита!", Color(1, 0.4, 0.3), 52)
		return {"factor": 0.8}
	p.use_stamina(cost)
	HeroFx.sparks(p, at, Color(1.0, 0.8, 0.4), 20, 5.0)
	HeroFx.sound(p, at, "clang", -2.0)
	p.anim.upper_shot(&"guard_hit")
	p.shake(0.2)
	p.velocity += -p.forward() * 2.0
	return {"blocked": true, "factor": 0.4}


func hud() -> Dictionary:
	return {"guard": guard_on, "combo": step}

extends "res://Characters/Heroes/scripts/combat/class_combat.gd"
## Лучник — прицельная стрельба.
## ПКМ (держать): режим прицела — камера за плечо, прицел в центре экрана, герой разворачивается к цели,
##   поднимает лук, накладывает стрелу; корпус и лук следуют за наклоном камеры вверх/вниз.
## ЛКМ (держать в прицеле): натяжение. Тетива тянется к руке; чем дольше — тем сильнее, быстрее и точнее выстрел.
##   Отпустить ЛКМ — выстрел. Настоящая стрела летит в точку под прицелом (с поправкой на падение).
##   Слишком долгое удержание полного натяжения тратит выносливость; без выносливости руки дрожат.
## ЛКМ без прицела — быстрый выстрел. В воздухе — выстрел в прыжке.
## F: серия из трёх быстрых выстрелов. Q: особый заряженный выстрел, пробивающий насквозь.

const Arrow := preload("res://Characters/Heroes/scripts/hero_arrow.gd")
const DRAW_TIME := 0.9

var aiming := false
var drawing := false
var charge := 0.0
var _full_t := 0.0
var _shaky := 0.0
var _bow: Node3D
var _hand: Node3D
var _string_mesh: MeshInstance3D
var _live: MeshInstance3D
var _im: ImmediateMesh
var _nock: MeshInstance3D
var _tips: Array = []


func setup(player: CharacterBody3D) -> void:
	super.setup(player)
	_bow = p.model.call("bone", "WeaponL")
	_hand = p.model.call("bone", "HandR")
	var sb: Node3D = p.model.call("bone", "BowString")
	if sb:
		_string_mesh = sb.get_node_or_null("BowStringMesh")
	_tips = p.model.get_meta("bow_tips", [])
	_im = ImmediateMesh.new()
	_live = MeshInstance3D.new()
	_live.mesh = _im
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(0.85, 0.82, 0.72)
	_live.material_override = sm
	_live.visible = false
	_bow.add_child(_live)
	# Стрела на тетиве.
	_nock = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.005
	cm.bottom_radius = 0.005
	cm.height = 0.74
	_nock.mesh = cm
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.32, 0.2)
	_nock.material_override = wood
	var tip := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.028, 0.06, 0.006)
	tip.mesh = pm
	tip.position = Vector3(0, 0.39, 0)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.78, 0.8, 0.85)
	steel.metallic = 0.9
	steel.roughness = 0.3
	tip.material_override = steel
	_nock.add_child(tip)
	_nock.top_level = true
	_nock.visible = false
	p.add_child(_nock)


func primary(pressed: bool) -> void:
	super.primary(pressed)
	if pressed:
		if not p.can_act():
			return
		if not p.is_on_floor():
			p.act(&"jump_shot", {"face": true, "air": true, "events": [[0.22, func() -> void: fire(0.6)]]})
			return
		if aiming:
			drawing = true
			charge = 0.0
			_full_t = 0.0
		else:
			p.act(&"attack", {"face": true, "move": 0.3, "events": [[0.5, func() -> void: fire(0.5)]]})
	elif drawing:
		drawing = false
		if p.state == "free":
			fire(charge)
			p.anim.upper_shot(&"release")
		charge = 0.0


func secondary(pressed: bool) -> void:
	aiming = pressed
	if not pressed:
		drawing = false
		charge = 0.0


func update(dt: float) -> void:
	super.update(dt)
	var active: bool = aiming and p.state == "free"
	if drawing and active:
		charge = minf(1.0, charge + dt / DRAW_TIME)
		if charge >= 1.0:
			_full_t += dt
			if _full_t > 1.2:
				p.use_stamina(12.0 * dt, 0.6)
				if p.stamina <= 0.5:
					_shaky = minf(1.0, _shaky + dt)
	else:
		_shaky = maxf(0.0, _shaky - dt * 2.0)
	p.anim.set_upper(&"aim_ready", &"aim_full", charge, 1.0 if active else 0.0, 7.0)
	var w: float = p.anim.upper_weight()
	p.aim_pitch = lerpf(p.aim_pitch, clampf(p._pitch, -0.9, 0.9) * w if active else 0.0, minf(1.0, 14.0 * dt))
	if _shaky > 0.0:
		p.aim_pitch += sin(Time.get_ticks_msec() * 0.03) * 0.02 * _shaky


func _process(_dt: float) -> void:
	if p == null:
		return
	var w: float = p.anim.upper_weight()
	var show: bool = aiming and w > 0.6 and p.state == "free"
	# Живая тетива: от концов лука к пальцам правой руки, пока лук натянут.
	if show and _tips.size() == 2:
		var nock_pt := _bow.to_local(_hand.to_global(Vector3(0, -0.07, 0)))
		_im.clear_surfaces()
		_im.surface_begin(Mesh.PRIMITIVE_LINES)
		_im.surface_add_vertex(_tips[0])
		_im.surface_add_vertex(nock_pt)
		_im.surface_add_vertex(nock_pt)
		_im.surface_add_vertex(_tips[1])
		_im.surface_end()
		_live.visible = true
		if _string_mesh:
			_string_mesh.visible = false
		# Стрела лежит на полке лука и упирается в тетиву.
		var back := _hand.to_global(Vector3(0, -0.07, 0))
		var front := _bow.global_position + (_bow.global_position - back).normalized() * 0.08
		var d := (front - back).normalized()
		var up := Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT
		var bx := up.cross(d).normalized()
		_nock.global_transform = Transform3D(Basis(bx, d, bx.cross(d)), back + d * 0.36)
		_nock.visible = true
	else:
		_live.visible = false
		_nock.visible = false
		if _string_mesh:
			_string_mesh.visible = true


## Выпустить стрелу силой power (0..1).
func fire(power: float, o: Dictionary = {}) -> void:
	var target: Vector3 = p.aim_point()
	var origin: Vector3 = _bow.global_position + Vector3.UP * 0.03
	var dir := (target - origin).normalized()
	var spread := (1.0 - power) * 0.022 + _shaky * 0.05
	if spread > 0.0:
		dir = (Basis(Vector3.UP, randf_range(-spread, spread)) * Basis(p.model.global_basis.x, randf_range(-spread, spread))) * dir
	var speed := lerpf(30.0, 78.0, power)
	var dmg: float = p.damage * lerpf(0.45, 1.7, power) * float(o.get("k", 1.0))
	var a := Arrow.new()
	p.get_tree().current_scene.add_child(a)
	a.launch(origin, dir, dmg, p, {"speed": speed, "target": target, "pierce": int(o.get("pierce", 0)), "glow": o.get("glow", Color(0, 0, 0, 0)),
		"crit": power >= 0.99})
	HeroFx.sound(p, origin, "bow", -4.0 + power * 4.0)
	if power >= 0.99:
		HeroFx.popup(p, origin + Vector3.UP * 0.4, "Полное натяжение!", Color(0.6, 1.0, 0.75), 36)


func ability() -> void:
	if not p.can_act() or p.stamina < 20.0 or not p.is_on_floor():
		return
	p.use_stamina(20.0)
	drawing = false
	p.act(&"rapid", {"face": true, "move": 0.25, "events": [[0.26, func() -> void: fire(0.55)], [0.52, func() -> void: fire(0.55)],
		[0.78, func() -> void: fire(0.55)]]})


func special() -> void:
	if not p.can_act() or p.stamina < 30.0 or not p.is_on_floor():
		return
	p.use_stamina(30.0)
	drawing = false
	p.act(&"special", {"face": true, "events": [[1.05, func() -> void:
		fire(1.0, {"k": 2.0, "pierce": 3, "glow": Color(0.45, 1.0, 0.75)})
		p.shake(0.3)]]})


func strafing() -> bool:
	return aiming and p.state == "free"


func move_factor() -> float:
	return 0.5 if not drawing else 0.35


func camera_mode() -> String:
	return "aim" if aiming and p.state != "dead" else ""


func cancel() -> void:
	super.cancel()
	drawing = false
	charge = 0.0


func hud() -> Dictionary:
	return {"reticle": aiming and p.state == "free", "charge": charge if drawing else -1.0, "spread": (1.0 - charge) * 0.6 + _shaky}

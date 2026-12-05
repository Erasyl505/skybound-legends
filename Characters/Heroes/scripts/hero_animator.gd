extends AnimationTree
## Дерево анимаций героя (строится из библиотеки AnimationPlayer модели).
##
##  StateMachine "base" — всё тело: loco (BlendSpace2D: стойка, шаг, бег во все стороны, спринт),
##     crouch (BlendSpace1D), прыжок/падение/приземления, сидение, колено, удары, уклоны, реакции, смерть…
##     Между любыми состояниями — плавные переходы (crossfade).
##  upper_layer — слой верхней части тела (Blend2 с фильтром костей корпуса и рук):
##     щит паладина, прицел лучника, защитная стойка мечника — поверх ходьбы.
##  upper_shot — разовая анимация только верха (выпуск стрелы, удар по щиту, вздрагивание от урона).
## Дерево обновляется вручную (advance) из hero_player.gd, чтобы после него можно было
## довернуть корпус к прицелу и добавить вторичное движение волос.

const UPPER := ["Spine", "Chest", "Neck", "Head", "UpperArmL", "ForearmL", "HandL", "UpperArmR", "ForearmR", "HandR",
	"WeaponR", "WeaponL", "Ponytail", "BowString"]
const LOCO_POINTS := [["idle", Vector2(0, 0)], ["walk", Vector2(0, 1)], ["walk_back", Vector2(0, -1)], ["strafe_l", Vector2(-1, 0)],
	["strafe_r", Vector2(1, 0)], ["run", Vector2(0, 2)], ["run_back", Vector2(0, -2)], ["run_l", Vector2(-2, 0)], ["run_r", Vector2(2, 0)],
	["sprint", Vector2(0, 3)]]

var playback: AnimationNodeStateMachinePlayback
var lib_player: AnimationPlayer
var _ua: AnimationNodeAnimation
var _ub: AnimationNodeAnimation
var _us: AnimationNodeAnimation
var _upper_w := 0.0
var _upper_target := 0.0
var _upper_mix := 0.0
var _upper_speed := 8.0


func setup(model: Node3D) -> void:
	lib_player = model.get_node("AnimationPlayer")
	lib_player.stop()
	name = "AnimationTree"
	anim_player = NodePath("../AnimationPlayer")
	callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var filter: Array[NodePath] = []
	var a := lib_player.get_animation(&"idle")
	for i in a.get_track_count():
		var p := a.track_get_path(i)
		var bn := String(p.get_name(p.get_name_count() - 1))
		if bn in UPPER and String(p.get_concatenated_subnames()) == "rotation":
			filter.append(p)

	var sm := AnimationNodeStateMachine.new()
	# Ходьба/бег во все стороны.
	var loco := AnimationNodeBlendTree.new()
	var bs := AnimationNodeBlendSpace2D.new()
	bs.min_space = Vector2(-2.2, -2.2)
	bs.max_space = Vector2(2.2, 3.2)
	for pt in LOCO_POINTS:
		bs.add_blend_point(_anim(pt[0]), pt[1], -1, StringName(pt[0]))
	loco.add_node(&"bs", bs, Vector2(0, 0))
	loco.add_node(&"ts", AnimationNodeTimeScale.new(), Vector2(200, 0))
	loco.connect_node(&"ts", 0, &"bs")
	loco.connect_node(&"output", 0, &"ts")
	sm.add_node(&"loco", loco)
	# Присед.
	var cr := AnimationNodeBlendTree.new()
	var b1 := AnimationNodeBlendSpace1D.new()
	b1.add_blend_point(_anim("crouch_idle"), 0.0, -1, &"crouch_idle")
	b1.add_blend_point(_anim("crouch_walk"), 1.0, -1, &"crouch_walk")
	cr.add_node(&"bs", b1, Vector2(0, 0))
	cr.add_node(&"ts", AnimationNodeTimeScale.new(), Vector2(200, 0))
	cr.connect_node(&"ts", 0, &"bs")
	cr.connect_node(&"output", 0, &"ts")
	sm.add_node(&"crouch", cr)
	# Все остальные анимации — отдельные состояния.
	var names: Array[StringName] = [&"loco", &"crouch"]
	for an in lib_player.get_animation_list():
		if an == &"RESET" or sm.has_node(an):
			continue
		sm.add_node(an, _anim(an))
		names.append(an)
	for x in names:
		for y in names:
			if x == y:
				continue
			var tr := AnimationNodeStateMachineTransition.new()
			tr.xfade_time = 0.14
			if y == &"loco" or y == &"crouch":
				tr.xfade_time = 0.22
			elif y == &"fall" or x == &"jump":
				tr.xfade_time = 0.25
			elif y.begins_with("combo") or y.begins_with("heavy"):
				tr.xfade_time = 0.08
			sm.add_transition(x, y, tr)

	var root := AnimationNodeBlendTree.new()
	root.add_node(&"base", sm, Vector2(0, 0))
	_ua = _anim("idle")
	_ub = _anim("idle")
	root.add_node(&"upper_a", _ua, Vector2(0, 200))
	root.add_node(&"upper_b", _ub, Vector2(0, 320))
	root.add_node(&"upper_mix", AnimationNodeBlend2.new(), Vector2(200, 260))
	root.connect_node(&"upper_mix", 0, &"upper_a")
	root.connect_node(&"upper_mix", 1, &"upper_b")
	var layer := AnimationNodeBlend2.new()
	layer.filter_enabled = true
	for p in filter:
		layer.set_filter_path(p, true)
	root.add_node(&"upper_layer", layer, Vector2(400, 0))
	root.connect_node(&"upper_layer", 0, &"base")
	root.connect_node(&"upper_layer", 1, &"upper_mix")
	var shot := AnimationNodeOneShot.new()
	shot.filter_enabled = true
	for p in filter:
		shot.set_filter_path(p, true)
	shot.fadein_time = 0.06
	shot.fadeout_time = 0.18
	_us = _anim("idle")
	root.add_node(&"upper_shot_anim", _us, Vector2(400, 200))
	root.add_node(&"upper_shot", shot, Vector2(600, 0))
	root.connect_node(&"upper_shot", 0, &"upper_layer")
	root.connect_node(&"upper_shot", 1, &"upper_shot_anim")
	root.connect_node(&"output", 0, &"upper_shot")
	tree_root = root
	active = true
	playback = get("parameters/base/playback")
	playback.start(&"loco")


func _anim(n: String) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = StringName(n)
	return a


func has(n: StringName) -> bool:
	return lib_player.has_animation(n)


func length(n: StringName) -> float:
	return lib_player.get_animation(n).length if lib_player.has_animation(n) else 0.0


## Перейти в состояние всего тела (с плавным переходом). restart — начать заново, даже если уже играет.
func travel(state: StringName, restart: bool = false) -> void:
	if state != &"loco" and state != &"crouch" and not has(state):
		return
	if playback.get_current_node() == state:
		if restart:
			playback.start(state, true)
		return
	playback.travel(state)


func current() -> StringName:
	return playback.get_current_node()


func set_loco(blend: Vector2, speed: float) -> void:
	set("parameters/base/loco/bs/blend_position", blend)
	set("parameters/base/loco/ts/scale", speed)


func set_crouch(amount: float, speed: float) -> void:
	set("parameters/base/crouch/bs/blend_position", amount)
	set("parameters/base/crouch/ts/scale", speed)


## Слой верха тела: a и b смешиваются по mix (0..1), слой включается плавно (weight 0..1).
func set_upper(a: StringName, b: StringName, mix: float, weight: float, speed: float = 8.0) -> void:
	if a != &"" and _ua.animation != a and has(a):
		_ua.animation = a
	if b != &"" and _ub.animation != b and has(b):
		_ub.animation = b
	_upper_mix = mix
	_upper_target = weight
	_upper_speed = speed


func upper_weight() -> float:
	return _upper_w


## Разовая анимация только верхней части тела.
func upper_shot(n: StringName) -> void:
	if not has(n):
		return
	if _us.animation != n:
		_us.animation = n
	set("parameters/upper_shot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func step(dt: float) -> void:
	_upper_w = move_toward(_upper_w, _upper_target, _upper_speed * dt)
	set("parameters/upper_layer/blend_amount", _upper_w)
	set("parameters/upper_mix/blend_amount", _upper_mix)
	advance(dt)

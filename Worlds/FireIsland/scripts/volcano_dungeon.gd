extends Node3D
## Древнее Святилище под вулканом (корень данжа): свет и дымка внутри, лава (урон и возврат на контрольную точку),
## контрольные точки, сообщения на экране, здоровье игрока и полоса здоровья, удар мечом (ЛКМ),
## дрожание камеры, полоса здоровья босса. Игрок — узел в группе "player" или первый CharacterBody3D сцены.

signal player_died

## Прямоугольники открытых клеток данжа: x0, z0, x1, z1, y0, y1 (мировые координаты острова).
@export var cells := PackedFloat32Array()
@export var lava_damage := 25.0
@export var inside_ambient := 2.4
@export var inside_fog_density := 0.004
@export var player_max_hp := 100.0
@export var player_damage := 22.0
## Тексты: гибель игрока и опасная зона (лава / бездна).
@export var die_text := "Вы пали… Святилище возвращает вас к последнему огню."
@export var hazard_text := "Лава обжигает! Вы вернулись к последнему огню-ориентиру."
## Весь уровень считается «внутри» (интерфейс и меч всегда), а свет и небо не трогаются.
@export var everywhere := false
@export var keep_lighting := false

var respawn := Vector3.ZERO
var gold := 0
var _player: CharacterBody3D
var _env: Environment
var _sun: DirectionalLight3D
var _base := {}
var _w := 0.0
var _toast: Label
var _toast_t := 0.0
var _lava_cool := 0.0
var _hp := 100.0
var _iframe := 0.0
var _hud: Control
var _hp_fill: ColorRect
var _hp_text: Label
var _boss_box: Control
var _boss_fill: ColorRect
var _boss_name: Label
var _hurt: ColorRect
var _shake := 0.0
var _shake_t := 0.0
var _cam_off := Vector2.ZERO
var _sword: Node3D
var _swing := -1.0
var _atk_cd := 0.0
var _lmb_was := false


func _ready() -> void:
	add_to_group("volcano_dungeon")
	_hp = player_max_hp
	var we := get_parent().get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null:
		_env = we.environment
	_sun = get_parent().get_node_or_null("Sun") as DirectionalLight3D
	if _env != null:
		_base = {"amb": _env.ambient_light_energy, "fog": _env.fog_density, "vem": _env.volumetric_fog_emission,
			"vden": _env.volumetric_fog_density, "refl": _env.reflected_light_source, "src": _env.ambient_light_source}
	if _sun != null:
		_base["sun"] = _sun.light_energy
	var start := get_node_or_null("Checkpoints/Entrance") as Node3D
	if start != null:
		respawn = start.global_position
	for a in find_children("*", "Area3D", true, false):
		if a.is_in_group("dungeon_lava"):
			(a as Area3D).body_entered.connect(_on_lava)
		elif a.is_in_group("dungeon_checkpoint"):
			(a as Area3D).body_entered.connect(_on_checkpoint.bind(a))
	_build_hud()


func _build_hud() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 20
	add_child(cl)
	_hurt = ColorRect.new()
	_hurt.color = Color(0.7, 0.05, 0.0, 0.0)
	_hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(_hurt)
	_toast = Label.new()
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_top = 120
	_toast.offset_left = -560
	_toast.offset_right = 560
	_toast.add_theme_font_size_override("font_size", 28)
	_toast.add_theme_color_override("font_color", Color(1.0, 0.82, 0.5))
	_toast.add_theme_color_override("font_outline_color", Color(0.08, 0.03, 0.0))
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.modulate.a = 0.0
	cl.add_child(_toast)
	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.visible = false
	cl.add_child(_hud)
	var back := ColorRect.new()
	back.color = Color(0.05, 0.03, 0.02, 0.75)
	back.position = Vector2(28, 26)
	back.size = Vector2(320, 26)
	_hud.add_child(back)
	_hp_fill = ColorRect.new()
	_hp_fill.color = Color(0.78, 0.12, 0.08)
	_hp_fill.position = Vector2(31, 29)
	_hp_fill.size = Vector2(314, 20)
	_hud.add_child(_hp_fill)
	_hp_text = Label.new()
	_hp_text.position = Vector2(36, 26)
	_hp_text.add_theme_font_size_override("font_size", 18)
	_hp_text.add_theme_color_override("font_outline_color", Color.BLACK)
	_hp_text.add_theme_constant_override("outline_size", 5)
	_hud.add_child(_hp_text)
	var help := Label.new()
	help.text = "ЛКМ — удар мечом   E — действие   Shift — бег"
	help.position = Vector2(30, 56)
	help.add_theme_font_size_override("font_size", 15)
	help.add_theme_color_override("font_color", Color(1, 0.9, 0.75, 0.8))
	help.add_theme_color_override("font_outline_color", Color.BLACK)
	help.add_theme_constant_override("outline_size", 4)
	_hud.add_child(help)
	_boss_box = Control.new()
	_boss_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_boss_box.offset_left = -360
	_boss_box.offset_right = 360
	_boss_box.offset_top = 30
	_boss_box.offset_bottom = 90
	_boss_box.visible = false
	cl.add_child(_boss_box)
	_boss_name = Label.new()
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name.size = Vector2(720, 30)
	_boss_name.add_theme_font_size_override("font_size", 24)
	_boss_name.add_theme_color_override("font_color", Color(1.0, 0.8, 0.55))
	_boss_name.add_theme_color_override("font_outline_color", Color.BLACK)
	_boss_name.add_theme_constant_override("outline_size", 6)
	_boss_box.add_child(_boss_name)
	var bb := ColorRect.new()
	bb.color = Color(0.05, 0.03, 0.02, 0.8)
	bb.position = Vector2(0, 34)
	bb.size = Vector2(720, 18)
	_boss_box.add_child(bb)
	_boss_fill = ColorRect.new()
	_boss_fill.color = Color(0.85, 0.35, 0.08)
	_boss_fill.position = Vector2(3, 37)
	_boss_fill.size = Vector2(714, 12)
	_boss_box.add_child(_boss_fill)


static func find_player(from: Node) -> CharacterBody3D:
	var tree := from.get_tree()
	if tree == null:
		return null
	var p := tree.get_first_node_in_group("player") as CharacterBody3D
	if p != null:
		return p
	var scene := tree.current_scene
	if scene == null:
		return null
	if scene is CharacterBody3D:
		return scene
	for n in scene.find_children("*", "CharacterBody3D", true, false):
		if not n.is_in_group("dungeon_enemy"):
			return n as CharacterBody3D
	return null


static func of(from: Node) -> Node:
	return from.get_tree().get_first_node_in_group("volcano_dungeon")


func player() -> CharacterBody3D:
	if not is_instance_valid(_player):
		_player = find_player(self)
	return _player


func toast(text: String, seconds: float = 3.5) -> void:
	if _rpg_hud() != null:
		_rpg_hud().call("toast", text, Color(1, 0.9, 0.75))
		return
	# в игре сообщения показывает общий свиток GameState
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("notify"):
		gs.call("notify", text, seconds + 0.5)
		return
	_toast.text = text
	_toast_t = seconds


func shake(strength: float, seconds: float = 1.0) -> void:
	_shake = maxf(_shake, strength)
	_shake_t = maxf(_shake_t, seconds)


func is_inside(p: Vector3) -> bool:
	if everywhere:
		return true
	var i := 0
	while i < cells.size():
		if p.x >= cells[i] and p.x <= cells[i + 2] and p.z <= cells[i + 1] and p.z >= cells[i + 3] and p.y >= cells[i + 4] - 4.0 and p.y <= cells[i + 5]:
			return true
		i += 6
	return false


# ---------------------------------------------------------------- здоровье игрока

func player_hp() -> float:
	var pl := player()
	if pl != null and "hp" in pl:
		return float(pl.get("hp"))
	return _hp


func player_max() -> float:
	var pl := player()
	if pl != null and "max_hp" in pl:
		return float(pl.get("max_hp"))
	return player_max_hp


func _set_hp(v: float) -> void:
	var pl := player()
	if pl != null and "hp" in pl:
		pl.set("hp", v)
		if pl.has_signal("health_changed"):
			pl.emit_signal("health_changed", v, player_max())
	else:
		_hp = v


func damage_player(amount: float, from: Node = null) -> void:
	var pl := player()
	if pl == null or _iframe > 0.0:
		return
	if pl.has_method("take_damage") and "hp" in pl:
		pl.call("take_damage", amount, from, false)
	else:
		_set_hp(player_hp() - amount)
	_hurt.color.a = 0.35
	shake(0.25, 0.25)
	if player_hp() <= 0.5:
		_die()


func heal_player(amount: float) -> void:
	_set_hp(minf(player_max(), player_hp() + amount))


func _die() -> void:
	var pl := player()
	_iframe = 2.0
	toast(die_text, 4.0)
	if pl != null:
		pl.velocity = Vector3.ZERO
		pl.global_position = respawn
		if "state" in pl and String(pl.get("state")) == "dead":
			pl.set("state", "idle")
	_set_hp(player_max())
	player_died.emit()


func give_reward(reward: String, boon: String) -> void:
	gold += 150
	var pl := player()
	if pl != null:
		pl.set_meta("gold", int(pl.get_meta("gold", 0)) + 150)
	var extra := ""
	match boon:
		"damage":
			player_damage += 10.0
			extra = "  Урон меча +10."
		"maxhp":
			if pl != null and "max_hp" in pl:
				pl.set("max_hp", float(pl.get("max_hp")) + 25.0)
			else:
				player_max_hp += 25.0
			extra = "  Здоровье +25."
	heal_player(9999.0)
	toast(("Найдено: " + reward + "." if reward != "" else "Сундук открыт.") + extra + "  Золото: %d" % gold, 5.0)


# ---------------------------------------------------------------- бой

func _rpg_hud() -> Node:
	return get_tree().get_first_node_in_group("rpg_hud")


func show_boss(title: String) -> void:
	if _rpg_hud() != null:
		_rpg_hud().call("show_boss", title)
		return
	_boss_name.text = title
	_boss_box.visible = true


func hide_boss() -> void:
	_boss_box.visible = false
	if _rpg_hud() != null:
		_rpg_hud().call("hide_boss")


func boss_hp(hp: float, max_hp: float) -> void:
	if _rpg_hud() != null:
		_rpg_hud().call("boss_hp", hp, max_hp)
		return
	_boss_fill.size.x = 714.0 * clampf(hp / max_hp, 0.0, 1.0)


func _ensure_sword(cam: Camera3D) -> void:
	if _sword != null and is_instance_valid(_sword) and _sword.get_parent() == cam:
		return
	_sword = Node3D.new()
	_sword.name = "DungeonSword"
	cam.add_child(_sword)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.75, 0.75, 0.8)
	steel.metallic = 0.8
	steel.roughness = 0.3
	var hilt := StandardMaterial3D.new()
	hilt.albedo_color = Color(0.35, 0.2, 0.1)
	var gold_m := StandardMaterial3D.new()
	gold_m.albedo_color = Color(0.9, 0.7, 0.3)
	gold_m.metallic = 0.9
	for e: Array in [[Vector3(0.05, 0.05, 0.95), Vector3(0, 0, -0.55), steel], [Vector3(0.32, 0.06, 0.07), Vector3(0, 0, -0.06), gold_m],
			[Vector3(0.05, 0.05, 0.26), Vector3(0, 0, 0.1), hilt]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = e[0]
		bm.material = e[2]
		mi.mesh = bm
		mi.position = e[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sword.add_child(mi)


func _attack() -> void:
	_swing = 0.0
	_atk_cd = 0.45
	var pl := player()
	var cam := get_viewport().get_camera_3d()
	if pl == null or cam == null:
		return
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var hit := false
	for n in get_tree().get_nodes_in_group("dungeon_enemy") + get_tree().get_nodes_in_group("dungeon_breakable"):
		var t := n as Node3D
		if t == null or not t.is_visible_in_tree():
			continue
		var d := t.global_position - pl.global_position
		var reach := 3.4 if n.is_in_group("dungeon_enemy") and String(n.get("kind")) != "boss" else 5.2
		if "hit_reach" in n and float(n.get("hit_reach")) > 0.0:
			reach = float(n.get("hit_reach"))
		if absf(d.y) > 4.5:
			continue
		d.y = 0.0
		if d.length() > reach:
			continue
		if d.length() > 0.8 and fwd.dot(d.normalized()) < 0.45:
			continue
		n.call("take_damage", player_damage, pl, false)
		hit = true
	if hit:
		shake(0.12, 0.12)


func _process(delta: float) -> void:
	_lava_cool = maxf(0.0, _lava_cool - delta)
	_iframe = maxf(0.0, _iframe - delta)
	_atk_cd = maxf(0.0, _atk_cd - delta)
	if _toast_t > 0.0:
		_toast_t -= delta
		_toast.modulate.a = clampf(_toast_t * 2.0, 0.0, 1.0)
	_hurt.color.a = maxf(0.0, _hurt.color.a - delta * 0.8)
	var pl := player()
	var cam := get_viewport().get_camera_3d()
	var probe: Vector3 = cam.global_position if cam != null else (pl.global_position if pl != null else Vector3(0, 1e6, 0))
	var inside := is_inside(probe)
	var target := 1.0 if inside else 0.0
	_w = move_toward(_w, target, delta * 1.2)
	if keep_lighting:
		_w = 0.0
	if _env != null and not _base.is_empty() and not keep_lighting:
		_env.ambient_light_energy = lerpf(_base["amb"], inside_ambient, _w)
		_env.fog_density = lerpf(_base["fog"], inside_fog_density, _w)
		_env.volumetric_fog_emission = (_base["vem"] as Color).lerp(Color(0.02, 0.018, 0.03), _w)
		_env.volumetric_fog_density = lerpf(_base["vden"], 0.01, _w)
		_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if _w > 0.5 else _base["refl"]
		# внутри — ровный подсвет вместо неба: тёплый от факелов с холодной синевой магии
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if _w > 0.5 else _base["src"]
		_env.ambient_light_color = Color(0.5, 0.43, 0.4)
	if _sun != null and _base.has("sun") and not keep_lighting:
		_sun.light_energy = lerpf(_base["sun"], 0.0, _w)
		_sun.visible = _w < 0.99
	# здоровье и меч — только в данже и только у простого персонажа (у героев свой бой и интерфейс)
	var simple := pl != null and not pl.has_method("melee")
	_hud.visible = inside and simple
	var hpv := player_hp()
	var mx := player_max()
	_hp_fill.size.x = 314.0 * clampf(hpv / mx, 0.0, 1.0)
	_hp_text.text = "Здоровье %d / %d" % [int(ceil(hpv)), int(mx)]
	if cam != null:
		# дрожание камеры
		if _shake_t > 0.0:
			_shake_t -= delta
			var s := _shake * clampf(_shake_t, 0.0, 1.0) * 0.12
			var o := Vector2(randf_range(-s, s), randf_range(-s, s))
			cam.h_offset += o.x - _cam_off.x
			cam.v_offset += o.y - _cam_off.y
			_cam_off = o
		elif _cam_off != Vector2.ZERO:
			cam.h_offset -= _cam_off.x
			cam.v_offset -= _cam_off.y
			_cam_off = Vector2.ZERO
			_shake = 0.0
		if simple and inside:
			_ensure_sword(cam)
		if _sword != null and is_instance_valid(_sword):
			_sword.visible = simple and inside and cam.get_parent() != self and not cam.name.begins_with("Intro")
			var k := 0.0
			if _swing >= 0.0:
				_swing += delta / 0.3
				k = sin(clampf(_swing, 0.0, 1.0) * PI)
				if _swing >= 1.0:
					_swing = -1.0
			_sword.position = Vector3(0.42 - k * 0.5, -0.38 + k * 0.12, -0.55)
			_sword.rotation = Vector3(-0.35 - k * 0.9, 0.25 + k * 1.1, -0.2 - k * 0.6)
	var lmb := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if simple and inside and lmb and not _lmb_was and _atk_cd <= 0.0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_attack()
	_lmb_was = lmb


func _on_lava(body: Node3D) -> void:
	if body != player() or _lava_cool > 0.0:
		return
	_lava_cool = 1.0
	var cb := body as CharacterBody3D
	cb.velocity = Vector3.ZERO
	cb.global_position = respawn
	_set_hp(maxf(1.0, player_hp() - lava_damage))
	_hurt.color.a = 0.45
	toast(hazard_text)


func _on_checkpoint(body: Node3D, area: Area3D) -> void:
	if body != player():
		return
	var p := area.global_position
	if respawn.distance_to(p) > 0.5:
		respawn = p
		if area.has_meta("title"):
			toast(str(area.get_meta("title")), 3.0)

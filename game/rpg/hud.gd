extends CanvasLayer
## Интерфейс SKYBOUND LEGENDS: здоровье, энергия, уровень и опыт, миникарта, задание, монеты, панель быстрого доступа
## (зелья 1–2, навыки 3–5), питомец, уведомления. Окна: инвентарь (I), характеристики (U), навыки (K),
## задания (J), карта (M), артефакты (Tab), магазин, кузница, аукцион, диалог. Пока открыто окно — мышь свободна,
## герой стоит.

const UIStyle := preload("res://game/scripts/ui_style.gd")
const DB := preload("res://game/rpg/rpg_db.gd")
const Dialogue := preload("res://game/rpg/dialogue.gd")

const GOLD := Color(0.96, 0.8, 0.45)
const PANEL_BG := Color(0.05, 0.045, 0.06, 0.86)

var rpg: Node
var gs: Node
var au: Node
var player: Node
var root: Control
var _hp_bar: ProgressBar
var _hp_lbl: Label
var _sp_bar: ProgressBar
var _xp_bar: ProgressBar
var _xp_lbl: Label
var _lvl_lbl: Label
var _name_lbl: Label
var _gold_lbl: Label
var _zone_lbl: Label
var _quest_box: VBoxContainer
var _toasts: VBoxContainer
var _hot: Array = []
var _pet_box: PanelContainer
var _pet_lbl: Label
var _pet_bar: ProgressBar
var _buff_lbl: Label
var _banner: Label
var _banner_sub: Label
var _banner_t := 0.0
var _save_icon: Label
var _save_t := 0.0
var _mini: SubViewport
var _mini_cam: Camera3D
var _mini_rect: TextureRect
var _mini_marks: Control
var _mini_t := 0.0
var _windows := {}
var _open := ""
var _dlg: PanelContainer
var _dlg_name: Label
var _dlg_text: Label
var _dlg_opts: VBoxContainer
var _dlg_npc: Node
var _dlg_id := ""
var _voiced := {}
var _confirm: PanelContainer
var _confirm_lbl: Label
var _confirm_cb: Callable
var _sel := -1          # выбранная ячейка инвентаря
var _sel_eq := ""        # выбранный слот экипировки
var _inv_filter := ""
var _shop_id := ""
var _smith_sel := ["", -1]
var _auc_tab := "buy"
var _auc_sel := -1
var _quest_sel := ""
var _map_vp: SubViewport
var _map_cam: Camera3D
var _map_marks: Control
var _map_size := 2400.0
var _map_center := Vector3.ZERO
var _refresh_queued := false
var skills_cd := [0.0, 0.0, 0.0]
var _boss_box: PanelContainer
var _boss_bar: ProgressBar
var _boss_name: Label
var _boss_hp_lbl: Label


func _ready() -> void:
	layer = 15
	add_to_group("rpg_hud")
	process_mode = Node.PROCESS_MODE_ALWAYS
	rpg = get_node("/root/RPG")
	gs = get_node("/root/GameState")
	au = get_node_or_null("/root/Audio")
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_status()
	_build_minimap()
	_build_quest_tracker()
	_build_hotbar()
	_build_pet()
	_build_toasts()
	_build_banner()
	_build_dialogue()
	_build_confirm()
	_build_boss()
	rpg.connect("changed", _queue_refresh)
	rpg.connect("toast", toast)
	rpg.connect("leveled", _on_level)
	_queue_refresh()


func set_player(p: Node) -> void:
	player = p


func _queue_refresh() -> void:
	if not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


func _refresh() -> void:
	_refresh_queued = false
	_refresh_status()
	_refresh_quests()
	_refresh_hotbar()
	if _open != "" and _windows.has(_open):
		_fill_window(_open)


# ---------------------------------------------------------------- стили

func _lbl(parent: Node, text: String, size: int = 16, c: Color = Color(0.93, 0.88, 0.78), bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	UIStyle.text(l, size, c, bold)
	parent.add_child(l)
	return l


func _panel(alpha: float = 0.82, pad: int = 10) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.05, 0.045, 0.06, alpha)
	s.border_color = Color(0.72, 0.58, 0.32, 0.7)
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(pad)
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _btn(parent: Node, text: String, cb: Callable, size: int = 15, minw: float = 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", UIStyle.font(true))
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", GOLD)
	b.add_theme_color_override("font_hover_color", Color(1, 0.96, 0.8))
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.45, 0.4))
	for st: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = {"normal": Color(0.12, 0.1, 0.08, 0.9), "hover": Color(0.28, 0.2, 0.08, 0.95), "pressed": Color(0.4, 0.28, 0.1), "disabled": Color(0.08, 0.08, 0.08, 0.6), "focus": Color(0, 0, 0, 0)}[st]
		s.border_color = Color(0.72, 0.58, 0.32, 0.6 if st != "hover" else 1.0)
		s.set_border_width_all(1)
		s.set_corner_radius_all(4)
		s.content_margin_left = 10
		s.content_margin_right = 10
		s.content_margin_top = 4
		s.content_margin_bottom = 4
		b.add_theme_stylebox_override(st, s)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.x = minw
	b.pressed.connect(func() -> void:
		_snd("ui_click")
		cb.call())
	parent.add_child(b)
	return b


func _bar(c: Color, w: float, h: float) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(w, h)
	b.show_percentage = false
	var f := StyleBoxFlat.new()
	f.bg_color = c
	f.set_corner_radius_all(3)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.03, 0.03, 0.85)
	bg.border_color = Color(0, 0, 0, 0.8)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(3)
	b.add_theme_stylebox_override("fill", f)
	b.add_theme_stylebox_override("background", bg)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _snd(n: String) -> void:
	if au != null:
		au.call("sfx", n, null, -4.0)


# ---------------------------------------------------------------- состояние героя

func _build_status() -> void:
	var p := _panel(0.7, 10)
	p.position = Vector2(16, 14)
	root.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	p.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	_lvl_lbl = _lbl(h, "1", 30, GOLD, true)
	_lvl_lbl.custom_minimum_size = Vector2(46, 0)
	_lvl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 0)
	h.add_child(nv)
	_name_lbl = _lbl(nv, "", 17, Color(1, 0.95, 0.85), true)
	_buff_lbl = _lbl(nv, "", 13, Color(0.7, 1.0, 0.7))
	_hp_bar = _bar(Color(0.78, 0.16, 0.14), 330, 18)
	v.add_child(_hp_bar)
	_hp_lbl = _lbl(_hp_bar, "", 13, Color(1, 1, 1), true)
	_hp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sp_bar = _bar(Color(0.95, 0.75, 0.2), 330, 9)
	v.add_child(_sp_bar)
	# опыт — внизу экрана во всю ширину
	_xp_bar = _bar(Color(0.55, 0.38, 0.95), 100, 8)
	_xp_bar.anchor_left = 0.0
	_xp_bar.anchor_right = 1.0
	_xp_bar.anchor_top = 1.0
	_xp_bar.anchor_bottom = 1.0
	_xp_bar.offset_top = -9
	_xp_bar.offset_bottom = -1
	root.add_child(_xp_bar)
	_xp_lbl = _lbl(root, "", 12, Color(0.85, 0.8, 1.0))
	_xp_lbl.anchor_left = 0.5
	_xp_lbl.anchor_right = 0.5
	_xp_lbl.anchor_top = 1.0
	_xp_lbl.anchor_bottom = 1.0
	_xp_lbl.offset_left = -200
	_xp_lbl.offset_right = 200
	_xp_lbl.offset_top = -27
	_xp_lbl.offset_bottom = -10
	_xp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_save_icon = _lbl(root, "Сохранено", 14, Color(0.8, 1, 0.8), true)
	_save_icon.anchor_left = 1.0
	_save_icon.anchor_right = 1.0
	_save_icon.anchor_top = 1.0
	_save_icon.anchor_bottom = 1.0
	_save_icon.offset_left = -130
	_save_icon.offset_top = -40
	_save_icon.modulate.a = 0.0


func _refresh_status() -> void:
	var cls := String(rpg.get("cls"))
	if cls == "":
		return
	_lvl_lbl.text = str(int(rpg.get("level")))
	var hd: Dictionary = DB.CLASSES[cls]
	var hero_name := ""
	if player != null and "hero_id" in player:
		var HD: Script = load("res://Characters/Heroes/scripts/hero_data.gd")
		var heroes: Dictionary = HD.get("HEROES")
		hero_name = String(heroes.get(String(player.get("hero_id")), {}).get("name", ""))
	_name_lbl.text = "%s · %s" % [hero_name, hd["title"]]
	_xp_bar.max_value = DB.xp_to_next(int(rpg.get("level")))
	_xp_bar.value = int(rpg.get("xp"))
	var pts := ""
	if int(rpg.get("stat_points")) > 0:
		pts += "   ◆ очки характеристик: %d (U)" % int(rpg.get("stat_points"))
	if int(rpg.get("skill_points")) > 0:
		pts += "   ◆ очки навыков: %d (K)" % int(rpg.get("skill_points"))
	_xp_lbl.text = "Опыт %d / %d%s" % [int(rpg.get("xp")), DB.xp_to_next(int(rpg.get("level"))), pts]
	if _gold_lbl != null:
		_gold_lbl.text = "● %d" % int(rpg.get("gold"))


func _process(dt: float) -> void:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
	_hp_bar.max_value = float(player.get("max_hp"))
	_hp_bar.value = float(player.get("hp"))
	_hp_lbl.text = "%d / %d" % [int(ceil(float(player.get("hp")))), int(player.get("max_hp"))]
	_sp_bar.max_value = float(player.get("max_stamina"))
	_sp_bar.value = float(player.get("stamina"))
	var bl := ""
	for b: String in (rpg.get("buffs") as Dictionary):
		bl += {"dmg_elixir": "Эликсир силы", "dmg_trance": "Боевой транс", "speed": "Тень ветра"}.get(b, b) + " %dс  " % int(float(rpg.get("buffs")[b][1]))
	_buff_lbl.text = bl
	for i in 3:
		skills_cd[i] = maxf(0.0, float(skills_cd[i]) - dt)
	_update_hotbar_cd()
	_update_minimap(dt)
	_update_pet()
	if _banner_t > 0.0:
		_banner_t -= dt
		var a := clampf(minf(_banner_t, 3.6 - _banner_t) * 2.0, 0.0, 1.0)
		_banner.modulate.a = a
		_banner_sub.modulate.a = a
	if _save_t > 0.0:
		_save_t -= dt
		_save_icon.modulate.a = clampf(_save_t, 0.0, 1.0)


# ---------------------------------------------------------------- миникарта

func _build_minimap() -> void:
	var p := _panel(0.75, 6)
	p.anchor_left = 1.0
	p.anchor_right = 1.0
	p.offset_left = -232
	p.offset_right = -14
	p.offset_top = 14
	root.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	p.add_child(v)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(206, 206)
	holder.clip_contents = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(holder)
	_mini = SubViewport.new()
	_mini.size = Vector2i(200, 200)
	_mini.render_target_update_mode = SubViewport.UPDATE_ONCE
	_mini.own_world_3d = false
	_mini.positional_shadow_atlas_size = 0
	add_child(_mini)
	_mini_cam = Camera3D.new()
	_mini_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_mini_cam.size = 170.0
	_mini_cam.far = 900.0
	_mini_cam.rotation = Vector3(-PI * 0.5, 0, 0)
	_mini.add_child(_mini_cam)
	_mini_rect = TextureRect.new()
	_mini_rect.texture = _mini.get_texture()
	_mini_rect.position = Vector2(3, 3)
	_mini_rect.size = Vector2(200, 200)
	_mini_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_mini_rect)
	_mini_marks = Control.new()
	_mini_marks.position = Vector2(3, 3)
	_mini_marks.size = Vector2(200, 200)
	_mini_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini_marks.draw.connect(_draw_mini)
	holder.add_child(_mini_marks)
	var h := HBoxContainer.new()
	v.add_child(h)
	_zone_lbl = _lbl(h, "", 14, Color(0.95, 0.9, 0.8), true)
	_zone_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_zone_lbl.clip_text = true
	_gold_lbl = _lbl(h, "● 0", 15, Color(1.0, 0.82, 0.3), true)


func set_zone(t: String) -> void:
	_zone_lbl.text = t


func _update_minimap(dt: float) -> void:
	var p3 := player as Node3D
	if p3 == null or not bool(gs.get("settings").get("minimap", true)):
		return
	_mini_t -= dt
	if _mini_t <= 0.0:
		_mini_t = 0.25
		_mini_cam.global_position = p3.global_position + Vector3(0, 400, 0)
		_mini.render_target_update_mode = SubViewport.UPDATE_ONCE
	_mini_marks.queue_redraw()


func _world_to_mini(w: Vector3, center: Vector3, size: float, px: float) -> Vector2:
	var d := Vector2(w.x - center.x, w.z - center.z) / size * px
	return Vector2(px * 0.5, px * 0.5) + d


func _draw_mini() -> void:
	var p3 := player as Node3D
	if p3 == null:
		return
	var c := _mini_cam.global_position
	var px := 200.0
	var sz := _mini_cam.size
	for m in get_tree().get_nodes_in_group("mobs"):
		var q := _world_to_mini((m as Node3D).global_position, c, sz, px)
		if Rect2(0, 0, px, px).has_point(q) and String(m.get("state")) != "dead":
			_mini_marks.draw_circle(q, 2.5, Color(1, 0.25, 0.2))
	for n in get_tree().get_nodes_in_group("npcs") + get_tree().get_nodes_in_group("villagers"):
		var q := _world_to_mini((n as Node3D).global_position, c, sz, px)
		if Rect2(0, 0, px, px).has_point(q):
			_mini_marks.draw_circle(q, 2.5, Color(1, 0.9, 0.4) if n.is_in_group("npcs") or n.has_meta("npc_id") else Color(0.8, 0.8, 0.8, 0.6))
	for poi in get_tree().get_nodes_in_group("map_poi"):
		var q := _world_to_mini((poi as Node3D).global_position, c, sz, px)
		q = q.clamp(Vector2(6, 6), Vector2(px - 6, px - 6))
		var col: Color = poi.get_meta("color", Color(0.6, 0.85, 1.0))
		_mini_marks.draw_rect(Rect2(q - Vector2(4, 4), Vector2(8, 8)), col)
	# цель задания
	var tgt: Variant = _quest_target()
	if tgt is Vector3:
		var q := _world_to_mini(tgt, c, sz, px)
		var inside := Rect2(0, 0, px, px).has_point(q)
		q = q.clamp(Vector2(8, 8), Vector2(px - 8, px - 8))
		_mini_marks.draw_circle(q, 6.0 if inside else 5.0, Color(1, 0.85, 0.1))
		_mini_marks.draw_circle(q, 3.0, Color(0.2, 0.1, 0.0))
	# игрок (стрелка по взгляду камеры)
	var yaw := float(player.get("_yaw")) if "_yaw" in player else 0.0
	var f := Vector2(-sin(yaw), -cos(yaw))
	var r := Vector2(f.y, -f.x)
	var ctr := Vector2(px * 0.5, px * 0.5)
	_mini_marks.draw_colored_polygon(PackedVector2Array([ctr + f * 9.0, ctr - f * 5.0 + r * 5.0, ctr - f * 2.0, ctr - f * 5.0 - r * 5.0]), Color(1, 1, 1))
	_mini_marks.draw_string(UIStyle.font(true), Vector2(px * 0.5 - 5, 14), "С", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.85, 0.5))


## Куда идти по отслеживаемому заданию (из World).
func _quest_target() -> Variant:
	var w := get_node_or_null("/root/World")
	if w == null:
		return null
	return w.call("quest_target")


# ---------------------------------------------------------------- задание

func _build_quest_tracker() -> void:
	var p := _panel(0.55, 10)
	p.anchor_left = 1.0
	p.anchor_right = 1.0
	p.offset_left = -330
	p.offset_right = -14
	p.offset_top = 262
	root.add_child(p)
	_quest_box = VBoxContainer.new()
	_quest_box.add_theme_constant_override("separation", 2)
	p.add_child(_quest_box)


func _refresh_quests() -> void:
	for c in _quest_box.get_children():
		c.queue_free()
	var act: Array = rpg.call("active_quests")
	var tracked := String(rpg.get("tracked"))
	if tracked == "" and not act.is_empty():
		tracked = String(act[0])
	if act.is_empty():
		_lbl(_quest_box, "Нет активных заданий (J — журнал)", 13, Color(0.8, 0.75, 0.65))
		return
	var shown := 0
	var order: Array = [tracked]
	for q: String in act:
		if q != tracked:
			order.append(q)
	for qid: String in order:
		if shown >= 3 or not rpg.call("quest_active", qid):
			continue
		var qd: Dictionary = DB.QUESTS[qid]
		var t := _lbl(_quest_box, ("★ " if qd.get("main", false) else "• ") + String(qd["title"]), 16 if qid == tracked else 14, GOLD if qd.get("main", false) else Color(0.85, 0.95, 1.0), true)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size.x = 290
		var cur := int(rpg.call("current_obj", qid))
		var objs: Array = qd["obj"]
		for i in objs.size():
			var done: bool = rpg.call("obj_done", qid, i)
			if qid != tracked and i != cur:
				continue
			if not done and i > cur and String(objs[i]["t"]) != "kill":
				continue
			var l := _lbl(_quest_box, ("  ✓ " if done else "  ◦ ") + String(rpg.call("obj_progress_text", qid, i)), 13, Color(0.6, 0.85, 0.6) if done else Color(0.95, 0.92, 0.85))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = 290
		shown += 1


# ---------------------------------------------------------------- панель быстрого доступа

func _build_hotbar() -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.anchor_left = 0.5
	h.anchor_right = 0.5
	h.anchor_top = 1.0
	h.anchor_bottom = 1.0
	h.offset_left = -170
	h.offset_right = 170
	h.offset_top = -92
	h.offset_bottom = -32
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(h)
	for i in 5:
		var p := _panel(0.75, 4)
		p.custom_minimum_size = Vector2(60, 58)
		h.add_child(p)
		var c := Control.new()
		c.custom_minimum_size = Vector2(52, 50)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(c)
		var key := _lbl(c, str(i + 1), 12, Color(1, 0.9, 0.6), true)
		key.position = Vector2(2, -2)
		var name := _lbl(c, "", 11, Color(0.95, 0.95, 0.95))
		name.position = Vector2(0, 16)
		name.size = Vector2(52, 20)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var cnt := _lbl(c, "", 12, Color(1, 1, 1), true)
		cnt.position = Vector2(30, 32)
		var cd := ColorRect.new()
		cd.color = Color(0, 0, 0, 0.6)
		cd.size = Vector2(52, 0)
		cd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(cd)
		_hot.append({"panel": p, "name": name, "count": cnt, "cd": cd})


func _refresh_hotbar() -> void:
	if _hot.is_empty():
		return
	var hp := int(rpg.call("count", "p_hp_s")) + int(rpg.call("count", "p_hp_m")) + int(rpg.call("count", "p_hp_l"))
	_hot[0]["name"].text = "Зелье HP"
	_hot[0]["count"].text = str(hp)
	_hot[1]["name"].text = "Энергия"
	_hot[1]["count"].text = str(int(rpg.call("count", "p_sp_s")))
	var sk: Array = rpg.call("class_skills")
	for i in 3:
		var e: Dictionary = _hot[i + 2]
		if i < sk.size():
			var s: Dictionary = sk[i]
			var rank := int(rpg.call("skill_rank", String(s["id"])))
			e["name"].text = String(s["name"]) if rank > 0 else ("ур. %d" % int(s["unlock"]) if int(rpg.get("level")) < int(s["unlock"]) else "изучить (K)")
			e["count"].text = ("р%d" % rank) if rank > 0 else ""
			e["name"].modulate = Color(1, 1, 1) if rank > 0 else Color(0.6, 0.6, 0.6)


func _update_hotbar_cd() -> void:
	if _hot.is_empty():
		return
	var sk: Array = rpg.call("class_skills")
	for i in 3:
		var e: Dictionary = _hot[i + 2]
		var cdmax := float(sk[i]["cd"]) if i < sk.size() else 1.0
		var k := clampf(float(skills_cd[i]) / maxf(0.1, cdmax), 0.0, 1.0)
		(e["cd"] as ColorRect).size = Vector2(52, 50 * k)


func flash_hot(i: int) -> void:
	if i < _hot.size():
		var p: Control = _hot[i]["panel"]
		p.modulate = Color(1.6, 1.4, 0.8)
		var tw := p.create_tween()
		tw.tween_property(p, "modulate", Color(1, 1, 1), 0.3)


# ---------------------------------------------------------------- питомец

func _build_pet() -> void:
	_pet_box = _panel(0.7, 8)
	_pet_box.position = Vector2(16, 118)
	root.add_child(_pet_box)
	var v := VBoxContainer.new()
	_pet_box.add_child(v)
	_pet_lbl = _lbl(v, "", 14, Color(0.8, 1.0, 0.7), true)
	_pet_bar = _bar(Color(0.45, 0.85, 0.35), 200, 8)
	v.add_child(_pet_bar)
	_pet_box.visible = false


func _update_pet() -> void:
	var pet := get_tree().get_first_node_in_group("pet")
	_pet_box.visible = pet != null
	if pet == null:
		return
	var pd: Dictionary = rpg.get("pet")
	_pet_lbl.text = "🐾 %s · ур. %d · %s (Y — команда)" % [pd["name"], int(pd["level"]), String(pet.get("mode_name"))]
	_pet_bar.max_value = float(pet.get("max_hp"))
	_pet_bar.value = float(pet.get("hp"))


# ---------------------------------------------------------------- уведомления и баннеры

func _build_toasts() -> void:
	_toasts = VBoxContainer.new()
	_toasts.anchor_left = 1.0
	_toasts.anchor_right = 1.0
	_toasts.anchor_top = 1.0
	_toasts.anchor_bottom = 1.0
	_toasts.offset_left = -470
	_toasts.offset_right = -16
	_toasts.offset_top = -330
	_toasts.offset_bottom = -110
	_toasts.alignment = BoxContainer.ALIGNMENT_END
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toasts)


func toast(text: String, c: Color = Color(1, 0.95, 0.8)) -> void:
	var p := _panel(0.7, 6)
	var l := _lbl(p, text, 15, c, true)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 420
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_toasts.add_child(p)
	while _toasts.get_child_count() > 6:
		_toasts.get_child(0).queue_free()
		_toasts.remove_child(_toasts.get_child(0))
	var tw := p.create_tween()
	tw.tween_interval(4.5)
	tw.tween_property(p, "modulate:a", 0.0, 0.8)
	tw.tween_callback(p.queue_free)


func _build_banner() -> void:
	_banner = _lbl(root, "", 46, GOLD, true)
	_banner.anchor_left = 0.0
	_banner.anchor_right = 1.0
	_banner.offset_top = 150
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_constant_override("outline_size", 10)
	_banner.modulate.a = 0.0
	_banner_sub = _lbl(root, "", 22, Color(0.95, 0.9, 0.8))
	_banner_sub.anchor_left = 0.0
	_banner_sub.anchor_right = 1.0
	_banner_sub.offset_top = 212
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.modulate.a = 0.0


func banner(title: String, sub: String = "") -> void:
	_banner.text = title
	_banner_sub.text = sub
	_banner_t = 3.6


func zone_banner(title: String, sub: String) -> void:
	banner(title, sub)
	set_zone(title)


func _build_boss() -> void:
	_boss_box = _panel(0.75, 10)
	_boss_box.anchor_left = 0.5
	_boss_box.anchor_right = 0.5
	_boss_box.offset_left = -360
	_boss_box.offset_right = 360
	_boss_box.offset_top = 18
	_boss_box.visible = false
	root.add_child(_boss_box)
	var v := VBoxContainer.new()
	_boss_box.add_child(v)
	_boss_name = _lbl(v, "", 22, Color(1, 0.75, 0.55), true)
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_bar = _bar(Color(0.85, 0.2, 0.1), 700, 22)
	v.add_child(_boss_bar)
	_boss_hp_lbl = _lbl(_boss_bar, "", 13, Color(1, 1, 1), true)
	_boss_hp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func show_boss(title: String, lvl: int = 0) -> void:
	_boss_name.text = title + (("  ·  ур. %d" % lvl) if lvl > 0 else "")
	_boss_box.visible = true


func boss_hp(hp: float, mx: float) -> void:
	_boss_box.visible = true
	_boss_bar.max_value = mx
	_boss_bar.value = hp
	_boss_hp_lbl.text = "%d / %d" % [int(ceil(hp)), int(mx)]


func hide_boss() -> void:
	_boss_box.visible = false


func flash_save() -> void:
	_save_t = 2.0


func _on_level(l: int) -> void:
	banner("УРОВЕНЬ %d" % l, "Новые очки характеристик (U) и навыков (K)")
	_snd("levelup")
	var w := get_node_or_null("/root/World")
	if w != null:
		w.call("hero_voice", "levelup")


# ---------------------------------------------------------------- ввод

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey or e is InputEventMouseButton) or not e.is_pressed() or e.is_echo():
		return
	if get_tree().paused and _open == "":
		return
	if e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_TAB and not get_tree().paused:
		if _open != "" or _dlg.visible:
			close_all()
		elif player != null and not bool(player.get("frozen")):
			toggle_window("artifacts")
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_ESCAPE and (_open != "" or _dlg.visible):
		close_all()
		get_viewport().set_input_as_handled()
		return
	var p := player
	if p == null or (bool(p.get("frozen")) and _open == "" and not _dlg.visible):
		return
	for pair: Array in [["ui_inventory", "inventory"], ["ui_stats", "stats"], ["ui_skills", "skills"], ["ui_quests", "quests"], ["ui_map", "map"]]:
		if e.is_action_pressed(pair[0]):
			toggle_window(pair[1])
			get_viewport().set_input_as_handled()
			return
	if _open != "" or _dlg.visible:
		return
	if e.is_action_pressed("potion_hp"):
		rpg.call("quick_potion", "p_hp")
		flash_hot(0)
	elif e.is_action_pressed("potion_sp"):
		rpg.call("quick_potion", "p_sp")
		flash_hot(1)
	else:
		for i in 3:
			if e.is_action_pressed("skill_%d" % (i + 1)):
				var w := get_node_or_null("/root/World")
				if w != null:
					w.call("use_skill", i)
				flash_hot(i + 2)


func _set_ui_mode(on: bool) -> void:
	if player != null and is_instance_valid(player):
		if on:
			if not player.has_meta("ui_frozen"):
				player.set_meta("ui_frozen", bool(player.get("frozen")))
			player.set("frozen", true)
		elif player.has_meta("ui_frozen"):
			player.set("frozen", bool(player.get_meta("ui_frozen")))
			player.remove_meta("ui_frozen")
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


func is_ui_open() -> bool:
	return _open != "" or _dlg.visible


func close_all() -> void:
	for k: String in _windows:
		(_windows[k] as Control).visible = false
	if _open != "":
		_snd("ui_close")
	_open = ""
	_dlg.visible = false
	_confirm.visible = false
	_set_ui_mode(false)


# ---------------------------------------------------------------- окна

func toggle_window(id: String, arg: String = "") -> void:
	if _open == id:
		close_all()
		return
	for k: String in _windows:
		(_windows[k] as Control).visible = false
	_dlg.visible = false
	if not _windows.has(id):
		_windows[id] = _make_window(id)
	_open = id
	if id == "shop":
		_shop_id = arg
	if id == "auction":
		rpg.call("auction_refresh")
	_sel = -1
	_sel_eq = ""
	_fill_window(id)
	(_windows[id] as Control).visible = true
	_snd("ui_open")
	_set_ui_mode(true)


const TITLES := {"inventory": "Инвентарь", "stats": "Характеристики", "skills": "Навыки", "quests": "Журнал заданий",
	"map": "Карта", "artifacts": "Артефакты и медальон", "shop": "Торговля", "smith": "Кузница", "auction": "Аукционный дом"}


func _make_window(id: String) -> Control:
	var w := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = PANEL_BG
	s.border_color = Color(0.85, 0.68, 0.36)
	s.set_border_width_all(2)
	s.set_corner_radius_all(8)
	s.set_content_margin_all(16)
	s.shadow_color = Color(0, 0, 0, 0.6)
	s.shadow_size = 16
	w.add_theme_stylebox_override("panel", s)
	w.anchor_left = 0.5
	w.anchor_right = 0.5
	w.anchor_top = 0.5
	w.anchor_bottom = 0.5
	var sz := Vector2(1040, 640) if id != "map" else Vector2(900, 700)
	w.offset_left = -sz.x * 0.5
	w.offset_right = sz.x * 0.5
	w.offset_top = -sz.y * 0.5
	w.offset_bottom = sz.y * 0.5
	w.visible = false
	root.add_child(w)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	w.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := _lbl(head, String(TITLES.get(id, id)), 26, GOLD, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.name = "Title"
	_btn(head, "✕ Закрыть (Esc)", close_all, 14)
	var body := VBoxContainer.new()
	body.name = "Body"
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	return w


func _body(id: String) -> VBoxContainer:
	var b := (_windows[id] as Control).find_child("Body", true, false) as VBoxContainer
	for c in b.get_children():
		c.queue_free()
	return b


func _fill_window(id: String) -> void:
	match id:
		"inventory": _fill_inventory()
		"stats": _fill_stats()
		"skills": _fill_skills()
		"quests": _fill_quests()
		"map": _fill_map()
		"artifacts": _fill_artifacts()
		"shop": _fill_shop()
		"smith": _fill_smith()
		"auction": _fill_auction()


func _scroll(parent: Node, minsize: Vector2) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = minsize
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(sc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	return v


# ---------------------------------------------------------------- иконки предметов

func _icon(id: String, n: int, up: int, size: float, cb: Callable, selected: bool = false) -> Button:
	var d := DB.item(id)
	var b := Button.new()
	b.custom_minimum_size = Vector2(size, size)
	b.focus_mode = Control.FOCUS_NONE
	var rc := DB.rarity_color(String(d.get("rarity", "common"))) if id != "" else Color(0.3, 0.3, 0.3)
	for st: String in ["normal", "hover", "pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.1, 0.09, 0.08, 0.95) if st == "normal" else Color(0.2, 0.16, 0.1)
		s.border_color = rc if not selected else Color(1, 1, 1)
		s.set_border_width_all(2 if not selected else 3)
		s.set_corner_radius_all(5)
		b.add_theme_stylebox_override(st, s)
	b.pressed.connect(cb)
	if id != "":
		var art := Control.new()
		art.set_anchors_preset(Control.PRESET_FULL_RECT)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.draw.connect(_draw_icon.bind(art, String(d.get("type", "")), String(d.get("slot", "")), rc, size))
		b.add_child(art)
		if n > 1:
			var l := _lbl(b, str(n), 12, Color(1, 1, 1), true)
			l.position = Vector2(size - 22, size - 20)
		if up > 0:
			var l2 := _lbl(b, "+%d" % up, 12, Color(0.6, 1, 0.6), true)
			l2.position = Vector2(3, 0)
		b.tooltip_text = String(d.get("name", id))
	return b


func _draw_icon(c: Control, type: String, slot: String, col: Color, s: float) -> void:
	var m := s * 0.5
	var k := s / 56.0
	var dark := col.darkened(0.5)
	match type:
		"weapon":
			c.draw_line(Vector2(14, 42) * k, Vector2(42, 14) * k, col, 5 * k)
			c.draw_line(Vector2(12, 32) * k, Vector2(24, 44) * k, dark.lightened(0.3), 4 * k)
			c.draw_circle(Vector2(12, 44) * k, 3.5 * k, dark)
		"armor":
			if slot == "helmet":
				c.draw_circle(Vector2(m, m + 2 * k), 15 * k, col)
				c.draw_rect(Rect2(Vector2(m - 15 * k, m + 2 * k), Vector2(30, 12) * k), dark)
			elif slot == "boots":
				c.draw_rect(Rect2(Vector2(18, 12) * k, Vector2(12, 24) * k), col)
				c.draw_rect(Rect2(Vector2(18, 32) * k, Vector2(22, 10) * k), col)
			elif slot == "ring":
				c.draw_arc(Vector2(m, m + 4 * k), 12 * k, 0, TAU, 24, col, 4 * k)
				c.draw_circle(Vector2(m, m - 9 * k), 5 * k, Color(1, 1, 1).lerp(col, 0.4))
			else:
				var pts := PackedVector2Array([Vector2(14, 14) * k, Vector2(42, 14) * k, Vector2(40, 34) * k, Vector2(28, 44) * k, Vector2(16, 34) * k])
				c.draw_colored_polygon(pts, col)
				c.draw_polyline(pts + PackedVector2Array([pts[0]]), dark, 2 * k)
		"potion":
			c.draw_rect(Rect2(Vector2(24, 10) * k, Vector2(8, 10) * k), Color(0.7, 0.6, 0.5))
			c.draw_circle(Vector2(m, 34 * k), 13 * k, Color(0.9, 0.2, 0.2) if col == DB.rarity_color("common") else col)
			c.draw_circle(Vector2(m - 4 * k, 30 * k), 3 * k, Color(1, 1, 1, 0.6))
		"artifact":
			c.draw_circle(Vector2(m, m), 16 * k, col.darkened(0.2))
			c.draw_circle(Vector2(m, m), 9 * k, Color(1, 1, 0.9))
		"quest":
			c.draw_rect(Rect2(Vector2(14, 12) * k, Vector2(28, 32) * k), Color(0.9, 0.82, 0.62))
			for i in 4:
				c.draw_line(Vector2(18, 18 + i * 6) * k, Vector2(38, 18 + i * 6) * k, Color(0.4, 0.3, 0.2), 1.5 * k)
			c.draw_circle(Vector2(40, 40) * k, 5 * k, col)
		_:
			var pts := PackedVector2Array([Vector2(m, 10 * k), Vector2(44 * k, m), Vector2(m, 46 * k), Vector2(12 * k, m)])
			c.draw_colored_polygon(pts, col)
			c.draw_line(Vector2(m, 10 * k), Vector2(m, 46 * k), col.lightened(0.4), 1.5 * k)


func _item_info(parent: Node, id: String, up: int, compare: bool) -> void:
	var d := DB.item(id)
	if d.is_empty():
		return
	var rar := String(d.get("rarity", "common"))
	_lbl(parent, String(d["name"]) + (" +%d" % up if up > 0 else ""), 20, DB.rarity_color(rar), true)
	var sub := "%s · %s" % [DB.TYPES.get(String(d.get("type", "")), ""), DB.RARITY[rar]["name"]]
	if d.has("slot"):
		sub += " · " + String(DB.SLOTS[String(d["slot"])])
	if d.has("cls"):
		sub += " · " + String(DB.CLASSES[String(d["cls"])]["title"])
	_lbl(parent, sub, 14, Color(0.8, 0.75, 0.65))
	if int(d.get("lvl", 1)) > 1:
		var ok := int(rpg.get("level")) >= int(d["lvl"])
		_lbl(parent, "Требуется уровень %d" % int(d["lvl"]), 14, Color(0.7, 1, 0.7) if ok else Color(1, 0.4, 0.35))
	var st: Dictionary = d.get("stats", {})
	var cmp: Dictionary = rpg.call("compare", id, up) if compare else {}
	for k: String in st:
		var v := float(st[k]) * ((1.0 + up * 0.12) if k in ["atk", "armor", "hp", "sp", "mpow"] else 1.0)
		var line := "+%d %s" % [int(round(v)), _stat_name(k)]
		if cmp.has(k) and absf(float(cmp[k])) >= 0.5:
			line += "  (%s%d)" % ["+" if float(cmp[k]) > 0 else "", int(round(float(cmp[k])))]
		_lbl(parent, line, 15, Color(0.75, 0.95, 1.0))
	if d.has("use"):
		_lbl(parent, "Использование: " + String(d.get("desc", "")), 14, Color(0.8, 1, 0.8))
	var desc := _lbl(parent, String(d.get("desc", "")) if not d.has("use") else "", 14, Color(0.9, 0.86, 0.75))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = 300
	var price := DB.sell_price(id, up)
	_lbl(parent, "Цена продажи: %d зол." % price if price > 0 else "Нельзя продать", 13, Color(1, 0.85, 0.4))


func _stat_name(k: String) -> String:
	if DB.STAT_NAMES.has(k):
		return String(DB.STAT_NAMES[k])
	return String(DB.BONUS_NAMES.get(k, k))


# ---------------------------------------------------------------- инвентарь

func _fill_inventory() -> void:
	var b := _body("inventory")
	var tabs := HBoxContainer.new()
	b.add_child(tabs)
	for e: Array in [["", "Все"]] + DB.TYPE_ORDER.map(func(t: String) -> Array: return [t, DB.TYPES[t]]):
		var bt := _btn(tabs, String(e[1]), func() -> void:
			_inv_filter = String(e[0])
			_sel = -1
			_fill_inventory(), 13)
		if _inv_filter == String(e[0]):
			bt.modulate = Color(1.3, 1.2, 0.8)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(sp)
	_btn(tabs, "Сортировать: тип", func() -> void: rpg.call("sort_inventory", "type"), 13)
	_btn(tabs, "по редкости", func() -> void: rpg.call("sort_inventory", "rarity"), 13)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.add_child(h)
	# экипировка
	var eq := VBoxContainer.new()
	eq.custom_minimum_size.x = 210
	h.add_child(eq)
	_lbl(eq, "Экипировка", 17, GOLD, true)
	var equipment: Dictionary = rpg.get("equipment")
	for slot: String in DB.SLOT_ORDER:
		var row := HBoxContainer.new()
		eq.add_child(row)
		var e: Dictionary = equipment.get(slot, {})
		var id := String(e.get("id", ""))
		row.add_child(_icon(id, 1, int(e.get("up", 0)), 46, func() -> void:
			_sel_eq = slot
			_sel = -1
			_fill_inventory(), _sel_eq == slot))
		var l := _lbl(row, "%s\n%s" % [DB.SLOTS[slot], DB.item_name(id) if id != "" else "— пусто —"], 13, DB.rarity_color(String(DB.item(id).get("rarity", "common"))) if id != "" else Color(0.6, 0.6, 0.6))
		l.custom_minimum_size.x = 150
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var d: Dictionary = rpg.call("derived")
	_lbl(eq, "\nАтака: %d   Броня: %d\nЗащита: %d%%   Крит: %d%%\nСила: %d" % [int(d["atk"]), int(d["armor"]), int(float(d["defense"]) * 100), int(float(d["crit"]) * 100), int(d["power"])], 14, Color(0.85, 0.9, 1.0))
	# сетка
	var mid := VBoxContainer.new()
	h.add_child(mid)
	var inv: Array = rpg.get("inventory")
	_lbl(mid, "Сумка: %d / %d ячеек      Золото: %d" % [inv.size(), DB.INVENTORY_SIZE, int(rpg.get("gold"))], 15, Color(0.95, 0.9, 0.8), true)
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	mid.add_child(grid)
	var shown := 0
	for i in inv.size():
		var e: Dictionary = inv[i]
		if _inv_filter != "" and String(DB.item(String(e["id"])).get("type", "")) != _inv_filter:
			continue
		var idx := i
		grid.add_child(_icon(String(e["id"]), int(e["n"]), int(e.get("up", 0)), 54, func() -> void:
			_sel = idx
			_sel_eq = ""
			_fill_inventory(), _sel == i))
		shown += 1
	for i in maxi(0, (DB.INVENTORY_SIZE if _inv_filter == "" else 16) - shown):
		var empty := Panel.new()
		empty.custom_minimum_size = Vector2(54, 54)
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.08, 0.07, 0.06, 0.7)
		s.set_corner_radius_all(5)
		empty.add_theme_stylebox_override("panel", s)
		grid.add_child(empty)
	# описание
	var info := VBoxContainer.new()
	info.custom_minimum_size.x = 300
	h.add_child(info)
	if _sel >= 0 and _sel < inv.size():
		var e: Dictionary = inv[_sel]
		var id := String(e["id"])
		_item_info(info, id, int(e.get("up", 0)), true)
		var bb := HBoxContainer.new()
		info.add_child(bb)
		var dd := DB.item(id)
		if dd.has("slot"):
			_btn(bb, "Надеть", func() -> void: rpg.call("equip", _sel))
		elif dd.has("use"):
			_btn(bb, "Использовать", func() -> void: rpg.call("use_item", _sel))
		if not dd.get("nosell", false):
			_btn(bb, "Выбросить", func() -> void:
				var idx := _sel
				ask("Выбросить «%s»?" % DB.item_name(id), func() -> void:
					rpg.call("remove_at", idx, int((rpg.get("inventory") as Array)[idx]["n"]))
					_sel = -1))
	elif _sel_eq != "" and equipment.has(_sel_eq):
		var e: Dictionary = equipment[_sel_eq]
		_item_info(info, String(e["id"]), int(e.get("up", 0)), false)
		_btn(info, "Снять", func() -> void:
			rpg.call("unequip", _sel_eq)
			_sel_eq = "")
	else:
		_lbl(info, "Выберите предмет, чтобы увидеть описание и сравнение с надетым.", 14, Color(0.75, 0.7, 0.62)).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


# ---------------------------------------------------------------- характеристики

func _fill_stats() -> void:
	var b := _body("stats")
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 30)
	b.add_child(h)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 470
	h.add_child(left)
	var cls := String(rpg.get("cls"))
	var cd: Dictionary = DB.CLASSES[cls]
	_lbl(left, "%s — уровень %d" % [cd["title"], int(rpg.get("level"))], 22, GOLD, true)
	_lbl(left, "Опыт: %d / %d" % [int(rpg.get("xp")), DB.xp_to_next(int(rpg.get("level")))], 15)
	_lbl(left, "Свободные очки характеристик: %d" % int(rpg.get("stat_points")), 17, Color(0.7, 1, 0.7) if int(rpg.get("stat_points")) > 0 else Color(0.8, 0.8, 0.8), true)
	var tot: Dictionary = rpg.call("total_stats")
	for k: String in DB.STAT_ORDER:
		var row := HBoxContainer.new()
		left.add_child(row)
		var n := _lbl(row, String(DB.STAT_NAMES[k]), 17, Color(0.95, 0.9, 0.8), true)
		n.custom_minimum_size.x = 190
		var v := _lbl(row, "%d" % int(rpg.get("stats")[k]) + (("  (+%d)" % (int(tot[k]) - int(rpg.get("stats")[k]))) if int(tot[k]) > int(rpg.get("stats")[k]) else ""), 17, Color(1, 1, 1), true)
		v.custom_minimum_size.x = 90
		var bt := _btn(row, "+", func() -> void: rpg.call("add_stat", k), 16, 40)
		bt.disabled = int(rpg.get("stat_points")) <= 0
		var hint := _lbl(left, "    " + String(DB.STAT_HINTS[k]), 13, Color(0.7, 0.68, 0.6))
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var right := VBoxContainer.new()
	h.add_child(right)
	var d: Dictionary = rpg.call("derived")
	_lbl(right, "Боевые параметры", 20, GOLD, true)
	for e: Array in [["Здоровье", "%d" % int(d["max_hp"])], ["Атака", "%d" % int(d["atk"])], ["Сила магии", "%d" % int(d["mpow"])],
			["Броня", "%d" % int(d["armor"])], ["Снижение урона", "%d%%" % int(float(d["defense"]) * 100)], ["Энергия", "%d" % int(d["sp"])],
			["Скорость", "%d%%" % int(float(d["speed"]) * 100)], ["Шанс крит. удара", "%d%%" % int(float(d["crit"]) * 100)], ["Общая сила", "%d" % int(d["power"])]]:
		var row := HBoxContainer.new()
		right.add_child(row)
		var a := _lbl(row, String(e[0]), 16)
		a.custom_minimum_size.x = 200
		_lbl(row, String(e[1]), 16, Color(0.75, 0.95, 1.0), true)
	var desc := _lbl(right, "\n" + String(cd["desc"]), 14, Color(0.85, 0.82, 0.72))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = 440
	_lbl(right, "\nВремя в пути: %d мин   Побеждено врагов: %d" % [int(float(rpg.get("playtime")) / 60.0), _total_kills()], 14, Color(0.75, 0.7, 0.62))


func _total_kills() -> int:
	var n := 0
	for k: String in (rpg.get("kills") as Dictionary):
		n += int(rpg.get("kills")[k])
	return n


# ---------------------------------------------------------------- навыки

func _fill_skills() -> void:
	var b := _body("skills")
	_lbl(b, "Очки навыков: %d   ·   Навыки на клавишах 3, 4, 5   ·   Ранг усиливает урон и лечение на 20%%" % int(rpg.get("skill_points")), 16, Color(0.7, 1, 0.7), true)
	var sk: Array = rpg.call("class_skills")
	for i in sk.size():
		var s: Dictionary = sk[i]
		var p := _panel(0.6, 12)
		p.mouse_filter = Control.MOUSE_FILTER_PASS
		b.add_child(p)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		p.add_child(row)
		var key := _lbl(row, str(i + 3), 34, GOLD, true)
		key.custom_minimum_size.x = 40
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(v)
		var rank := int(rpg.call("skill_rank", String(s["id"])))
		_lbl(v, "%s   (ранг %d/5)" % [s["name"], rank], 19, Color(1, 0.95, 0.8), true)
		var d := _lbl(v, String(s["desc"]), 14, Color(0.85, 0.82, 0.72))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_lbl(v, "Энергия: %d   Перезарядка: %.0f с   Открывается на %d уровне" % [int(s["cost"]), float(s["cd"]), int(s["unlock"])], 13, Color(0.7, 0.85, 1.0))
		var bt := _btn(row, "Изучить" if rank == 0 else "Улучшить", func() -> void:
			var r: String = rpg.call("learn_skill", String(s["id"]))
			if r != "":
				toast(r, Color(1, 0.5, 0.4))
			else:
				_snd("levelup"), 16, 130)
		bt.disabled = int(rpg.get("skill_points")) <= 0 or int(rpg.get("level")) < int(s["unlock"]) or rank >= 5
	var base := _lbl(b, "\nБазовые приёмы класса: ЛКМ — атака, ПКМ — блок/прицел, Q — особый приём, F — умение класса, Alt/C — уклон.", 14, Color(0.8, 0.75, 0.65))
	base.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


# ---------------------------------------------------------------- задания

func _fill_quests() -> void:
	var b := _body("quests")
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.add_child(h)
	var list := _scroll(h, Vector2(380, 520))
	var act: Array = rpg.call("active_quests")
	_lbl(list, DB.CHAPTERS.get(int(rpg.call("chapter")), ""), 14, Color(0.85, 0.75, 0.55), true).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl(list, "Активные", 18, GOLD, true)
	if _quest_sel == "" and not act.is_empty():
		_quest_sel = String(act[0])
	for qid: String in act:
		var qd: Dictionary = DB.QUESTS[qid]
		var bt := _btn(list, ("★ " if qd.get("main", false) else "") + String(qd["title"]), func() -> void:
			_quest_sel = qid
			_fill_quests(), 14, 360)
		bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if qid == _quest_sel:
			bt.modulate = Color(1.3, 1.2, 0.8)
	_lbl(list, "Выполненные", 18, GOLD, true)
	for qid: String in (rpg.get("quests") as Dictionary):
		if rpg.call("quest_done", qid):
			var bt := _btn(list, "✓ " + String(DB.QUESTS[qid]["title"]), func() -> void:
				_quest_sel = qid
				_fill_quests(), 13, 360)
			bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
			bt.modulate = Color(0.75, 0.75, 0.75)
	var det := VBoxContainer.new()
	det.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(det)
	if _quest_sel != "" and DB.QUESTS.has(_quest_sel):
		var qd: Dictionary = DB.QUESTS[_quest_sel]
		_lbl(det, String(qd["title"]), 24, GOLD, true)
		_lbl(det, String(DB.CHAPTERS.get(int(qd["chapter"]), "")) + (" · сюжетное" if qd.get("main", false) else " · дополнительное"), 13, Color(0.8, 0.72, 0.55))
		var dl := _lbl(det, String(qd["desc"]), 16, Color(0.92, 0.88, 0.78))
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size.x = 560
		_lbl(det, "\nЦели:", 17, GOLD, true)
		var objs: Array = qd["obj"]
		for i in objs.size():
			var done: bool = rpg.call("obj_done", _quest_sel, i) or rpg.call("quest_done", _quest_sel)
			_lbl(det, ("✓ " if done else "◦ ") + String(rpg.call("obj_progress_text", _quest_sel, i)), 15, Color(0.6, 0.9, 0.6) if done else Color(0.95, 0.92, 0.85))
		var r: Dictionary = qd.get("reward", {})
		var rw := "\nНаграда: %d опыта, %d золота" % [int(r.get("xp", 0)), int(r.get("gold", 0))]
		for it: String in r.get("items", []):
			rw += ", " + DB.item_name(it)
		if r.get("pet", false):
			rw += ", питомец"
		_lbl(det, rw, 15, Color(1, 0.85, 0.45)).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if rpg.call("quest_active", _quest_sel):
			_btn(det, "Отслеживать", func() -> void:
				rpg.set("tracked", _quest_sel)
				_refresh_quests()
				toast("Отслеживается: " + String(qd["title"])), 15)


# ---------------------------------------------------------------- карта

func _fill_map() -> void:
	var b := _body("map")
	var w := get_node_or_null("/root/World")
	var info: Dictionary = w.call("map_info") if w != null else {}
	_map_size = float(info.get("size", 2400.0))
	_map_center = info.get("center", Vector3.ZERO)
	_lbl(b, String(info.get("title", "")), 18, GOLD, true)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(600, 600)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(holder)
	if _map_vp == null:
		_map_vp = SubViewport.new()
		_map_vp.size = Vector2i(600, 600)
		_map_vp.positional_shadow_atlas_size = 0
		add_child(_map_vp)
		_map_cam = Camera3D.new()
		_map_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		_map_cam.rotation = Vector3(-PI * 0.5, 0, 0)
		_map_cam.far = 3000.0
		_map_vp.add_child(_map_cam)
	_map_cam.size = _map_size
	_map_cam.global_position = _map_center + Vector3(0, 1200, 0)
	_map_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var tr := TextureRect.new()
	tr.texture = _map_vp.get_texture()
	tr.size = Vector2(600, 600)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(tr)
	_map_marks = Control.new()
	_map_marks.size = Vector2(600, 600)
	_map_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_marks.draw.connect(_draw_map.bind(_map_marks, info))
	holder.add_child(_map_marks)
	_lbl(b, "■ порталы и подземелья   ● жители   ◆ цель задания   ○ зоны охоты (уровни)   ▲ вы", 13, Color(0.8, 0.75, 0.65))


func _draw_map(cv: Control, info: Dictionary) -> void:
	var px := 600.0
	var f := UIStyle.font(true)
	for z: Dictionary in info.get("zones", []):
		var q := _world_to_mini(z["pos"], _map_center, _map_size, px)
		var r := float(z["radius"]) / _map_size * px
		cv.draw_arc(q, maxf(r, 8.0), 0, TAU, 32, Color(1, 0.4, 0.3, 0.8), 2.0)
		var top := q + Vector2(-110, -maxf(r, 8.0) - 16)
		cv.draw_string_outline(f, top, String(z["name"]), HORIZONTAL_ALIGNMENT_CENTER, 220, 11, 4, Color(0, 0, 0, 0.85))
		cv.draw_string(f, top, String(z["name"]), HORIZONTAL_ALIGNMENT_CENTER, 220, 11, Color(1, 0.9, 0.8))
		cv.draw_string_outline(f, top + Vector2(0, 12), String(z["levels"]), HORIZONTAL_ALIGNMENT_CENTER, 220, 10, 4, Color(0, 0, 0, 0.85))
		cv.draw_string(f, top + Vector2(0, 12), String(z["levels"]), HORIZONTAL_ALIGNMENT_CENTER, 220, 10, Color(1, 0.7, 0.55))
	for poi in get_tree().get_nodes_in_group("map_poi"):
		var q := _world_to_mini((poi as Node3D).global_position, _map_center, _map_size, px)
		var col: Color = poi.get_meta("color", Color(0.6, 0.85, 1.0))
		cv.draw_rect(Rect2(q - Vector2(6, 6), Vector2(12, 12)), col)
		cv.draw_string_outline(f, q + Vector2(-100, 20), String(poi.get_meta("label", "")), HORIZONTAL_ALIGNMENT_CENTER, 200, 12, 4, Color(0, 0, 0, 0.85))
		cv.draw_string(f, q + Vector2(-100, 20), String(poi.get_meta("label", "")), HORIZONTAL_ALIGNMENT_CENTER, 200, 12, Color(1, 1, 1))
	for n in get_tree().get_nodes_in_group("npcs"):
		cv.draw_circle(_world_to_mini((n as Node3D).global_position, _map_center, _map_size, px), 3.0, Color(1, 0.9, 0.4))
	var tgt: Variant = _quest_target()
	if tgt is Vector3:
		var q := _world_to_mini(tgt, _map_center, _map_size, px)
		cv.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -9), q + Vector2(9, 0), q + Vector2(0, 9), q + Vector2(-9, 0)]), Color(1, 0.85, 0.1))
	var p3 := player as Node3D
	if p3 != null:
		var q := _world_to_mini(p3.global_position, _map_center, _map_size, px)
		cv.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -9), q + Vector2(7, 7), q + Vector2(-7, 7)]), Color(1, 1, 1))
		cv.draw_arc(q, 11, 0, TAU, 20, Color(0, 0, 0), 2)


# ---------------------------------------------------------------- артефакты

func _fill_artifacts() -> void:
	var b := _body("artifacts")
	var arts: Dictionary = gs.get("ARTIFACTS")
	for id: String in gs.get("ORDER"):
		var a: Dictionary = arts[id]
		var d := DB.item(id)
		var p := _panel(0.6, 12)
		b.add_child(p)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		p.add_child(row)
		var has: bool = gs.call("has_artifact", id)
		row.add_child(_icon(id if has else "", 1, 0, 64, func() -> void: pass))
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(v)
		_lbl(v, "%s — %s" % [d["name"], d.get("en", "")], 20, (a["color"] as Color) if has else Color(0.6, 0.6, 0.6), true)
		var st := "Вставлен во Врата Вечности" if gs.call("is_inserted", id) else ("У вас" if has else "Хранит: %s (%s)" % [a["boss_name"], a["island"]])
		_lbl(v, st, 15, Color(0.85, 0.95, 0.8) if has else Color(0.85, 0.75, 0.6))
		if has:
			var l := _lbl(v, String(d.get("desc", "")), 14, Color(0.9, 0.86, 0.76))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var stage := int(gs.call("get_flag", "medallion_stage", 0))
	var names := ["спит", "пробуждается (видение)", "светится (летопись пепла)", "сияет (архив льда)", "полностью пробуждён"]
	var mp := _panel(0.6, 12)
	b.add_child(mp)
	var mv := VBoxContainer.new()
	mp.add_child(mv)
	_lbl(mv, "Медальон AURELION — " + String(names[clampi(stage, 0, 4)]), 19, GOLD, true)
	var lore := ["Старый семейный медальон: солнце, пламя и снежинка в одном круге.",
		"Видение: три стража в золотом свете запечатывают тёмную фигуру.",
		"Летопись пепла: стражи рода AURELION — Огонь, Природа и Лёд — заточили четвёртого, Азрака.",
		"Архив льда: души стражей стали печатями. Азрак был их братом.",
		"Ты — последний наследник рода AURELION. Печати отзываются на твою кровь."]
	for i in mini(stage + 1, 5):
		var l := _lbl(mv, "• " + String(lore[i]), 14, Color(0.9, 0.86, 0.76))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


# ---------------------------------------------------------------- магазин

func _fill_shop() -> void:
	var b := _body("shop")
	_lbl(b, "Золото: %d" % int(rpg.get("gold")), 18, Color(1, 0.85, 0.35), true)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.add_child(h)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 500
	h.add_child(left)
	_lbl(left, "Товары торговца", 18, GOLD, true)
	var lst := _scroll(left, Vector2(500, 500))
	for id: String in DB.SHOPS.get(_shop_id, []):
		var d := DB.item(id)
		var row := HBoxContainer.new()
		lst.add_child(row)
		row.add_child(_icon(id, 1, 0, 40, func() -> void: pass))
		var l := _lbl(row, "%s\n%s" % [d["name"], _short_stats(id)], 14, DB.rarity_color(String(d.get("rarity", "common"))))
		l.custom_minimum_size.x = 260
		_lbl(row, "%d зол." % int(d["price"]), 15, Color(1, 0.85, 0.35), true).custom_minimum_size.x = 80
		var bt := _btn(row, "Купить", func() -> void:
			var price := int(d["price"])
			var go := func() -> void:
				var r: String = rpg.call("buy", id, 1)
				if r != "":
					toast(r, Color(1, 0.5, 0.4))
			if price >= 200:
				ask("Купить «%s» за %d золота?" % [d["name"], price], go)
			else:
				go.call(), 14)
		bt.disabled = int(rpg.get("gold")) < int(d["price"])
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 460
	h.add_child(right)
	_lbl(right, "Продать из сумки", 18, GOLD, true)
	var lst2 := _scroll(right, Vector2(460, 500))
	var inv: Array = rpg.get("inventory")
	for i in inv.size():
		var e: Dictionary = inv[i]
		var id := String(e["id"])
		var price := DB.sell_price(id, int(e.get("up", 0)))
		if price <= 0:
			continue
		var row := HBoxContainer.new()
		lst2.add_child(row)
		row.add_child(_icon(id, int(e["n"]), int(e.get("up", 0)), 40, func() -> void: pass))
		var l := _lbl(row, DB.item_name(id) + (" ×%d" % int(e["n"]) if int(e["n"]) > 1 else ""), 14, DB.rarity_color(String(DB.item(id).get("rarity", "common"))))
		l.custom_minimum_size.x = 220
		_lbl(row, "%d" % price, 14, Color(1, 0.85, 0.35), true).custom_minimum_size.x = 50
		var idx := i
		_btn(row, "Продать", func() -> void:
			var rar := String(DB.item(id).get("rarity", "common"))
			var go := func() -> void: rpg.call("sell", idx, 1)
			if DB.RARITY_ORDER.find(rar) >= 2 or (rpg.get("equipment") as Dictionary).is_empty() == false and DB.item(id).has("slot") and price > 150:
				ask("Продать «%s» за %d золота?" % [DB.item_name(id), price], go)
			else:
				go.call(), 13)
		if int(e["n"]) > 1:
			_btn(row, "Все", func() -> void: rpg.call("sell", idx, int(e["n"])), 13)


func _short_stats(id: String) -> String:
	var d := DB.item(id)
	var parts: Array = []
	for k: String in (d.get("stats", {}) as Dictionary):
		parts.append("+%d %s" % [int(d["stats"][k]), _stat_name(k)])
	if d.has("use"):
		return String(d.get("desc", ""))
	if int(d.get("lvl", 1)) > 1:
		parts.append("ур. %d" % int(d["lvl"]))
	return ", ".join(parts)


# ---------------------------------------------------------------- кузница

func _fill_smith() -> void:
	var b := _body("smith")
	_lbl(b, "Золото: %d   ·   Улучшение повышает атаку/броню/здоровье предмета на 12%% за уровень (до +%d). После +5 возможна неудача — предмет не ломается." % [int(rpg.get("gold")), DB.MAX_UPGRADE], 14, Color(0.95, 0.88, 0.7)).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	b.add_child(h)
	var lst := _scroll(h, Vector2(470, 500))
	var equipment: Dictionary = rpg.get("equipment")
	for slot: String in DB.SLOT_ORDER:
		if equipment.has(slot):
			var e: Dictionary = equipment[slot]
			_smith_row(lst, String(e["id"]), int(e.get("up", 0)), "eq", slot, "(надето) ")
	var inv: Array = rpg.get("inventory")
	for i in inv.size():
		var e: Dictionary = inv[i]
		if DB.item(String(e["id"])).has("slot"):
			_smith_row(lst, String(e["id"]), int(e.get("up", 0)), "inv", str(i), "")
	var det := VBoxContainer.new()
	det.custom_minimum_size.x = 460
	h.add_child(det)
	var where := String(_smith_sel[0])
	if where == "":
		_lbl(det, "Выберите предмет слева.", 15, Color(0.8, 0.75, 0.65))
		return
	var e: Dictionary = {}
	if where == "eq":
		e = equipment.get(String(_smith_sel[1]), {})
	else:
		var i := int(_smith_sel[1])
		if i >= 0 and i < inv.size():
			e = inv[i]
	if e.is_empty():
		_smith_sel = ["", -1]
		return
	var id := String(e["id"])
	var up := int(e.get("up", 0))
	_item_info(det, id, up, false)
	if up >= DB.MAX_UPGRADE:
		_lbl(det, "Улучшено до предела.", 16, Color(0.7, 1, 0.7), true)
		return
	var cost: Array = DB.upgrade_cost(id, up)
	_lbl(det, "\nУлучшение до +%d" % (up + 1), 18, GOLD, true)
	_lbl(det, "Золото: %d (есть %d)" % [int(cost[0]), int(rpg.get("gold"))], 15, Color(0.7, 1, 0.7) if int(rpg.get("gold")) >= int(cost[0]) else Color(1, 0.45, 0.4))
	var mats: Dictionary = cost[1]
	for m: String in mats:
		var have := int(rpg.call("count", m))
		_lbl(det, "%s: %d / %d" % [DB.item_name(m), have, int(mats[m])], 15, Color(0.7, 1, 0.7) if have >= int(mats[m]) else Color(1, 0.45, 0.4))
	_lbl(det, "Шанс успеха: %d%%" % int(DB.upgrade_chance(up) * 100), 15, Color(0.85, 0.9, 1.0))
	_btn(det, "Улучшить", func() -> void:
		var key: Variant = String(_smith_sel[1]) if where == "eq" else int(_smith_sel[1])
		var r: String = rpg.call("upgrade", where, key)
		if r == "fail":
			toast("Металл треснул в горне… Улучшение не удалось (материалы потрачены).", Color(1, 0.55, 0.4))
		elif r != "":
			toast(r, Color(1, 0.5, 0.4))
		else:
			toast("Улучшено: %s +%d!" % [DB.item_name(id), up + 1], Color(0.7, 1, 0.6))
			var w := get_node_or_null("/root/World")
			if w != null:
				w.call("smith_fx"), 18, 200)


func _smith_row(lst: VBoxContainer, id: String, up: int, where: String, key: String, pre: String) -> void:
	var row := HBoxContainer.new()
	lst.add_child(row)
	var sel := String(_smith_sel[0]) == where and String(_smith_sel[1]) == key
	row.add_child(_icon(id, 1, up, 40, func() -> void:
		_smith_sel = [where, key]
		_fill_smith(), sel))
	var bt := _btn(row, pre + DB.item_name(id) + (" +%d" % up if up > 0 else ""), func() -> void:
		_smith_sel = [where, key]
		_fill_smith(), 14, 380)
	bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if sel:
		bt.modulate = Color(1.3, 1.2, 0.8)


# ---------------------------------------------------------------- аукцион

func _fill_auction() -> void:
	var b := _body("auction")
	var tabs := HBoxContainer.new()
	b.add_child(tabs)
	for e: Array in [["buy", "Купить"], ["mine", "Мои лоты"], ["sell", "Выставить товар"]]:
		var bt := _btn(tabs, String(e[1]), func() -> void:
			_auc_tab = String(e[0])
			_auc_sel = -1
			_fill_auction(), 15)
		if _auc_tab == String(e[0]):
			bt.modulate = Color(1.3, 1.2, 0.8)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(sp)
	_lbl(tabs, "Золото: %d" % int(rpg.get("gold")), 16, Color(1, 0.85, 0.35), true)
	var note := _lbl(b, "Аукцион ведут торговцы-NPC разных островов: лоты обновляются каждые 10 минут, ваши товары покупают, если цена близка к рыночной. Комиссия 5%, залог 2%.", 13, Color(0.75, 0.7, 0.62))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var lst := _scroll(b, Vector2(980, 470))
	match _auc_tab:
		"buy":
			var lots: Array = rpg.get("auction")["market"]
			if lots.is_empty():
				_lbl(lst, "Лотов пока нет.", 15)
			for i in lots.size():
				var l: Dictionary = lots[i]
				var row := HBoxContainer.new()
				lst.add_child(row)
				row.add_child(_icon(String(l["id"]), int(l["n"]), 0, 40, func() -> void: pass))
				var a := _lbl(row, "%s ×%d\n%s" % [DB.item_name(String(l["id"])), int(l["n"]), _short_stats(String(l["id"]))], 14, DB.rarity_color(String(DB.item(String(l["id"])).get("rarity", "common"))))
				a.custom_minimum_size.x = 420
				_lbl(row, String(l["seller"]), 14, Color(0.8, 0.8, 0.9)).custom_minimum_size.x = 200
				_lbl(row, "%d зол." % int(l["price"]), 15, Color(1, 0.85, 0.35), true).custom_minimum_size.x = 100
				var idx := i
				var bt := _btn(row, "Выкупить", func() -> void:
					ask("Выкупить лот «%s» ×%d за %d золота?" % [DB.item_name(String(l["id"])), int(l["n"]), int(l["price"])], func() -> void:
						var r: String = rpg.call("auction_buy", idx)
						if r != "":
							toast(r, Color(1, 0.5, 0.4))), 14)
				bt.disabled = int(rpg.get("gold")) < int(l["price"])
		"mine":
			var mine: Array = rpg.get("auction")["mine"]
			if mine.is_empty():
				_lbl(lst, "У вас нет выставленных лотов.", 15)
			for i in mine.size():
				var l: Dictionary = mine[i]
				var row := HBoxContainer.new()
				lst.add_child(row)
				row.add_child(_icon(String(l["id"]), int(l["n"]), int(l.get("up", 0)), 40, func() -> void: pass))
				_lbl(row, "%s ×%d" % [DB.item_name(String(l["id"])), int(l["n"])], 15).custom_minimum_size.x = 420
				_lbl(row, "%d зол." % int(l["price"]), 15, Color(1, 0.85, 0.35), true).custom_minimum_size.x = 120
				var idx := i
				_btn(row, "Снять с торгов", func() -> void:
					var r: String = rpg.call("auction_cancel", idx)
					if r != "":
						toast(r, Color(1, 0.5, 0.4)), 14)
		"sell":
			var inv: Array = rpg.get("inventory")
			var h := HBoxContainer.new()
			lst.add_child(h)
			var grid := GridContainer.new()
			grid.columns = 8
			h.add_child(grid)
			for i in inv.size():
				var e: Dictionary = inv[i]
				if DB.item(String(e["id"])).get("nosell", false):
					continue
				var idx := i
				grid.add_child(_icon(String(e["id"]), int(e["n"]), int(e.get("up", 0)), 50, func() -> void:
					_auc_sel = idx
					_fill_auction(), _auc_sel == i))
			var det := VBoxContainer.new()
			det.custom_minimum_size.x = 420
			h.add_child(det)
			if _auc_sel >= 0 and _auc_sel < inv.size():
				var e: Dictionary = inv[_auc_sel]
				var id := String(e["id"])
				_item_info(det, id, int(e.get("up", 0)), false)
				var fair := int(DB.item(id).get("price", 10))
				_lbl(det, "Рыночная цена за штуку: ~%d зол." % fair, 14, Color(0.85, 0.9, 1.0))
				var qn := SpinBox.new()
				qn.min_value = 1
				qn.max_value = int(e["n"])
				qn.value = int(e["n"])
				qn.prefix = "Кол-во:"
				det.add_child(qn)
				var pr := SpinBox.new()
				pr.min_value = 1
				pr.max_value = 999999
				pr.value = fair * int(e["n"])
				pr.prefix = "Цена:"
				pr.suffix = "зол."
				det.add_child(pr)
				qn.value_changed.connect(func(v: float) -> void: pr.value = fair * int(v))
				var idx := _auc_sel
				_btn(det, "Выставить лот", func() -> void:
					var r: String = rpg.call("auction_list", idx, int(qn.value), int(pr.value))
					if r != "":
						toast(r, Color(1, 0.5, 0.4))
					else:
						toast("Лот выставлен на аукцион.", Color(0.7, 1, 0.6))
						_auc_sel = -1, 16)
			else:
				_lbl(det, "Выберите предмет из сумки.", 15, Color(0.8, 0.75, 0.65))


# ---------------------------------------------------------------- подтверждение

func _build_confirm() -> void:
	_confirm = _panel(0.95, 20)
	_confirm.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirm.anchor_left = 0.5
	_confirm.anchor_right = 0.5
	_confirm.anchor_top = 0.5
	_confirm.anchor_bottom = 0.5
	_confirm.offset_left = -230
	_confirm.offset_right = 230
	_confirm.offset_top = -80
	_confirm.visible = false
	_confirm.z_index = 10
	root.add_child(_confirm)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	_confirm.add_child(v)
	_confirm_lbl = _lbl(v, "", 18, Color(1, 0.95, 0.85), true)
	_confirm_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_lbl.custom_minimum_size.x = 420
	_confirm_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 20)
	v.add_child(h)
	_btn(h, "Да", func() -> void:
		_confirm.visible = false
		if _confirm_cb.is_valid():
			_confirm_cb.call(), 17, 120)
	_btn(h, "Отмена", func() -> void: _confirm.visible = false, 17, 120)


func ask(text: String, cb: Callable) -> void:
	_confirm_lbl.text = text
	_confirm_cb = cb
	_confirm.visible = true


# ---------------------------------------------------------------- диалог

func _build_dialogue() -> void:
	_dlg = _panel(0.9, 18)
	_dlg.mouse_filter = Control.MOUSE_FILTER_STOP
	_dlg.anchor_left = 0.5
	_dlg.anchor_right = 0.5
	_dlg.anchor_top = 1.0
	_dlg.anchor_bottom = 1.0
	_dlg.offset_left = -480
	_dlg.offset_right = 480
	_dlg.offset_top = -330
	_dlg.offset_bottom = -110
	_dlg.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_dlg.visible = false
	root.add_child(_dlg)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_dlg.add_child(v)
	_dlg_name = _lbl(v, "", 22, GOLD, true)
	_dlg_text = _lbl(v, "", 18, Color(0.97, 0.94, 0.88))
	_dlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_text.custom_minimum_size.x = 920
	_dlg_opts = VBoxContainer.new()
	_dlg_opts.add_theme_constant_override("separation", 4)
	v.add_child(_dlg_opts)


func open_dialogue(id: String, npc: Node) -> void:
	_dlg_id = id
	_dlg_npc = npc
	var d := Dialogue.build(id, rpg, gs)
	# разговор засчитывается в задания уже после того, как реплика составлена
	rpg.call("quest_event", "talk", id)
	_show_dialogue(d)
	var vid := String(d.get("voice", ""))
	if vid != "" and not _voiced.has(id) and au != null:
		_voiced[id] = true
		au.call("say", vid, String(d["name"]))
	_set_ui_mode(true)


## Произвольный диалог-выбор (портал и т. п.): {name, text, options [[текст, действие, аргумент]]}.
func show_custom(d: Dictionary) -> void:
	_dlg_id = ""
	_dlg_npc = null
	_show_dialogue(d)
	_set_ui_mode(true)


func _show_dialogue(d: Dictionary) -> void:
	for k: String in _windows:
		(_windows[k] as Control).visible = false
	_open = ""
	_dlg.visible = true
	_dlg_name.text = String(d["name"])
	_dlg_text.text = String(d["text"])
	for c in _dlg_opts.get_children():
		c.queue_free()
	var i := 1
	for o: Array in d["options"]:
		var bt := _btn(_dlg_opts, "%d. %s" % [i, o[0]], _dlg_action.bind(String(o[1]), String(o[2])), 16)
		bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
		i += 1
	if _dlg_npc != null and is_instance_valid(_dlg_npc) and _dlg_npc.has_method("keep_talking"):
		_dlg_npc.call("keep_talking", 4.0)


func _dlg_action(act: String, arg: String) -> void:
	match act:
		"close":
			close_all()
		"say":
			_dlg_text.text = arg
		"quest":
			rpg.call("start_quest", arg)
			var w := get_node_or_null("/root/World")
			if w != null:
				w.call("on_quest_started", arg)
			_show_dialogue(Dialogue.build(_dlg_id, rpg, gs))
		"shop":
			_dlg.visible = false
			toggle_window("shop", arg)
		"smith":
			_dlg.visible = false
			_smith_sel = ["", -1]
			toggle_window("smith")
		"auction":
			_dlg.visible = false
			toggle_window("auction")
		"license":
			if not bool(gs.call("get_flag", "license", false)):
				gs.call("set_flag", "license", true)
				rpg.call("add_item", "q_license", 1)
				rpg.call("check_quests")
				_snd("quest_done")
			_show_dialogue(Dialogue.build(_dlg_id, rpg, gs))
		"rest":
			rpg.call("heal_player", 99999.0)
			if player != null:
				player.set("stamina", float(player.get("max_stamina")))
			_snd("heal")
			_dlg_text.text = "Раны затянулись, силы вернулись. Береги себя."
		"travel":
			var w := get_node_or_null("/root/World")
			if w != null:
				w.call("travel_to", arg)
		"pup_give":
			close_all()
			var w := get_node_or_null("/root/World")
			if w != null:
				w.call("puppy_reunion")

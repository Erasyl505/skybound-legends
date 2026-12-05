extends Node3D
## Великие запечатанные врата (вход к финальному боссу). Перед вратами — три алтаря-гнезда:
## Камень (Сердце Колосса), Огонь (Ядро Магма-Тирана), Лёд (Сердце Ледяного Йети).
## У гнезда: E — вставить подходящий артефакт, 1/2/3 — попробовать вставить конкретный артефакт из сумки
## (неподходящий гнездо отвергнет). Порядок любой. Врата помнят вставленные артефакты (GameState).
## Когда вставлены все три: гнёзда вспыхивают, три потока энергии бегут к вратам, врата дрожат,
## символы загораются, цепи ползут вверх, засовы отходят, створки медленно открываются и изнутри бьёт свет.
##
## Узлы: Sockets/<id> (Glow, Light, Holder, Ring, Stream — дети-сегменты загораются по очереди, Emblem — знак на вратах),
## LeafL, LeafR (meta "dir"), Chains (дети поднимаются), Locks (дети отъезжают; meta "dir"), Symbols (дети загораются),
## InnerLight (OmniLight3D), Beam (свет изнутри), Portal (scene_portal.gd), CamView (Marker3D для облёта),
## ArtifactScenes (meta с путями к сценам моделей артефактов).

signal opened

@export var reach := 3.4
@export var open_time := 6.0
@export var view_reach := 22.0

var state := "sealed"
var _t := 0.0
var _keys_was := {}
var _flow := {}
var _cam: Camera3D
var _prev_cam: Camera3D
var _chain_y := {}
var _lock_x := {}
var _beam_energy := 0.0
var _symbols_lit := 0.0

const ITEMS := ["heart_colossus", "core_magma_tyrant", "heart_frost_yeti"]
const TONES := {"heart_colossus": 196.0, "core_magma_tyrant": 261.6, "heart_frost_yeti": 392.0}


func _gs() -> Node:
	return get_node_or_null("/root/GameState")


func _rt() -> Node:
	return get_tree().get_first_node_in_group("volcano_dungeon")


func _ready() -> void:
	for c in _kids("Chains"):
		_chain_y[c] = c.position.y
	for c in _kids("Locks"):
		_lock_x[c] = c.position
	_set_portal(false)
	var gs := _gs()
	for id: String in ITEMS:
		var lit: bool = gs != null and bool(gs.call("is_inserted", id))
		_light_socket(id, lit, true)
	_set_symbols(0.0)
	_set_leaves(0.0)
	_set_beam(0.0)
	if gs != null and gs.get("gate_open"):
		_finish_open(true)
	elif gs != null and gs.call("all_inserted"):
		# все три вставлены, но открытие было прервано — доиграть его
		call_deferred("_begin_opening")


func _kids(path: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var n := get_node_or_null(path)
	if n != null:
		for c in n.get_children():
			if c is Node3D:
				out.append(c)
	return out


func _socket(id: String) -> Node3D:
	return get_node_or_null("Sockets/" + id) as Node3D


# ---------------------------------------------------------------- взаимодействие

func _process(delta: float) -> void:
	_update_flows(delta)
	match state:
		"sealed":
			_interact()
		"opening":
			_opening(delta)
		"open":
			pass


func _interact() -> void:
	var rt := _rt()
	var gs := _gs()
	var pl: Node3D = rt.call("player") if rt != null else null
	if pl == null or gs == null:
		return
	var best := ""
	var bd := reach
	for id: String in ITEMS:
		var s := _socket(id)
		if s == null:
			continue
		var d := pl.global_position.distance_to(s.global_position)
		if d < bd:
			bd = d
			best = id
	var keys := {
		"e": Input.is_physical_key_pressed(KEY_E),
		"1": Input.is_physical_key_pressed(KEY_1),
		"2": Input.is_physical_key_pressed(KEY_2),
		"3": Input.is_physical_key_pressed(KEY_3),
	}
	if best != "":
		gs.call("prompt", _socket_prompt(best))
		if keys["e"] and not _keys_was.get("e", false):
			try_insert(best, best)
		for i in 3:
			var k := str(i + 1)
			if keys[k] and not _keys_was.get(k, false):
				try_insert(best, ITEMS[i])
	elif pl.global_position.distance_to(global_position) < view_reach:
		gs.call("prompt", _gate_status())
	_keys_was = keys


func _socket_prompt(id: String) -> String:
	var gs := _gs()
	var a: Dictionary = gs.get("ARTIFACTS")[id]
	var head := "Гнездо «%s» — нужен артефакт: %s." % [a["symbol"], a["name"]]
	if gs.call("is_inserted", id):
		return head + "\nАртефакт уже вставлен."
	if gs.call("has_artifact", id):
		return head + "\nE — вставить %s.   1/2/3 — выбрать другой артефакт из сумки." % a["name"]
	return head + "\nУ вас его нет. Его хранит %s (%s)." % [a["boss_name"], a["island"]]


func _gate_status() -> String:
	var gs := _gs()
	var parts := PackedStringArray()
	for id: String in ITEMS:
		var a: Dictionary = gs.get("ARTIFACTS")[id]
		var st := "вставлен" if gs.call("is_inserted", id) else ("есть в сумке" if gs.call("has_artifact", id) else "нет")
		parts.append("%s — %s" % [a["symbol"], st])
	return "Великие врата запечатаны. Три гнезда ждут три легендарных артефакта.\n" + "   ·   ".join(parts)


## Попытка вставить предмет item в гнездо socket. Возвращает ответ GameState: ok / wrong / missing / done.
func try_insert(socket_id: String, item_id: String) -> String:
	var gs := _gs()
	if gs == null or state != "sealed":
		return "busy"
	var r: String = gs.call("insert_artifact", socket_id, item_id)
	var a: Dictionary = gs.get("ARTIFACTS")[socket_id]
	var rt := _rt()
	var Sfx = load("res://game/scripts/sfx.gd")
	match r:
		"ok":
			_light_socket(socket_id, true, false)
			Sfx.play(_socket(socket_id), Sfx.tone(TONES[socket_id], 1.6), 2.0)
			if rt != null:
				rt.call("shake", 0.25, 0.6)
				rt.call("toast", "%s вошло в гнездо «%s». Энергия устремилась к вратам." % [a["name"], a["symbol"]], 4.0)
			if gs.call("all_inserted"):
				_begin_opening()
		"wrong":
			var it_name: String = gs.call("artifact_name", item_id)
			var msg := "Гнездо «%s» отвергает %s. Сюда подходит только %s." % [a["symbol"], it_name, a["name"]]
			if not gs.call("has_artifact", item_id):
				msg = "У вас нет артефакта «%s»." % it_name
			gs.call("notify", msg, 3.5)
			Sfx.play(_socket(socket_id), Sfx.tone(110.0, 0.5, [1.0, 0.8], 0.4), -2.0)
		"missing":
			gs.call("notify", "Нужно %s. Победите: %s (%s)." % [a["name"], a["boss_name"], a["island"]], 4.0)
			Sfx.play(_socket(socket_id), Sfx.tone(110.0, 0.5, [1.0, 0.8], 0.4), -2.0)
		"done":
			gs.call("notify", "%s уже в гнезде." % a["name"], 2.5)
	return r


# ---------------------------------------------------------------- визуальные состояния

func _light_socket(id: String, on: bool, instant: bool) -> void:
	var s := _socket(id)
	if s == null:
		return
	var glow := s.get_node_or_null("Glow") as Node3D
	if glow != null:
		glow.visible = on
	var l := s.get_node_or_null("Light") as OmniLight3D
	if l != null:
		l.visible = on
	var holder := s.get_node_or_null("Holder") as Node3D
	if holder != null:
		if on and holder.get_child_count() == 0 and s.has_meta("artifact_scene"):
			var ps := load(String(s.get_meta("artifact_scene"))) as PackedScene
			if ps != null:
				var v := ps.instantiate() as Node3D
				holder.add_child(v)
				if not instant:
					v.position.y = 2.2
		holder.visible = on
	var em := get_node_or_null("Emblems/" + id) as Node3D
	if em != null:
		em.visible = on and instant
	if on:
		_flow[id] = 1.0 if instant else 0.0


func _update_flows(delta: float) -> void:
	for id: String in _flow.keys():
		var k: float = _flow[id]
		var s := _socket(id)
		if s == null:
			continue
		var holder := s.get_node_or_null("Holder") as Node3D
		if holder != null and holder.get_child_count() > 0:
			var v := holder.get_child(0) as Node3D
			v.position.y = move_toward(v.position.y, 0.0, delta * 1.6)
		if k < 1.0:
			k = minf(1.0, k + delta / 2.2)
			_flow[id] = k
		var stream := s.get_node_or_null("Stream")
		if stream != null:
			var n := stream.get_child_count()
			for i in n:
				(stream.get_child(i) as Node3D).visible = float(i + 1) / n <= k
		if k >= 1.0:
			var em := get_node_or_null("Emblems/" + id) as Node3D
			if em != null:
				em.visible = true


func _set_symbols(k: float) -> void:
	var syms := _kids("Symbols")
	for i in syms.size():
		syms[i].visible = float(i) / maxf(1.0, syms.size()) < k


func _set_leaves(k: float) -> void:
	var e := k * k * (3.0 - 2.0 * k)
	for n in ["LeafL", "LeafR"]:
		var leaf := get_node_or_null(n) as Node3D
		if leaf != null:
			leaf.rotation.y = deg_to_rad(78.0) * e * float(leaf.get_meta("dir", 1.0))


func _set_beam(k: float) -> void:
	var il := get_node_or_null("InnerLight") as OmniLight3D
	if il != null:
		il.visible = k > 0.01
		il.light_energy = 6.0 * k
	var b := get_node_or_null("Beam") as Node3D
	if b != null:
		b.visible = k > 0.01
		b.scale = Vector3(1.0, 1.0, maxf(0.01, k))


func _set_portal(on: bool) -> void:
	var p := get_node_or_null("Portal")
	if p != null:
		p.set("enabled", on)
	var seal := get_node_or_null("Seal") as StaticBody3D
	if seal != null:
		for c in seal.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).disabled = on


# ---------------------------------------------------------------- открытие

func _begin_opening() -> void:
	if state != "sealed":
		return
	state = "opening"
	_t = 0.0
	var rt := _rt()
	var pl: Node = rt.call("player") if rt != null else null
	var view := get_node_or_null("CamView") as Node3D
	if view != null and pl != null:
		_prev_cam = get_viewport().get_camera_3d()
		_cam = Camera3D.new()
		_cam.name = "GateCamera"
		_cam.far = 3000.0
		add_child(_cam)
		_cam.global_transform = view.global_transform
		_cam.make_current()
		pl.set_physics_process(false)
	if rt != null:
		rt.call("toast", "Три артефакта пробудили врата!", 4.0)
	var Sfx = load("res://game/scripts/sfx.gd")
	Sfx.play(self, Sfx.rumble(open_time + 5.0, 0.7), 2.0)


func _opening(delta: float) -> void:
	_t += delta
	var rt := _rt()
	# 1. гнёзда вспыхивают
	for id: String in ITEMS:
		var s := _socket(id)
		if s == null:
			continue
		var l := s.get_node_or_null("Light") as OmniLight3D
		if l != null:
			l.light_energy = 3.0 + 4.0 * maxf(0.0, 1.0 - absf(_t - 0.8))
	# 2. потоки энергии (уже горят), 3. врата дрожат
	if _t > 1.2 and _t < 4.5 and rt != null and fmod(_t, 0.4) < delta:
		rt.call("shake", 0.3, 0.45)
	for n in ["LeafL", "LeafR"]:
		var leaf := get_node_or_null(n) as Node3D
		if leaf != null and _t > 1.2 and _t < 4.5:
			leaf.position.x = float(leaf.get_meta("x0", leaf.position.x)) + sin(_t * 61.0) * 0.03
			if not leaf.has_meta("x0"):
				leaf.set_meta("x0", leaf.position.x)
	# 4. символы загораются по всему проёму
	_set_symbols(clampf((_t - 1.8) / 1.8, 0.0, 1.0))
	# 5. цепи ползут вверх
	var ck := clampf((_t - 2.8) / 2.4, 0.0, 1.0)
	for c in _kids("Chains"):
		c.position.y = float(_chain_y[c]) + ck * 6.0
	# 6. засовы отходят
	var lk := clampf((_t - 4.0) / 1.2, 0.0, 1.0)
	for c in _kids("Locks"):
		var p0: Vector3 = _lock_x[c]
		c.position = p0 + Vector3(float(c.get_meta("dir", 1.0)) * 3.2 * lk, 0, 0)
	if _t > 4.0 and _t - delta <= 4.0 and rt != null:
		rt.call("toast", "Засовы отходят… Великие врата открываются.", 4.0)
		rt.call("shake", 0.6, 1.0)
	# 7. створки медленно открываются, 8. изнутри бьёт свет
	var ok := clampf((_t - 5.0) / open_time, 0.0, 1.0)
	_set_leaves(ok)
	_set_beam(clampf((_t - 5.5) / 3.0, 0.0, 1.0))
	if _cam != null:
		_cam.global_position += _cam.global_transform.basis.z * -delta * 0.9
	if ok >= 1.0 and _t > 5.0 + open_time + 0.4:
		_finish_open(false)


func _finish_open(instant: bool) -> void:
	state = "open"
	for id: String in ITEMS:
		_light_socket(id, true, true)
	_set_symbols(1.0)
	_set_leaves(1.0)
	_set_beam(1.0)
	for c in _kids("Chains"):
		c.position.y = float(_chain_y.get(c, c.position.y)) + 6.0
	for c in _kids("Locks"):
		var p0: Vector3 = _lock_x.get(c, c.position)
		c.position = p0 + Vector3(float(c.get_meta("dir", 1.0)) * 3.2, 0, 0)
	_set_portal(true)
	if _cam != null:
		if _prev_cam != null and is_instance_valid(_prev_cam):
			_prev_cam.make_current()
		_cam.queue_free()
		_cam = null
	var rt := _rt()
	var pl: Node = rt.call("player") if rt != null else null
	if pl != null:
		pl.set_physics_process(true)
	var gs := _gs()
	if gs != null and not instant:
		gs.call("set_gate_open")
		if rt != null:
			rt.call("toast", "Путь к последней битве открыт.", 5.0)
	opened.emit()

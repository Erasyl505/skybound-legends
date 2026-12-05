extends Node3D
## Огромные двустворчатые врата (вход к Королю-Скелету). E рядом — древний замок снимается:
## засов поднимается, шестерни крутятся, створки медленно расходятся. Открытые врата запоминаются (GameState).
## Узлы: LeafL, LeafR (поворот вокруг петли; meta "dir" = ±1), Bar (засов), Gears (дети крутятся),
## Dust (частицы), Portal (scene_portal.gd), Use (точка, у которой работает E).

@export var open_angle := 82.0
@export var unlock_time := 1.6
@export var open_time := 4.5
@export var reach := 9.0
@export var save_flag := "skeleton_gate_open"
@export var prompt_text := "E — сдвинуть древний засов и открыть врата"
@export var open_text := "Древний механизм поддался. Врата Короля-Скелета открываются…"

var state := "closed"
var _t := 0.0
var _e_was := false
var _bar_y := 0.0


func _ready() -> void:
	var bar := get_node_or_null("Bar") as Node3D
	if bar != null:
		_bar_y = bar.position.y
	_portal(false)
	var gs := get_node_or_null("/root/GameState")
	if gs != null and save_flag != "" and gs.call("get_flag", save_flag, false):
		_set_open(1.0, 1.0)
		state = "open"
		_portal(true)


func _portal(on: bool) -> void:
	var p := get_node_or_null("Portal")
	if p != null:
		p.set("enabled", on)
	var v := get_node_or_null("PortalFX") as Node3D
	if v != null:
		v.visible = on


func _rt() -> Node:
	return get_tree().get_first_node_in_group("volcano_dungeon")


func open_now() -> void:
	if state != "closed":
		return
	state = "unlock"
	_t = 0.0
	var rt := _rt()
	if rt != null:
		rt.call("toast", open_text, 4.0)
		rt.call("shake", 0.35, 1.2)
	var Sfx = load("res://game/scripts/sfx.gd")
	Sfx.play(self, Sfx.rumble(unlock_time + open_time), -4.0)
	var dust := get_node_or_null("Dust") as GPUParticles3D
	if dust != null:
		dust.emitting = true


func _set_open(unlock_k: float, open_k: float) -> void:
	var bar := get_node_or_null("Bar") as Node3D
	if bar != null:
		bar.position.y = _bar_y + 2.6 * unlock_k
		bar.visible = unlock_k < 0.999
	var gears := get_node_or_null("Gears")
	if gears != null:
		for g in gears.get_children():
			(g as Node3D).rotation.z = unlock_k * TAU * 1.5 * (1.0 if g.get_index() % 2 == 0 else -1.0)
	var e := open_k * open_k * (3.0 - 2.0 * open_k)
	for n in ["LeafL", "LeafR"]:
		var leaf := get_node_or_null(n) as Node3D
		if leaf != null:
			leaf.rotation.y = deg_to_rad(open_angle) * e * float(leaf.get_meta("dir", 1.0))


func _process(delta: float) -> void:
	match state:
		"closed":
			var rt := _rt()
			var pl: Node3D = rt.call("player") if rt != null else null
			var use := get_node_or_null("Use") as Node3D
			var at := use.global_position if use != null else global_position
			var e := Input.is_physical_key_pressed(KEY_E)
			if pl != null and pl.global_position.distance_to(at) < reach:
				var gs := get_node_or_null("/root/GameState")
				if gs != null:
					gs.call("prompt", prompt_text)
				if e and not _e_was:
					open_now()
			_e_was = e
		"unlock":
			_t += delta
			_set_open(clampf(_t / unlock_time, 0.0, 1.0), 0.0)
			if _t >= unlock_time:
				state = "opening"
				_t = 0.0
		"opening":
			_t += delta
			var k := clampf(_t / open_time, 0.0, 1.0)
			_set_open(1.0, k)
			var rt := _rt()
			if rt != null and fmod(_t, 0.5) < delta:
				rt.call("shake", 0.18, 0.5)
			if k >= 1.0:
				state = "open"
				_portal(true)
				var dust := get_node_or_null("Dust") as GPUParticles3D
				if dust != null:
					dust.emitting = false
				var gs := get_node_or_null("/root/GameState")
				if gs != null and save_flag != "":
					gs.call("set_flag", save_flag, true)

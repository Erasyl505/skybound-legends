extends Node3D
## Модель моба и её анимация. Состояния: idle, walk, run, attack, hit, die (play()).
##  • GLB с анимациями (йети / Ледяной Титан, орки) — AnimationPlayer;
##    орк (assets/mobs/orc.glb): клипы Idle, Walk, Run, Attack, Hit, Death сделаны в Blender
##    (tools/blender/orc_animations.py) на скелете модели Imp;
##  • GLB со скелетом без анимаций (Puglin — гоблины) — процедурная анимация костей;
##  • жёсткие GLB (скелет-воин, скелет-лучник) — анимация узлов-частей и всего тела;
##  • процедурные существа (волк, кабан, паук, слизень, ящерица, грифон, голем, дух) — собраны из примитивов.
## Высота модели приводится к нужной (fit) по габаритам сетки.

const GLB := {
	"imp": "res://assets/bestiary/GLB (Godot-Unreal)/Imp.glb",
	"orc": "res://assets/mobs/orc.glb",
	"puglin": "res://assets/bestiary/GLB (Godot-Unreal)/Puglin.glb",
	"skeleton_warrior": "res://assets/mobs/skeleton-warrior.glb",
	"skeleton_archer": "res://assets/mobs/skeleton-archer.glb",
	"yeti": "res://Winter_Island/yeti.glb",
}
## Длина шага клипов Walk/Run (м/с при масштабе 1) — скорость клипа подгоняется под скорость моба, стопы не скользят.
const STRIDE := {"orc": {"Walk": 1.24, "Run": 3.6}}
const HEIGHT := {"orc": 2.0, "imp": 2.0, "puglin": 1.25, "skeleton_warrior": 1.85, "skeleton_archer": 1.85, "yeti": 2.7}

var kind := "wolf"
var state := "idle"
var speed := 0.0
var t := 0.0
var atk := -1.0   # 0..1 прогресс атаки
var atk_len := 0.6
var hit_t := 0.0
var dead_t := -1.0
var height := 1.0
var flying := false
var body: Node3D
var parts := {}
var legs: Array = []
var _sk: Skeleton3D
var _bones := {}
var _rest := {}
var _ap: AnimationPlayer
var _anim := ""
var _mats: Array[StandardMaterial3D] = []
var _base_y := 0.0
var _glow := Color(0, 0, 0, 0)
var _orig: Array = []
var _hold := 0.0
var _flashing := false


static func _cache() -> Dictionary:
	if not Engine.has_meta("mob_glb_cache"):
		Engine.set_meta("mob_glb_cache", {})
	return Engine.get_meta("mob_glb_cache")


func setup(k: String, color: Color, glow: Color = Color(0, 0, 0, 0), scale_k: float = 1.0) -> void:
	kind = k
	_glow = glow
	body = Node3D.new()
	body.name = "Body"
	add_child(body)
	match k:
		"wolf": _wolf(color)
		"boar": _boar(color)
		"spider": _spider(color)
		"slime": _slime(color)
		"lizard": _lizard(color)
		"griffin": _griffin(color)
		"rockgolem": _rockgolem(color)
		"spirit": _spirit(color)
		_:
			if GLB.has(k):
				_glb(k, color)
			else:
				_wolf(color)
	scale = Vector3.ONE * scale_k
	height *= scale_k
	for m in _mats:
		_orig.append([m.emission_enabled, m.emission, m.emission_energy_multiplier])


# ---------------------------------------------------------------- материалы и примитивы

func _mat(c: Color, rough: float = 0.8, emit: Color = Color(0, 0, 0, 0), alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	m.roughness = rough
	if emit.a > 0.0:
		m.emission_enabled = true
		m.emission = Color(emit.r, emit.g, emit.b)
		m.emission_energy_multiplier = 2.4
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats.append(m)
	return m


func _mesh(parent: Node3D, mesh: Mesh, m: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _sphere(r: float, h: float = -1.0) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0 if h < 0.0 else h
	s.radial_segments = 16
	s.rings = 8
	return s


func _caps(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = maxf(h, r * 2.0)
	c.radial_segments = 12
	c.rings = 4
	return c


func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


func _cone(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 8
	return c


func _pivot(parent: Node3D, pos: Vector3, nm: String = "") -> Node3D:
	var p := Node3D.new()
	if nm != "":
		p.name = nm
	p.position = pos
	parent.add_child(p)
	return p


func _leg(parent: Node3D, pos: Vector3, len: float, r: float, m: Material, paw: Material = null) -> Node3D:
	var p := _pivot(parent, pos)
	_mesh(p, _caps(r, len + r), m, Vector3(0, -len * 0.5, 0))
	if paw != null:
		_mesh(p, _sphere(r * 1.25, r * 1.6), paw, Vector3(0, -len, r * 0.4))
	legs.append(p)
	return p


func _eyes(parent: Node3D, pos: Vector3, spread: float, r: float, c: Color) -> void:
	var em := _mat(c, 0.3, c)
	for s in [-1.0, 1.0]:
		_mesh(parent, _sphere(r), em, pos + Vector3(spread * s, 0, 0))


# ---------------------------------------------------------------- процедурные существа

func _wolf(c: Color) -> void:
	height = 1.05
	var fur := _mat(c, 0.95)
	var dark := _mat(c.darkened(0.45), 0.95)
	var glow_m: Material = _mat(_glow, 0.4, _glow) if _glow.a > 0.0 else dark
	var torso := _pivot(body, Vector3(0, 0.72, 0), "Torso")
	parts["torso"] = torso
	_mesh(torso, _caps(0.27, 1.25), fur, Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
	_mesh(torso, _caps(0.3, 0.7), fur, Vector3(0, 0.05, 0.32), Vector3(PI * 0.5, 0, 0))
	if _glow.a > 0.0:
		_mesh(torso, _box(Vector3(0.08, 0.06, 0.9)), glow_m, Vector3(0, 0.27, -0.05))
	var neck := _pivot(torso, Vector3(0, 0.12, 0.6), "Head")
	parts["head"] = neck
	_mesh(neck, _caps(0.17, 0.45), fur, Vector3(0, 0.1, 0.1), Vector3(-0.9, 0, 0))
	var head := _pivot(neck, Vector3(0, 0.26, 0.24))
	_mesh(head, _sphere(0.19, 0.34), fur, Vector3.ZERO)
	_mesh(head, _box(Vector3(0.16, 0.14, 0.28)), dark, Vector3(0, -0.05, 0.22))
	_mesh(head, _sphere(0.04), _mat(Color(0.05, 0.05, 0.05), 0.3), Vector3(0, -0.01, 0.37))
	for s in [-1.0, 1.0]:
		_mesh(head, _cone(0.07, 0.18), fur, Vector3(0.1 * s, 0.2, -0.04), Vector3(0, 0, 0.25 * s))
	_eyes(head, Vector3(0, 0.05, 0.15), 0.085, 0.03, Color(1.0, 0.8, 0.25) if _glow.a <= 0.0 else _glow)
	parts["jaw"] = _mesh(head, _box(Vector3(0.13, 0.05, 0.22)), dark, Vector3(0, -0.12, 0.2))
	var tail := _pivot(torso, Vector3(0, 0.1, -0.62), "Tail")
	parts["tail"] = tail
	_mesh(tail, _caps(0.08, 0.6), glow_m if _glow.a > 0.0 else fur, Vector3(0, -0.12, -0.22), Vector3(-0.9, 0, 0))
	for e: Array in [[0.16, 0.42], [-0.16, 0.42], [0.16, -0.42], [-0.16, -0.42]]:
		_leg(body, Vector3(e[0], 0.62, e[1]), 0.6, 0.075, fur, dark)


func _boar(c: Color) -> void:
	height = 1.05
	var hide := _mat(c, 0.95)
	var dark := _mat(c.darkened(0.5), 0.95)
	var ivory := _mat(Color(0.95, 0.9, 0.78), 0.5)
	var torso := _pivot(body, Vector3(0, 0.68, 0), "Torso")
	parts["torso"] = torso
	_mesh(torso, _sphere(0.48, 0.85), hide, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.0, 1.55))
	_mesh(torso, _box(Vector3(0.12, 0.2, 0.9)), dark, Vector3(0, 0.38, 0))
	var head := _pivot(torso, Vector3(0, -0.02, 0.68), "Head")
	parts["head"] = head
	_mesh(head, _sphere(0.3, 0.5), hide, Vector3(0, 0, 0.08), Vector3.ZERO, Vector3(1, 1, 1.2))
	_mesh(head, _caps(0.13, 0.3), dark, Vector3(0, -0.06, 0.36), Vector3(PI * 0.5, 0, 0))
	for s in [-1.0, 1.0]:
		_mesh(head, _cone(0.04, 0.26), ivory, Vector3(0.12 * s, -0.04, 0.38), Vector3(-0.6, 0, 0.3 * s))
		_mesh(head, _cone(0.08, 0.16), dark, Vector3(0.16 * s, 0.22, 0.0), Vector3(0, 0, 0.5 * s))
	_eyes(head, Vector3(0, 0.08, 0.28), 0.14, 0.03, Color(0.9, 0.3, 0.1))
	for e: Array in [[0.22, 0.38], [-0.22, 0.38], [0.22, -0.38], [-0.22, -0.38]]:
		_leg(body, Vector3(e[0], 0.45, e[1]), 0.42, 0.09, hide, dark)
	parts["tail"] = _pivot(torso, Vector3(0, 0.1, -0.74))
	_mesh(parts["tail"], _caps(0.03, 0.25), dark, Vector3(0, -0.1, 0))


func _spider(c: Color) -> void:
	height = 0.95
	var shell := _mat(c, 0.55)
	var dark := _mat(c.darkened(0.4), 0.7)
	var torso := _pivot(body, Vector3(0, 0.62, 0), "Torso")
	parts["torso"] = torso
	_mesh(torso, _sphere(0.33, 0.52), shell, Vector3(0, 0, 0.25), Vector3.ZERO, Vector3(1, 0.8, 1.1))
	parts["abdomen"] = _mesh(torso, _sphere(0.5, 0.8), shell, Vector3(0, 0.15, -0.45), Vector3.ZERO, Vector3(1, 0.9, 1.25))
	if _glow.a > 0.0:
		_mesh(torso, _sphere(0.18), _mat(_glow, 0.3, _glow), Vector3(0, 0.46, -0.5))
	else:
		_mesh(torso, _box(Vector3(0.22, 0.04, 0.4)), _mat(Color(0.75, 0.15, 0.1), 0.5), Vector3(0, 0.52, -0.45))
	var head := _pivot(torso, Vector3(0, 0.0, 0.5), "Head")
	parts["head"] = head
	_eyes(head, Vector3(0, 0.1, 0.05), 0.07, 0.035, Color(1, 0.15, 0.1) if _glow.a <= 0.0 else _glow)
	_eyes(head, Vector3(0, 0.16, 0.0), 0.12, 0.025, Color(1, 0.15, 0.1) if _glow.a <= 0.0 else _glow)
	for s in [-1.0, 1.0]:
		_mesh(head, _cone(0.04, 0.2), dark, Vector3(0.06 * s, -0.1, 0.08), Vector3(PI * 0.85, 0, 0))
	for i in 4:
		for s in [-1.0, 1.0]:
			var z := 0.42 - i * 0.2
			var p := _pivot(torso, Vector3(0.22 * s, 0.0, z))
			p.rotation.y = (0.6 - i * 0.4) * s
			var up := _pivot(p, Vector3.ZERO)
			up.rotation.z = -0.9 * s
			_mesh(up, _caps(0.045, 0.62), dark, Vector3(0.3 * s, 0, 0), Vector3(0, 0, PI * 0.5))
			var low := _pivot(up, Vector3(0.6 * s, 0, 0))
			low.rotation.z = 1.9 * s
			_mesh(low, _caps(0.035, 0.75), dark, Vector3(0.34 * s, 0, 0), Vector3(0, 0, PI * 0.5))
			legs.append(p)


func _slime(c: Color) -> void:
	height = 0.9
	var gel := _mat(c, 0.15, _glow, 0.82)
	gel.metallic_specular = 0.8
	gel.rim_enabled = true
	gel.rim = 0.6
	var core := _pivot(body, Vector3.ZERO, "Torso")
	parts["torso"] = core
	parts["blob"] = _mesh(core, _sphere(0.55, 0.9), gel, Vector3(0, 0.45, 0))
	_mesh(core, _sphere(0.18), _mat(c.lightened(0.35), 0.2, _glow if _glow.a > 0.0 else Color(0, 0, 0, 0), 0.9), Vector3(0, 0.42, -0.05))
	var face := _pivot(core, Vector3(0, 0.55, 0.42), "Head")
	parts["head"] = face
	var eye := _mat(Color(0.05, 0.05, 0.08), 0.2)
	for s in [-1.0, 1.0]:
		_mesh(face, _sphere(0.07, 0.12), eye, Vector3(0.15 * s, 0, 0))
	_mesh(face, _box(Vector3(0.14, 0.03, 0.02)), eye, Vector3(0, -0.14, 0))


func _lizard(c: Color) -> void:
	height = 0.75
	var scale_m := _mat(c, 0.6)
	var belly := _mat(c.lightened(0.3), 0.7)
	var glow_m: Material = _mat(_glow, 0.3, _glow) if _glow.a > 0.0 else _mat(c.darkened(0.4))
	var torso := _pivot(body, Vector3(0, 0.38, 0), "Torso")
	parts["torso"] = torso
	_mesh(torso, _caps(0.24, 1.2), scale_m, Vector3.ZERO, Vector3(PI * 0.5, 0, 0), Vector3(1.15, 0.75, 1))
	for i in 5:
		_mesh(torso, _cone(0.06, 0.16), glow_m, Vector3(0, 0.18, 0.4 - i * 0.2))
	var head := _pivot(torso, Vector3(0, 0.05, 0.62), "Head")
	parts["head"] = head
	_mesh(head, _box(Vector3(0.3, 0.17, 0.42)), scale_m, Vector3(0, 0, 0.18))
	parts["jaw"] = _mesh(head, _box(Vector3(0.26, 0.06, 0.36)), belly, Vector3(0, -0.1, 0.18))
	_eyes(head, Vector3(0, 0.08, 0.15), 0.14, 0.035, Color(1, 0.8, 0.1))
	var tail := _pivot(torso, Vector3(0, 0, -0.58), "Tail")
	parts["tail"] = tail
	_mesh(tail, _cone(0.16, 1.1), scale_m, Vector3(0, 0, -0.5), Vector3(-PI * 0.5, 0, 0))
	for e: Array in [[0.3, 0.35], [-0.3, 0.35], [0.3, -0.35], [-0.3, -0.35]]:
		var p := _leg(body, Vector3(e[0], 0.36, e[1]), 0.34, 0.07, scale_m, belly)
		p.rotation.z = 0.5 * signf(float(e[0]))


func _griffin(c: Color) -> void:
	height = 1.7
	flying = true
	var fur := _mat(c, 0.9)
	var feather := _mat(c.lightened(0.25), 0.85)
	var beak := _mat(Color(0.95, 0.75, 0.2), 0.4)
	var glow_m: Material = _mat(_glow, 0.3, _glow) if _glow.a > 0.0 else feather
	var torso := _pivot(body, Vector3(0, 1.0, 0), "Torso")
	parts["torso"] = torso
	_mesh(torso, _caps(0.38, 1.4), fur, Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
	_mesh(torso, _sphere(0.42), feather, Vector3(0, 0.12, 0.45))
	var head := _pivot(torso, Vector3(0, 0.45, 0.72), "Head")
	parts["head"] = head
	_mesh(head, _sphere(0.27, 0.46), feather, Vector3.ZERO)
	_mesh(head, _cone(0.1, 0.32), beak, Vector3(0, -0.04, 0.3), Vector3(PI * 0.5, 0, 0))
	_eyes(head, Vector3(0, 0.08, 0.16), 0.13, 0.035, Color(1, 0.65, 0.1) if _glow.a <= 0.0 else _glow)
	for s in [-1.0, 1.0]:
		_mesh(head, _cone(0.06, 0.3), glow_m, Vector3(0.12 * s, 0.22, -0.14), Vector3(-0.8, 0, 0.3 * s))
		var w := _pivot(torso, Vector3(0.32 * s, 0.28, 0.15), "Wing")
		parts["wing_%d" % int(s)] = w
		_mesh(w, _box(Vector3(1.35, 0.05, 0.62)), feather, Vector3(0.7 * s, 0, -0.12))
		_mesh(w, _box(Vector3(0.9, 0.04, 0.45)), glow_m, Vector3(1.45 * s, 0, -0.25), Vector3(0, 0.25 * s, 0))
	var tail := _pivot(torso, Vector3(0, 0, -0.7), "Tail")
	parts["tail"] = tail
	_mesh(tail, _caps(0.07, 0.8), fur, Vector3(0, -0.15, -0.3), Vector3(-1.0, 0, 0))
	_mesh(tail, _cone(0.14, 0.3), glow_m, Vector3(0, -0.4, -0.62), Vector3(-1.9, 0, 0))
	for e: Array in [[0.2, 0.42], [-0.2, 0.42], [0.2, -0.42], [-0.2, -0.42]]:
		_leg(torso, Vector3(e[0], -0.2, e[1]), 0.6, 0.08, fur, beak)


func _rockgolem(c: Color) -> void:
	height = 2.3
	var rock := _mat(c, 0.95)
	var rock2 := _mat(c.darkened(0.25), 0.95)
	var glow_c := _glow if _glow.a > 0.0 else Color(0.4, 0.9, 1.0)
	var crack := _mat(glow_c, 0.4, glow_c)
	var torso := _pivot(body, Vector3(0, 1.35, 0), "Torso")
	parts["torso"] = torso
	_mesh(torso, _box(Vector3(1.1, 0.95, 0.75)), rock, Vector3.ZERO, Vector3(0.05, 0.1, 0.04))
	_mesh(torso, _box(Vector3(0.9, 0.5, 0.65)), rock2, Vector3(0, -0.55, 0), Vector3(0, -0.15, 0))
	_mesh(torso, _sphere(0.18), crack, Vector3(0, 0.05, 0.36))
	_mesh(torso, _box(Vector3(0.75, 0.05, 0.05)), crack, Vector3(0.05, 0.25, 0.38), Vector3(0, 0, 0.4))
	var head := _pivot(torso, Vector3(0, 0.66, 0.08), "Head")
	parts["head"] = head
	_mesh(head, _box(Vector3(0.5, 0.42, 0.45)), rock2, Vector3.ZERO, Vector3(0.1, 0.2, 0))
	_eyes(head, Vector3(0, 0.02, 0.23), 0.11, 0.05, glow_c)
	for s in [-1.0, 1.0]:
		var arm := _pivot(torso, Vector3(0.72 * s, 0.3, 0), "Arm")
		parts["arm_%d" % int(s)] = arm
		_mesh(arm, _box(Vector3(0.42, 0.42, 0.42)), rock2, Vector3(0, 0, 0))
		_mesh(arm, _box(Vector3(0.36, 0.75, 0.36)), rock, Vector3(0.05 * s, -0.55, 0), Vector3(0, 0.3, 0.08 * s))
		_mesh(arm, _box(Vector3(0.48, 0.42, 0.48)), rock2, Vector3(0.05 * s, -1.05, 0.05))
		_leg(body, Vector3(0.32 * s, 0.85, 0), 0.75, 0.2, rock, rock2)


func _spirit(c: Color) -> void:
	height = 1.6
	flying = true
	var glow_c := _glow if _glow.a > 0.0 else c
	var wisp := _mat(c, 0.1, glow_c, 0.55)
	wisp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var torso := _pivot(body, Vector3(0, 1.1, 0), "Torso")
	parts["torso"] = torso
	_mesh(torso, _sphere(0.36, 0.8), wisp, Vector3.ZERO)
	_mesh(torso, _cone(0.33, 1.0), wisp, Vector3(0, -0.65, 0), Vector3(PI, 0, 0))
	_mesh(torso, _sphere(0.15), _mat(Color(1, 1, 1), 0.1, glow_c), Vector3(0, 0.05, 0.05))
	var head := _pivot(torso, Vector3(0, 0.48, 0), "Head")
	parts["head"] = head
	_mesh(head, _sphere(0.22), wisp, Vector3.ZERO)
	_eyes(head, Vector3(0, 0.03, 0.18), 0.08, 0.035, Color(1, 1, 1))
	for s in [-1.0, 1.0]:
		var arm := _pivot(torso, Vector3(0.34 * s, 0.15, 0), "Arm")
		parts["arm_%d" % int(s)] = arm
		_mesh(arm, _cone(0.1, 0.7), wisp, Vector3(0.2 * s, -0.25, 0.05), Vector3(0, 0, 2.6 * s))
	var l := OmniLight3D.new()
	l.light_color = glow_c
	l.light_energy = 1.2
	l.omni_range = 5.0
	l.position.y = 1.1
	body.add_child(l)


# ---------------------------------------------------------------- модели GLB

func _glb(k: String, color: Color) -> void:
	var cache := _cache()
	var ps: PackedScene = cache.get(k)
	if ps == null:
		ps = load(GLB[k]) as PackedScene
		cache[k] = ps
	var inst := ps.instantiate() as Node3D
	inst.name = "Glb"
	body.add_child(inst)
	height = float(HEIGHT[k])
	parts["glb"] = inst
	var sks := inst.find_children("*", "Skeleton3D", true, false)
	if sks.size() > 0:
		_sk = sks[0]
	var aps := inst.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		_ap = aps[0]
		_ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	# тонировка (цвет моба) — только для однотонных моделей, чтобы различать виды
	if k in ["imp", "puglin", "orc"] or color != Color(0.9, 0.88, 0.8):
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			for s in m.mesh.get_surface_count():
				var src := m.get_active_material(s)
				if src is StandardMaterial3D:
					var d := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
					d.albedo_color = d.albedo_color * color.lightened(0.15)
					if _glow.a > 0.0:
						d.emission_enabled = true
						d.emission = _glow
						d.emission_energy_multiplier = 0.35
					m.set_surface_override_material(s, d)
	if _sk != null and _ap == null:
		for i in _sk.get_bone_count():
			_bones[_sk.get_bone_name(i)] = i
			_rest[i] = [_sk.get_bone_rest(i).basis.get_rotation_quaternion(), _sk.get_bone_global_rest(i).basis.inverse()]
	if k.begins_with("skeleton"):
		for nm: String in ["Left_Thigh", "Right_Thigh", "Left_Upper_Arm", "Right_Upper_Arm", "Head", "Sword", "Bow", "Torso", "Spine", "Chest"]:
			var n := inst.find_child(nm, true, false) as Node3D
			if n != null:
				parts[nm] = n
				parts[nm + "_r"] = n.rotation


## После добавления в дерево: подогнать высоту и поставить ступни на землю.
func fit() -> void:
	if not parts.has("glb"):
		return
	var inst := parts["glb"] as Node3D
	var aabb := AABB()
	var first := true
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var b: AABB = (inst.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
		aabb = b if first else aabb.merge(b)
		first = false
	if first or aabb.size.y < 0.01:
		return
	# у T-позы ширина больше высоты — берём высоту
	var k := height / aabb.size.y
	inst.scale = Vector3.ONE * k
	inst.position = Vector3(-(aabb.position.x + aabb.size.x * 0.5) * k, -aabb.position.y * k, -(aabb.position.z + aabb.size.z * 0.5) * k)


# ---------------------------------------------------------------- анимация

func play(s: String, length: float = 0.6) -> void:
	if state == "die":
		return
	if s == "attack":
		atk = 0.0
		atk_len = length
	elif s == "hit":
		hit_t = 0.25
		# короткая реакция на урон, если у модели есть клип Hit (не прерывает удар)
		if _ap != null and _ap.has_animation("Hit") and atk < 0.0 and dead_t < 0.0 and _hold <= 0.0:
			play_clip("Hit", 1.3)
		return
	elif s == "die":
		dead_t = 0.0
	state = s


func _process(dt: float) -> void:
	t += dt
	if atk >= 0.0:
		atk += dt / maxf(0.05, atk_len)
		if atk >= 1.0:
			atk = -1.0
			if state == "attack":
				state = "idle"
	hit_t = maxf(0.0, hit_t - dt)
	if dead_t >= 0.0:
		dead_t += dt
	var mv := clampf(speed / 6.0, 0.0, 1.5)
	if _ap != null:
		_anim_player(dt, mv)
	elif _sk != null:
		_anim_bones(mv)
	elif parts.has("glb"):
		_anim_rigid(mv)
	else:
		_anim_proc(mv)
	if hit_t > 0.0:
		_flashing = true
		for m in _mats:
			m.emission_enabled = true
			m.emission = Color(1, 0.3, 0.2)
			m.emission_energy_multiplier = hit_t * 6.0
		if parts.has("glb"):
			(parts["glb"] as Node3D).position.z = -hit_t * 0.3
	elif _flashing:
		_flashing = false
		for i in mini(_mats.size(), _orig.size()):
			_mats[i].emission_enabled = _orig[i][0]
			_mats[i].emission = _orig[i][1]
			_mats[i].emission_energy_multiplier = _orig[i][2]


func _atk_curve() -> float:
	# замах (0..0.45) → удар (0.45..0.6) → возврат
	if atk < 0.0:
		return 0.0
	if atk < 0.45:
		return -atk / 0.45
	if atk < 0.6:
		return -1.0 + (atk - 0.45) / 0.15 * 2.0
	return 1.0 - (atk - 0.6) / 0.4


func _anim_proc(mv: float) -> void:
	var torso: Node3D = parts.get("torso")
	var head: Node3D = parts.get("head")
	var a := _atk_curve()
	if dead_t >= 0.0:
		body.rotation.z = lerpf(body.rotation.z, PI * 0.5 if not flying else 0.0, 0.1)
		body.position.y = lerpf(body.position.y, -0.3 if not flying else -1.0, 0.05)
		if kind == "slime":
			body.scale = Vector3.ONE * maxf(0.05, 1.0 - dead_t)
		if kind == "spirit":
			body.scale = Vector3.ONE * maxf(0.05, 1.0 - dead_t * 0.8)
		return
	var f := 2.0 + mv * 9.0
	var sw := sin(t * f)
	match kind:
		"slime":
			var sq := 1.0 + sin(t * (3.0 + mv * 6.0)) * (0.08 + mv * 0.1)
			torso.scale = Vector3(1.0 / sqrt(sq), sq, 1.0 / sqrt(sq))
			torso.position.y = maxf(0.0, sin(t * (3.0 + mv * 6.0))) * mv * 0.35
			if a != 0.0:
				torso.scale = Vector3(1.0 + a * 0.25, 1.0 - a * 0.3, 1.0 + a * 0.25)
				torso.position.z = maxf(0.0, a) * 0.6
		"spirit":
			body.position.y = sin(t * 1.6) * 0.2 + 0.4
			torso.rotation.y = sin(t * 0.7) * 0.4
			for s in [-1, 1]:
				var arm: Node3D = parts.get("arm_%d" % s)
				if arm != null:
					arm.rotation.z = sin(t * 2.0 + s) * 0.3 + a * 0.8 * s
		"griffin":
			var flap := sin(t * (5.0 + mv * 4.0))
			for s in [-1, 1]:
				var w: Node3D = parts.get("wing_%d" % s)
				if w != null:
					w.rotation.z = (flap * 0.75 + 0.15) * s
			body.position.y = 1.3 + sin(t * (5.0 + mv * 4.0) - 1.0) * 0.18
			torso.rotation.x = -mv * 0.25 + a * 0.4
			head.rotation.x = a * 0.5
			for i in legs.size():
				(legs[i] as Node3D).rotation.x = 0.6 + sin(t * 2.0 + i) * 0.1
		"rockgolem":
			torso.rotation.z = sw * 0.06 * mv
			torso.position.y = 1.35 + absf(sw) * 0.06 * mv
			for i in legs.size():
				(legs[i] as Node3D).rotation.x = sin(t * f + i * PI) * 0.45 * mv
			for s in [-1, 1]:
				var arm: Node3D = parts.get("arm_%d" % s)
				if arm != null:
					arm.rotation.x = -sin(t * f + (0.0 if s > 0 else PI)) * 0.4 * mv + a * 1.7
			torso.rotation.x = a * -0.25
		"spider":
			torso.position.y = 0.62 + absf(sw) * 0.04 * mv
			for i in legs.size():
				var ph := float(i) * 1.3 + (PI if i % 2 == 0 else 0.0)
				(legs[i] as Node3D).rotation.x = sin(t * f * 1.4 + ph) * 0.35 * mv
			torso.rotation.x = a * 0.35
			if parts.has("abdomen"):
				(parts["abdomen"] as Node3D).rotation.x = sin(t * 2.0) * 0.05
		_:
			# четвероногие: волк, кабан, ящерица
			var gait := [0.0, PI, PI, 0.0]
			for i in legs.size():
				(legs[i] as Node3D).rotation.x = sin(t * f + float(gait[i % 4])) * 0.6 * mv
			torso.position.y = (0.72 if kind == "wolf" else (0.68 if kind == "boar" else 0.38)) + absf(sw) * 0.05 * mv
			torso.rotation.x = a * 0.3
			torso.position.z = maxf(0.0, a) * 0.35
			if head != null:
				head.rotation.x = sin(t * 1.3) * 0.05 + a * 0.35
			if parts.has("jaw"):
				(parts["jaw"] as Node3D).rotation.x = maxf(0.0, a) * 0.5
			if parts.has("tail"):
				(parts["tail"] as Node3D).rotation.y = sin(t * (3.0 + mv * 4.0)) * 0.4
			if kind == "lizard":
				torso.rotation.y = sw * 0.12 * mv


## Imp / Puglin: кости UE-скелета. Опускаем руки из T-позы, шаги ногами, замах руками при атаке.
func _anim_bones(mv: float) -> void:
	var a := _atk_curve()
	var f := 2.0 + mv * 8.0
	var sw := sin(t * f)
	_rot("upperarm_l", Vector3(0, 0, 1), -1.15 + sw * 0.05)
	_rot("upperarm_r", Vector3(0, 0, 1), 1.15 - sw * 0.05)
	_rot_add("upperarm_l", Vector3(1, 0, 0), sw * 0.45 * mv + a * 1.4)
	_rot_add("upperarm_r", Vector3(1, 0, 0), -sw * 0.45 * mv + a * 1.6)
	_rot("lowerarm_l", Vector3(1, 0, 0), 0.4 + maxf(0.0, -a) * 0.6)
	_rot("lowerarm_r", Vector3(1, 0, 0), 0.4 + maxf(0.0, -a) * 0.8)
	_rot("thigh_l", Vector3(1, 0, 0), sw * 0.55 * mv)
	_rot("thigh_r", Vector3(1, 0, 0), -sw * 0.55 * mv)
	_rot("calf_l", Vector3(1, 0, 0), -maxf(0.0, -sw) * 0.7 * mv)
	_rot("calf_r", Vector3(1, 0, 0), -maxf(0.0, sw) * 0.7 * mv)
	_rot("spine_02", Vector3(1, 0, 0), a * -0.3 + sin(t * 1.5) * 0.03)
	_rot("Head", Vector3(0, 1, 0), sin(t * 0.8) * 0.25 * (1.0 - mv))
	body.position.y = absf(sw) * 0.04 * mv
	if dead_t >= 0.0:
		body.rotation.x = lerpf(body.rotation.x, -PI * 0.5, 0.08)
		body.position.y = lerpf(body.position.y, 0.2, 0.08)


func _rot(bone: String, axis: Vector3, ang: float) -> void:
	if not _bones.has(bone):
		return
	var i: int = _bones[bone]
	var r: Array = _rest[i]
	var ax: Vector3 = ((r[1] as Basis) * axis).normalized()
	_sk.set_bone_pose_rotation(i, (r[0] as Quaternion) * Quaternion(ax, ang))


func _rot_add(bone: String, axis: Vector3, ang: float) -> void:
	if not _bones.has(bone):
		return
	var i: int = _bones[bone]
	var r: Array = _rest[i]
	var ax: Vector3 = ((r[1] as Basis) * axis).normalized()
	_sk.set_bone_pose_rotation(i, _sk.get_bone_pose_rotation(i) * Quaternion(ax, ang))


## Скелеты из жёстких частей: ноги и руки — узлы модели, плюс движение всего тела.
func _anim_rigid(mv: float) -> void:
	var a := _atk_curve()
	var f := 2.0 + mv * 8.0
	var sw := sin(t * f)
	for e: Array in [["Left_Thigh", 1.0], ["Right_Thigh", -1.0]]:
		if parts.has(e[0]):
			(parts[e[0]] as Node3D).rotation = (parts[e[0] + "_r"] as Vector3) + Vector3(sw * 0.45 * mv * float(e[1]), 0, 0)
	if parts.has("Right_Upper_Arm"):
		(parts["Right_Upper_Arm"] as Node3D).rotation = (parts["Right_Upper_Arm_r"] as Vector3) + Vector3(-sw * 0.35 * mv + a * 1.3, 0, 0)
	if parts.has("Left_Upper_Arm"):
		(parts["Left_Upper_Arm"] as Node3D).rotation = (parts["Left_Upper_Arm_r"] as Vector3) + Vector3(sw * 0.35 * mv, 0, 0)
	body.position.y = absf(sw) * 0.05 * mv
	body.rotation.z = sw * 0.04 * mv
	body.rotation.x = a * -0.18 + (0.05 * mv)
	body.position.z = maxf(0.0, a) * 0.3
	if dead_t >= 0.0:
		# скелет рассыпается: проседает и заваливается
		body.rotation.x = lerpf(body.rotation.x, -PI * 0.48, 0.09)
		body.position.y = lerpf(body.position.y, -0.1, 0.08)


func _anim_player(dt: float, mv: float) -> void:
	if _hold > 0.0 and dead_t < 0.0:
		_hold -= dt
		_ap.advance(dt)
		return
	var stride: Dictionary = STRIDE.get(kind, {})
	# масштаб модели в мире: длина шага растёт вместе с ней
	var sc := scale.x * ((parts["glb"] as Node3D).scale.x if parts.has("glb") else 1.0)
	var want := "Idle"
	if dead_t >= 0.0:
		want = "Death" if _ap.has_animation("Death") else "Die"
	elif atk >= 0.0:
		want = "Attack"
	elif not stride.is_empty():
		if speed > float(stride["Walk"]) * sc * 1.6:
			want = "Run"
		elif speed > 0.25:
			want = "Walk"
	elif mv > 0.65:
		want = "Run"
	elif mv > 0.05:
		want = "Walk"
	if want != _anim and _ap.has_animation(want):
		var anim := _ap.get_animation(want)
		anim.loop_mode = Animation.LOOP_NONE if want in ["Die", "Death", "Attack", "Roar", "Hit"] else Animation.LOOP_LINEAR
		_ap.play(want, 0.2 if want != "Death" else 0.12)
		_anim = want
	if want == "Attack":
		_ap.speed_scale = _ap.get_animation("Attack").length / maxf(0.2, atk_len) if _ap.has_animation("Attack") else 1.0
	elif stride.has(want):
		_ap.speed_scale = clampf(speed / (float(stride[want]) * sc), 0.6, 1.9)
	else:
		_ap.speed_scale = 1.0 if want != "Run" else clampf(mv, 0.8, 1.4)
	_ap.advance(dt)


## Отдельная анимация по имени (например, Roar у Титана).
func play_clip(n: String, spd: float = 1.0) -> void:
	if _ap != null and _ap.has_animation(n):
		_ap.get_animation(n).loop_mode = Animation.LOOP_NONE
		_ap.play(n, 0.2)
		_ap.speed_scale = spd
		_anim = n
		_hold = _ap.get_animation(n).length / maxf(0.1, spd)

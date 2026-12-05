extends RefCounted
## Визуальные эффекты: вспышки частиц, кольца-ударные волны, круги-предупреждения (телеграфы), свечение.

static func mat(c: Color, unshaded: bool = true, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 2.0
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _scene(at: Node) -> Node:
	if at == null or not at.is_inside_tree():
		return null
	return at.get_tree().current_scene


## Разлёт искр/частиц в точке.
static func burst(at: Node, pos: Vector3, c: Color, amount: int = 24, spd: float = 6.0, life: float = 0.8, size: float = 0.12) -> void:
	var sc := _scene(at)
	if sc == null:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = spd * 0.4
	p.initial_velocity_max = spd
	p.gravity = Vector3(0, -6, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var g := Gradient.new()
	g.set_color(0, Color(c.r, c.g, c.b, 1))
	g.set_color(1, Color(c.r, c.g, c.b, 0))
	p.color_ramp = g
	var m := SphereMesh.new()
	m.radius = size
	m.height = size * 2.0
	m.radial_segments = 6
	m.rings = 3
	var mt := mat(c)
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mt
	p.mesh = m
	sc.add_child(p)
	p.global_position = pos
	sc.get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)


## Расширяющееся кольцо по земле.
static func ring(at: Node, pos: Vector3, radius: float, c: Color, time: float = 0.5) -> void:
	var sc := _scene(at)
	if sc == null:
		return
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.0
	tm.rings = 32
	tm.ring_segments = 6
	mi.mesh = tm
	var m := mat(c, true, 0.9)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sc.add_child(mi)
	mi.global_position = pos + Vector3(0, 0.15, 0)
	mi.scale = Vector3(0.2, 0.3, 0.2)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 0.5, radius), time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "albedo_color:a", 0.0, time)
	tw.chain().tween_callback(mi.queue_free)


## Круг-предупреждение на земле (заполняется к моменту удара). Возвращает узел — удалить после удара.
static func telegraph(at: Node, pos: Vector3, radius: float, time: float, c: Color = Color(1.0, 0.25, 0.1)) -> Node3D:
	var sc := _scene(at)
	if sc == null:
		return null
	var root := Node3D.new()
	sc.add_child(root)
	root.global_position = pos + Vector3(0, 0.12, 0)
	var edge := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius * 0.95
	tm.outer_radius = radius
	tm.rings = 48
	tm.ring_segments = 4
	edge.mesh = tm
	edge.scale = Vector3(1, 0.05, 1)
	edge.material_override = mat(c, true, 0.9)
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(edge)
	var fill := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.04
	cm.radial_segments = 40
	fill.mesh = cm
	var fm := mat(c, true, 0.35)
	fill.material_override = fm
	fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fill.scale = Vector3(0.05, 1, 0.05)
	root.add_child(fill)
	var tw := root.create_tween()
	tw.tween_property(fill, "scale", Vector3(1, 1, 1), time)
	root.get_tree().create_timer(time + 0.1).timeout.connect(root.queue_free)
	return root


## Столб света/огня (вспышка на месте удара, портала, артефакта).
static func pillar(at: Node, pos: Vector3, c: Color, h: float = 6.0, time: float = 0.8, r: float = 0.8) -> void:
	var sc := _scene(at)
	if sc == null:
		return
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r * 0.6
	cm.bottom_radius = r
	cm.height = h
	mi.mesh = cm
	var m := mat(c, true, 0.6)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sc.add_child(mi)
	mi.global_position = pos + Vector3(0, h * 0.5, 0)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(0.1, 1.2, 0.1), time)
	tw.tween_property(m, "albedo_color:a", 0.0, time)
	tw.chain().tween_callback(mi.queue_free)
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = 4.0
	l.omni_range = h * 1.5
	sc.add_child(l)
	l.global_position = pos + Vector3(0, 1.5, 0)
	var tl := l.create_tween()
	tl.tween_property(l, "light_energy", 0.0, time)
	tl.tween_callback(l.queue_free)


## Постоянное облако частиц (аура, искры, снежинки). Возвращает узел.
static func aura(parent: Node3D, c: Color, radius: float = 1.0, amount: int = 30, up: float = 1.5, size: float = 0.06) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 1.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3.UP
	p.spread = 25.0
	p.gravity = Vector3(0, up, 0)
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.6
	var g := Gradient.new()
	g.set_color(0, Color(c.r, c.g, c.b, 0.0))
	g.add_point(0.25, Color(c.r, c.g, c.b, 1.0))
	g.set_color(g.get_point_count() - 1, Color(c.r, c.g, c.b, 0.0))
	p.color_ramp = g
	var m := SphereMesh.new()
	m.radius = size
	m.height = size * 2.0
	m.radial_segments = 6
	m.rings = 3
	var mt := mat(c)
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mt
	p.mesh = m
	parent.add_child(p)
	return p


## Всплывающее число урона.
static func number(at: Node, pos: Vector3, text: String, c: Color, size: int = 52) -> void:
	var sc := _scene(at)
	if sc == null:
		return
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 10
	l.modulate = c
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.006
	sc.add_child(l)
	l.global_position = pos + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "global_position:y", l.global_position.y + 1.4, 0.9).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.35)
	tw.chain().tween_callback(l.queue_free)

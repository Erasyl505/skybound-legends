extends Node3D
## Модель легендарного артефакта: ядро медленно вращается, осколки кружат вокруг, свет «дышит».
## Узлы: Core, Fragments (дети кружат), Glow (OmniLight3D).

@export var spin := 0.6
@export var orbit := 0.9
@export var pulse := 0.35

var _t := 0.0
var _base_energy := 1.0
var _frags: Array[Node3D] = []
var _frag_data: Array = []


func _ready() -> void:
	_t = randf() * 10.0
	var g := get_node_or_null("Glow") as OmniLight3D
	if g != null:
		_base_energy = g.light_energy
	var fr := get_node_or_null("Fragments")
	if fr != null:
		for c in fr.get_children():
			var n := c as Node3D
			_frags.append(n)
			var p := n.position
			_frag_data.append([Vector2(p.x, p.z).length(), atan2(p.z, p.x), p.y, randf_range(0.7, 1.3)])


func _process(delta: float) -> void:
	_t += delta
	var core := get_node_or_null("Core") as Node3D
	if core != null:
		core.rotation.y += delta * spin
		core.rotation.x = sin(_t * 0.7) * 0.15
	for i in _frags.size():
		var d: Array = _frag_data[i]
		var a: float = d[1] + _t * orbit * float(d[3])
		_frags[i].position = Vector3(cos(a) * float(d[0]), float(d[2]) + sin(_t * 1.6 + i) * 0.06, sin(a) * float(d[0]))
		_frags[i].rotation += Vector3(0.7, 1.1, 0.4) * delta
	var g := get_node_or_null("Glow") as OmniLight3D
	if g != null:
		g.light_energy = _base_energy * (1.0 + sin(_t * 2.2) * pulse)

extends AnimatableBody3D
## Каменная платформа над лавой: плавно ездит между точками a и b (локальные координаты родителя) с остановками.

@export var a := Vector3.ZERO
@export var b := Vector3.ZERO
@export var travel := 4.0
@export var pause := 1.6
@export var phase := 0.0

var _t := 0.0


func _ready() -> void:
	_t = phase
	position = a


func _physics_process(delta: float) -> void:
	_t += delta
	var cycle := (travel + pause) * 2.0
	var u := fmod(_t, cycle)
	var k := 0.0
	if u < pause:
		k = 0.0
	elif u < pause + travel:
		k = (u - pause) / travel
	elif u < pause * 2.0 + travel:
		k = 1.0
	else:
		k = 1.0 - (u - pause * 2.0 - travel) / travel
	k = k * k * (3.0 - 2.0 * k)
	position = a.lerp(b, k)

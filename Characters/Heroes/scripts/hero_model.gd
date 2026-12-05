extends Node3D
## Модель героя: скелет из шарниров, меши, анимации (idle, walk, run, jump, fall, attack, attack2, pose).
## Можно поставить в любую сцену как модельку или использовать внутри HeroPlayer.

signal animation_done(anim: StringName)

@export var hero_id := "kai"
@export var hero_name := "Кай"
@export_enum("swordsman", "paladin", "archer") var hero_class := "swordsman"
@export var female := false
@export var height := 1.78
## Анимация при запуске сцены.
@export var start_animation: StringName = &"idle"
@export var blend_time := 0.18

@onready var anim: AnimationPlayer = $AnimationPlayer
@onready var model: Node3D = $Model


func _ready() -> void:
	anim.animation_finished.connect(func(a: StringName) -> void: animation_done.emit(a))
	if start_animation != &"" and anim.has_animation(start_animation):
		anim.play(start_animation)


## Плавно переключить анимацию (повторный вызов той же — ничего не делает).
func play(a: StringName, restart: bool = false, speed: float = 1.0) -> void:
	if not anim.has_animation(a):
		return
	if anim.current_animation == a and not restart:
		anim.speed_scale = speed
		return
	anim.play(a, blend_time)
	anim.speed_scale = speed
	if restart:
		anim.seek(0.0, true)


func current() -> StringName:
	return anim.current_animation


func is_playing_once() -> bool:
	return anim.is_playing() and anim.current_animation in [&"attack", &"attack2", &"jump"]


func bone(n: String) -> Node3D:
	return model.find_child(n, true, false) as Node3D

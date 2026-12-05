extends Area3D
## Зона-триггер (например, вход в подземелье). Подключите сигнал player_entered.

signal player_entered(body: Node3D)

@export var target := ""


func _ready() -> void:
	body_entered.connect(func(b: Node3D) -> void: player_entered.emit(b))

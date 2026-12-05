extends RefCounted
## Действия управления героя (InputMap).
## Если действие уже задано в «Проект → Настройки проекта → Список действий», оно не трогается —
## так управление можно переназначить без правки кода.

## Действие → список клавиш/кнопок: "k" — физическая клавиша, "m" — кнопка мыши.
const ACTIONS := {
	"move_forward": [["k", KEY_W], ["k", KEY_UP]],
	"move_back": [["k", KEY_S], ["k", KEY_DOWN]],
	"move_left": [["k", KEY_A], ["k", KEY_LEFT]],
	"move_right": [["k", KEY_D], ["k", KEY_RIGHT]],
	"sprint": [["k", KEY_SHIFT]],
	"jump": [["k", KEY_SPACE]],
	"crouch": [["k", KEY_CTRL]],
	"dodge": [["k", KEY_ALT], ["k", KEY_C]],
	"attack": [["m", MOUSE_BUTTON_LEFT]],
	"aim_block": [["m", MOUSE_BUTTON_RIGHT]],
	"special": [["k", KEY_Q]],
	"ability": [["k", KEY_F]],
	"interact": [["k", KEY_E]],
	"sit": [["k", KEY_X]],
	"kneel": [["k", KEY_Z]],
	"inspect": [["k", KEY_G]],
	"sheathe": [["k", KEY_H]],
	"victory": [["k", KEY_B]],
	"walk_toggle": [["k", KEY_CAPSLOCK]],
	"hero_select": [["k", KEY_TAB]],
	"free_mouse": [["k", KEY_ESCAPE]],
}


static func ensure() -> void:
	for a in ACTIONS:
		if InputMap.has_action(a):
			continue
		InputMap.add_action(a, 0.2)
		for ev in ACTIONS[a]:
			if ev[0] == "k":
				var k := InputEventKey.new()
				k.physical_keycode = ev[1]
				InputMap.action_add_event(a, k)
			else:
				var m := InputEventMouseButton.new()
				m.button_index = ev[1]
				InputMap.action_add_event(a, m)

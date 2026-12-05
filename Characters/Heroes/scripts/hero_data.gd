extends RefCounted
## Данные трёх классов и шести героев (для экрана выбора и игрока).
## Выбор героя сохраняется в Engine meta "selected_hero" и переживает смену сцены.

const MODELS_DIR := "res://Characters/Heroes/models/"

const CLASSES := {
	"swordsman": {
		"title": "Мечник", "role": "Быстрый боец ближнего боя",
		"desc": "Мастер движения и техники меча. Лёгкая кожаная броня и разрезной плащ не сковывают движений: стремительные рывки, быстрые комбинации и смертоносные критические удары.",
		"personality": "Спокойный, дисциплинированный, умный, решительный и предельно сосредоточенный.",
		"weapon": "Катана с руническим клинком",
		"stats": {"Атака": 8, "Скорость": 9, "Защита": 4, "Здоровье": 5, "Дальность": 2},
		"hp": 100, "defense": 0.1, "walk": 3.2, "run": 8.5, "damage": 18, "attack_range": 2.2, "skill": "Рывок",
	},
	"paladin": {
		"title": "Паладин", "role": "Тяжёлый защитник передовой",
		"desc": "Самый сильный из героев. Массивные латы древней работы, священные руны и огромный двуручный меч. Стоит между опасностью и командой: высокая защита, оглушающие тяжёлые удары.",
		"personality": "Храбрый, благородный, ответственный, решительный и верный.",
		"weapon": "Двуручный меч с магическим ядром и щит с древним знаком",
		"stats": {"Атака": 9, "Скорость": 4, "Защита": 10, "Здоровье": 10, "Дальность": 3},
		"hp": 180, "defense": 0.45, "walk": 2.6, "run": 6.0, "damage": 32, "attack_range": 2.8, "skill": "Круговой удар",
	},
	"archer": {
		"title": "Лучник", "role": "Ловкий стрелок дальнего боя",
		"desc": "Небесный следопыт: находит пути между парящими островами и замечает угрозу издалека. Длинный лук, стрелы с разными наконечниками, быстрые увороты и точные выстрелы.",
		"personality": "Умный, наблюдательный, независимый, находчивый и любознательный.",
		"weapon": "Длинный лук с древними символами и колчан особых стрел",
		"stats": {"Атака": 7, "Скорость": 8, "Защита": 5, "Здоровье": 6, "Дальность": 10},
		"hp": 110, "defense": 0.2, "walk": 3.0, "run": 8.0, "damage": 22, "attack_range": 40.0, "skill": "Быстрый выстрел",
	},
}

const HEROES := {
	"kai": {"name": "Кай", "cls": "swordsman", "female": false, "height": 1.78, "scene": "Kai.scn"},
	"mei": {"name": "Мэй", "cls": "swordsman", "female": true, "height": 1.68, "scene": "Mei.scn"},
	"ryujin": {"name": "Рюдзин", "cls": "paladin", "female": false, "height": 1.92, "scene": "Ryujin.scn"},
	"hana": {"name": "Хана", "cls": "paladin", "female": true, "height": 1.78, "scene": "Hana.scn"},
	"ren": {"name": "Рэн", "cls": "archer", "female": false, "height": 1.75, "scene": "Ren.scn"},
	"yuna": {"name": "Юна", "cls": "archer", "female": true, "height": 1.65, "scene": "Yuna.scn"},
}

const CLASS_ORDER := ["swordsman", "paladin", "archer"]


static func hero_for(cls: String, female: bool) -> String:
	for id in HEROES:
		if HEROES[id]["cls"] == cls and HEROES[id]["female"] == female:
			return id
	return "kai"


static func scene_path(id: String) -> String:
	return MODELS_DIR + String(HEROES[id]["scene"])


static func class_of(id: String) -> Dictionary:
	return CLASSES[HEROES[id]["cls"]]


static func selected() -> String:
	if Engine.has_meta("selected_hero"):
		return String(Engine.get_meta("selected_hero"))
	return "kai"


static func select(id: String) -> void:
	Engine.set_meta("selected_hero", id)

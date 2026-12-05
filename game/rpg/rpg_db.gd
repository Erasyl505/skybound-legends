extends RefCounted
## SKYBOUND LEGENDS — база данных RPG: редкости, предметы, классы и характеристики, навыки, мобы, квесты,
## магазины, порталы, острова. Только данные и чистые функции — состояние игрока хранит GameState.

# ---------------------------------------------------------------- редкость

const RARITY := {
	"common": {"name": "Обычный", "color": Color(0.82, 0.82, 0.8), "k": 1.0},
	"uncommon": {"name": "Необычный", "color": Color(0.4, 0.9, 0.45), "k": 1.25},
	"rare": {"name": "Редкий", "color": Color(0.35, 0.6, 1.0), "k": 1.55},
	"epic": {"name": "Эпический", "color": Color(0.72, 0.42, 1.0), "k": 1.95},
	"legendary": {"name": "Легендарный", "color": Color(1.0, 0.62, 0.15), "k": 2.5},
	"mythic": {"name": "Мифический", "color": Color(1.0, 0.25, 0.35), "k": 3.2},
}
const RARITY_ORDER := ["common", "uncommon", "rare", "epic", "legendary", "mythic"]

const TYPES := {
	"weapon": "Оружие", "armor": "Броня", "artifact": "Артефакты", "potion": "Зелья",
	"material": "Материалы", "quest": "Квестовые", "resource": "Ресурсы",
}
const TYPE_ORDER := ["weapon", "armor", "artifact", "potion", "material", "quest", "resource"]
const SLOTS := {"weapon": "Оружие", "helmet": "Шлем", "armor": "Доспех", "boots": "Сапоги", "ring": "Кольцо"}
const SLOT_ORDER := ["weapon", "helmet", "armor", "boots", "ring"]

const STAT_NAMES := {
	"str": "Сила", "def": "Защита", "vit": "Здоровье", "end": "Выносливость", "agi": "Скорость", "mag": "Магическая сила",
}
const STAT_HINTS := {
	"str": "Увеличивает физический урон.", "def": "Уменьшает получаемый урон.", "vit": "Увеличивает максимальное здоровье.",
	"end": "Увеличивает запас энергии.", "agi": "Увеличивает скорость передвижения и шанс крита.", "mag": "Усиливает магические способности.",
}
const STAT_ORDER := ["str", "def", "vit", "end", "agi", "mag"]
const BONUS_NAMES := {"atk": "Атака", "armor": "Броня", "hp": "Здоровье", "sp": "Энергия", "mpow": "Сила магии", "crit": "Крит. шанс %", "speed": "Скорость %"}

const MAX_LEVEL := 40
const STAT_POINTS_PER_LEVEL := 3
const SKILL_POINTS_PER_LEVEL := 1
const INVENTORY_SIZE := 48
const MAX_UPGRADE := 10


static func xp_to_next(level: int) -> int:
	return int(round(70.0 * pow(float(level), 1.55) + 50.0))


# ---------------------------------------------------------------- классы
## Классы героев рода AURELION. Герои — модели из Characters/Heroes (по два героя на класс).
## role_tag — роль из задания: warrior / mage / ranger.

const CLASSES := {
	"swordsman": {
		"title": "Воин-мечник", "tag": "WARRIOR", "base_hp": 110.0, "base_dmg": 16.0, "base_armor": 8.0,
		"stats": {"str": 6, "def": 4, "vit": 4, "end": 5, "agi": 5, "mag": 1},
		"desc": "Специализация: ближний бой. Высокая физическая сила, хорошая защита, стремительные комбинации катаной.",
		"start_items": ["w_katana_1", "a_leather_1", "b_boots_1", "p_hp_s", "p_hp_s", "p_hp_s"],
		"dmg_stat": "str",
	},
	"paladin": {
		"title": "Паладин — маг Света", "tag": "MAGE", "base_hp": 120.0, "base_dmg": 18.0, "base_armor": 18.0,
		"stats": {"str": 3, "def": 5, "vit": 5, "end": 4, "agi": 2, "mag": 7},
		"desc": "Специализация: магия Света. Святые стрелы, освящение земли и исцеление; тяжёлый клинок с магическим ядром. Слабее в физической защите, чем кажется: латы держат удар, но магия — его главное оружие.",
		"start_items": ["w_greatsword_1", "a_plate_1", "b_boots_1", "p_hp_s", "p_hp_s", "p_sp_s"],
		"dmg_stat": "mag",
	},
	"archer": {
		"title": "Лучник-следопыт", "tag": "RANGER", "base_hp": 95.0, "base_dmg": 17.0, "base_armor": 10.0,
		"stats": {"str": 4, "def": 3, "vit": 4, "end": 5, "agi": 7, "mag": 2},
		"desc": "Специализация: дальний бой и скорость. Длинный лук, уклонения, град стрел и быстрые перемещения.",
		"start_items": ["w_bow_1", "a_leather_1", "b_boots_1", "p_hp_s", "p_hp_s", "p_hp_s"],
		"dmg_stat": "agi",
	},
}

# ---------------------------------------------------------------- навыки (1–4 на клавишах 3/4, ранги за очки навыков)

const SKILLS := {
	"swordsman": [
		{"id": "sw_whirl", "name": "Стальной вихрь", "unlock": 2, "cost": 30, "cd": 8.0, "kind": "nova", "k": 1.6, "radius": 4.2,
			"desc": "Круговой удар по всем врагам рядом.", "fx": Color(0.7, 0.85, 1.0), "anim": "spin"},
		{"id": "sw_wave", "name": "Рассекающая волна", "unlock": 5, "cost": 35, "cd": 10.0, "kind": "bolt", "k": 2.0, "speed": 26.0,
			"desc": "Волна стали летит вперёд и режет всех на пути.", "fx": Color(0.55, 0.8, 1.0), "pierce": true, "anim": "heavy"},
		{"id": "sw_focus", "name": "Боевой транс", "unlock": 10, "cost": 40, "cd": 30.0, "kind": "buff", "k": 0.35, "time": 10.0,
			"desc": "На 10 секунд урон +35% и восстановление энергии.", "fx": Color(1.0, 0.85, 0.4), "anim": "victory"},
	],
	"paladin": [
		{"id": "pl_bolt", "name": "Святая стрела", "unlock": 1, "cost": 18, "cd": 1.6, "kind": "bolt", "k": 1.5, "speed": 30.0,
			"desc": "Сгусток Света летит в цель. Урон растёт от магической силы.", "fx": Color(1.0, 0.9, 0.5), "magic": true, "anim": "shield_bash"},
		{"id": "pl_heal", "name": "Исцеляющий свет", "unlock": 3, "cost": 40, "cd": 14.0, "kind": "heal", "k": 0.3,
			"desc": "Восстанавливает 30% здоровья (+ от магии).", "fx": Color(0.6, 1.0, 0.6), "magic": true, "anim": "victory"},
		{"id": "pl_nova", "name": "Освящение", "unlock": 6, "cost": 45, "cd": 11.0, "kind": "nova", "k": 2.4, "radius": 6.0,
			"desc": "Взрыв святой магии вокруг паладина.", "fx": Color(1.0, 0.95, 0.6), "magic": true, "anim": "ground_slam"},
	],
	"archer": [
		{"id": "ar_rain", "name": "Град стрел", "unlock": 2, "cost": 32, "cd": 9.0, "kind": "rain", "k": 1.7, "radius": 5.0,
			"desc": "Стрелы падают с неба в точку прицела.", "fx": Color(0.7, 1.0, 0.6), "anim": "special"},
		{"id": "ar_frost", "name": "Ледяная стрела", "unlock": 5, "cost": 28, "cd": 6.0, "kind": "bolt", "k": 2.2, "speed": 45.0,
			"desc": "Пробивает цель и замедляет её.", "fx": Color(0.6, 0.85, 1.0), "slow": 0.5, "anim": "release"},
		{"id": "ar_evade", "name": "Тень ветра", "unlock": 10, "cost": 30, "cd": 20.0, "kind": "buff", "k": 0.3, "time": 8.0,
			"desc": "На 8 секунд скорость +30% и уклонение от атак.", "fx": Color(0.6, 1.0, 0.9), "anim": "victory"},
	],
}

# ---------------------------------------------------------------- предметы
## stats: atk, armor, hp, sp, mpow, crit, speed, а также str/def/vit/end/agi/mag.
## cls — для какого класса (пусто — для всех). lvl — требуемый уровень.

const ITEMS := {
	# --- оружие мечника
	"w_katana_1": {"name": "Тренировочная катана", "type": "weapon", "slot": "weapon", "cls": "swordsman", "rarity": "common", "lvl": 1, "price": 40, "stats": {"atk": 4}, "desc": "Лёгкий клинок новичка."},
	"w_katana_2": {"name": "Катана лесного стража", "type": "weapon", "slot": "weapon", "cls": "swordsman", "rarity": "uncommon", "lvl": 5, "price": 260, "stats": {"atk": 11, "agi": 1}, "desc": "Сталь с зелёной гравировкой."},
	"w_katana_3": {"name": "Пламенный клинок", "type": "weapon", "slot": "weapon", "cls": "swordsman", "rarity": "rare", "lvl": 12, "price": 980, "stats": {"atk": 24, "str": 2, "crit": 4}, "desc": "Закалён в лаве Пепельного вулкана."},
	"w_katana_4": {"name": "Инеевый танец", "type": "weapon", "slot": "weapon", "cls": "swordsman", "rarity": "epic", "lvl": 19, "price": 2600, "stats": {"atk": 40, "agi": 3, "crit": 6}, "desc": "Клинок тоньше льдинки и прочнее скалы."},
	"w_katana_5": {"name": "Клинок AURELION", "type": "weapon", "slot": "weapon", "cls": "swordsman", "rarity": "legendary", "lvl": 25, "price": 7000, "stats": {"atk": 62, "str": 5, "crit": 8}, "desc": "Меч Стража Леса, ожидавший потомка триста лет."},
	# --- оружие паладина (маг Света)
	"w_greatsword_1": {"name": "Меч послушника", "type": "weapon", "slot": "weapon", "cls": "paladin", "rarity": "common", "lvl": 1, "price": 45, "stats": {"atk": 5, "mpow": 3}, "desc": "Тяжёлый, но верный."},
	"w_greatsword_2": {"name": "Клинок рассвета", "type": "weapon", "slot": "weapon", "cls": "paladin", "rarity": "uncommon", "lvl": 5, "price": 280, "stats": {"atk": 10, "mpow": 8}, "desc": "Руны на клинке теплеют в руке."},
	"w_greatsword_3": {"name": "Солнечный жезл-меч", "type": "weapon", "slot": "weapon", "cls": "paladin", "rarity": "rare", "lvl": 12, "price": 1020, "stats": {"atk": 18, "mpow": 20, "mag": 2}, "desc": "Магическое ядро сияет светом утра."},
	"w_greatsword_4": {"name": "Северная заря", "type": "weapon", "slot": "weapon", "cls": "paladin", "rarity": "epic", "lvl": 19, "price": 2700, "stats": {"atk": 28, "mpow": 36, "mag": 3}, "desc": "Сияние полярного неба в клинке."},
	"w_greatsword_5": {"name": "Свет AURELION", "type": "weapon", "slot": "weapon", "cls": "paladin", "rarity": "legendary", "lvl": 25, "price": 7200, "stats": {"atk": 40, "mpow": 58, "mag": 5}, "desc": "Сердце магии Стража Пламени."},
	# --- оружие лучника
	"w_bow_1": {"name": "Охотничий лук", "type": "weapon", "slot": "weapon", "cls": "archer", "rarity": "common", "lvl": 1, "price": 40, "stats": {"atk": 4}, "desc": "Тугая тетива, гибкое дерево."},
	"w_bow_2": {"name": "Лук лесного следопыта", "type": "weapon", "slot": "weapon", "cls": "archer", "rarity": "uncommon", "lvl": 5, "price": 260, "stats": {"atk": 11, "agi": 1}, "desc": "Ни один выстрел не пропадает."},
	"w_bow_3": {"name": "Пепельный длинный лук", "type": "weapon", "slot": "weapon", "cls": "archer", "rarity": "rare", "lvl": 12, "price": 980, "stats": {"atk": 23, "agi": 2, "crit": 5}, "desc": "Стрелы оставляют огненный след."},
	"w_bow_4": {"name": "Ледяной коготь", "type": "weapon", "slot": "weapon", "cls": "archer", "rarity": "epic", "lvl": 19, "price": 2600, "stats": {"atk": 39, "agi": 3, "crit": 7}, "desc": "Лук из рога северного зверя."},
	"w_bow_5": {"name": "Ветер AURELION", "type": "weapon", "slot": "weapon", "cls": "archer", "rarity": "legendary", "lvl": 25, "price": 7000, "stats": {"atk": 60, "agi": 5, "crit": 10}, "desc": "Лук Стража Льда."},
	# --- броня
	"a_leather_1": {"name": "Кожаная куртка", "type": "armor", "slot": "armor", "rarity": "common", "lvl": 1, "price": 35, "stats": {"armor": 5}, "desc": "Защищает от царапин и холода."},
	"a_plate_1": {"name": "Латы послушника", "type": "armor", "slot": "armor", "cls": "paladin", "rarity": "common", "lvl": 1, "price": 50, "stats": {"armor": 9}, "desc": "Тяжёлые, но надёжные."},
	"a_ranger_2": {"name": "Плащ рейнджера", "type": "armor", "slot": "armor", "rarity": "uncommon", "lvl": 5, "price": 240, "stats": {"armor": 12, "agi": 1}, "desc": "Зелёная шерсть и кожаные вставки."},
	"a_chain_2": {"name": "Кольчуга стражника", "type": "armor", "slot": "armor", "rarity": "uncommon", "lvl": 6, "price": 300, "stats": {"armor": 16, "hp": 15}, "desc": "Кольца плотно подогнаны."},
	"a_ember_3": {"name": "Доспех пепла", "type": "armor", "slot": "armor", "rarity": "rare", "lvl": 12, "price": 1100, "stats": {"armor": 30, "hp": 40, "def": 2}, "desc": "Чернёная сталь с тлеющими швами."},
	"a_frost_4": {"name": "Меха ледяного короля", "type": "armor", "slot": "armor", "rarity": "epic", "lvl": 19, "price": 2900, "stats": {"armor": 48, "hp": 80, "def": 3}, "desc": "Хранит тепло даже в метель."},
	"h_cap_1": {"name": "Кожаный капюшон", "type": "armor", "slot": "helmet", "rarity": "common", "lvl": 1, "price": 25, "stats": {"armor": 2}, "desc": "Простой капюшон."},
	"h_helm_2": {"name": "Стальной шлем", "type": "armor", "slot": "helmet", "rarity": "uncommon", "lvl": 6, "price": 210, "stats": {"armor": 7, "hp": 10}, "desc": "Вмятины говорят о былых битвах."},
	"h_ember_3": {"name": "Рогатая маска пепла", "type": "armor", "slot": "helmet", "rarity": "rare", "lvl": 13, "price": 900, "stats": {"armor": 14, "str": 2}, "desc": "Маска огненных стражей."},
	"h_frost_4": {"name": "Корона инея", "type": "armor", "slot": "helmet", "rarity": "epic", "lvl": 20, "price": 2400, "stats": {"armor": 22, "mag": 3, "hp": 40}, "desc": "Венец северных королей."},
	"b_boots_1": {"name": "Походные сапоги", "type": "armor", "slot": "boots", "rarity": "common", "lvl": 1, "price": 25, "stats": {"armor": 2, "speed": 2}, "desc": "Стоптаны дорогами Гавани."},
	"b_swift_2": {"name": "Сапоги ветра", "type": "armor", "slot": "boots", "rarity": "uncommon", "lvl": 5, "price": 230, "stats": {"armor": 5, "speed": 6}, "desc": "Шаг лёгок, как у лани."},
	"b_ember_3": {"name": "Сапоги лавоходца", "type": "armor", "slot": "boots", "rarity": "rare", "lvl": 12, "price": 860, "stats": {"armor": 10, "speed": 8, "end": 2}, "desc": "Не горят даже на раскалённом камне."},
	"r_copper_1": {"name": "Медное кольцо", "type": "armor", "slot": "ring", "rarity": "uncommon", "lvl": 3, "price": 160, "stats": {"crit": 3, "sp": 10}, "desc": "Тёплое на ощупь."},
	"r_ruby_3": {"name": "Кольцо с рубином", "type": "armor", "slot": "ring", "rarity": "rare", "lvl": 11, "price": 1200, "stats": {"str": 3, "crit": 5}, "desc": "Рубин вспыхивает в бою."},
	"r_sapphire_4": {"name": "Кольцо с сапфиром", "type": "armor", "slot": "ring", "rarity": "epic", "lvl": 18, "price": 2800, "stats": {"mag": 4, "mpow": 15, "sp": 30}, "desc": "Холодное, как зимняя ночь."},
	"r_aurelion": {"name": "Перстень Хранителя", "type": "armor", "slot": "ring", "rarity": "mythic", "lvl": 26, "price": 0, "stats": {"str": 6, "mag": 6, "vit": 6, "crit": 8}, "desc": "Награда за победу над Азраком. Знак Хранителя Равновесия.", "nosell": true},
	# --- зелья
	"p_hp_s": {"name": "Малое зелье здоровья", "type": "potion", "rarity": "common", "lvl": 1, "price": 20, "stack": 20, "use": {"hp": 60}, "desc": "Восстанавливает 60 здоровья."},
	"p_hp_m": {"name": "Зелье здоровья", "type": "potion", "rarity": "uncommon", "lvl": 8, "price": 60, "stack": 20, "use": {"hp": 180}, "desc": "Восстанавливает 180 здоровья."},
	"p_hp_l": {"name": "Большое зелье здоровья", "type": "potion", "rarity": "rare", "lvl": 16, "price": 150, "stack": 20, "use": {"hp": 420}, "desc": "Восстанавливает 420 здоровья."},
	"p_sp_s": {"name": "Зелье энергии", "type": "potion", "rarity": "common", "lvl": 1, "price": 18, "stack": 20, "use": {"sp": 100}, "desc": "Полностью восстанавливает энергию."},
	"p_elixir": {"name": "Эликсир силы", "type": "potion", "rarity": "epic", "lvl": 10, "price": 400, "stack": 10, "use": {"buff_dmg": 0.25, "time": 60.0}, "desc": "Урон +25% на 60 секунд."},
	"p_pet": {"name": "Лакомство для питомца", "type": "potion", "rarity": "uncommon", "lvl": 1, "price": 45, "stack": 20, "use": {"pet_xp": 60}, "desc": "Питомец получает 60 опыта."},
	# --- материалы
	"m_ore": {"name": "Железная руда", "type": "material", "rarity": "common", "price": 8, "stack": 99, "desc": "Нужна кузнецу для улучшений.", "gem": "GEM_07_Onyx"},
	"m_hide": {"name": "Звериная шкура", "type": "material", "rarity": "common", "price": 6, "stack": 99, "desc": "Шкура лесного зверя."},
	"m_slime": {"name": "Слизь", "type": "material", "rarity": "common", "price": 4, "stack": 99, "desc": "Липкая и светится в темноте."},
	"m_fang": {"name": "Волчий клык", "type": "material", "rarity": "common", "price": 7, "stack": 99, "desc": "Охотники ценят такие трофеи."},
	"m_goblin_ear": {"name": "Гоблинский амулет", "type": "material", "rarity": "uncommon", "price": 14, "stack": 99, "desc": "Грубый амулет из костей и меди."},
	"m_silk": {"name": "Паучий шёлк", "type": "material", "rarity": "uncommon", "price": 15, "stack": 99, "desc": "Прочнее стальной нити."},
	"m_bone": {"name": "Древняя кость", "type": "material", "rarity": "uncommon", "price": 16, "stack": 99, "desc": "Кость нежити с мерцающими рунами."},
	"m_ember": {"name": "Тлеющий уголь", "type": "material", "rarity": "uncommon", "price": 22, "stack": 99, "desc": "Не гаснет никогда.", "gem": "GEM_11_FireCrystal"},
	"m_scale": {"name": "Огненная чешуя", "type": "material", "rarity": "rare", "price": 35, "stack": 99, "desc": "Чешуя огненной ящерицы.", "gem": "GEM_01_Ruby"},
	"m_frost": {"name": "Вечный лёд", "type": "material", "rarity": "rare", "price": 40, "stack": 99, "desc": "Не тает даже у огня.", "gem": "GEM_12_IceCrystal"},
	"m_crystal": {"name": "Кристалл маны", "type": "material", "rarity": "epic", "price": 120, "stack": 99, "desc": "Нужен для высших улучшений.", "gem": "GEM_09_ManaCrystal"},
	"r_ruby": {"name": "Рубин", "type": "resource", "rarity": "rare", "price": 90, "stack": 99, "desc": "Драгоценный камень.", "gem": "GEM_01_Ruby"},
	"r_sapphire": {"name": "Сапфир", "type": "resource", "rarity": "rare", "price": 90, "stack": 99, "desc": "Драгоценный камень.", "gem": "GEM_02_Sapphire"},
	"r_emerald": {"name": "Изумруд", "type": "resource", "rarity": "rare", "price": 90, "stack": 99, "desc": "Драгоценный камень.", "gem": "GEM_03_Emerald"},
	"r_amethyst": {"name": "Аметист", "type": "resource", "rarity": "uncommon", "price": 55, "stack": 99, "desc": "Драгоценный камень.", "gem": "GEM_04_Amethyst"},
	"r_diamond": {"name": "Алмаз", "type": "resource", "rarity": "epic", "price": 260, "stack": 99, "desc": "Редчайший камень.", "gem": "GEM_05_Diamond"},
	"r_topaz": {"name": "Топаз", "type": "resource", "rarity": "uncommon", "price": 50, "stack": 99, "desc": "Драгоценный камень.", "gem": "GEM_06_Topaz"},
	# --- квестовые
	"q_medallion": {"name": "Медальон AURELION", "type": "quest", "rarity": "mythic", "price": 0, "desc": "Старый семейный медальон с незнакомым знаком: солнце, пламя и снежинка в одном круге. Он тёплый, будто живой.", "nosell": true},
	"q_license": {"name": "Удостоверение авантюриста", "type": "quest", "rarity": "uncommon", "price": 0, "desc": "Ранг F. Выдано Гильдией авантюристов Изумрудной Гавани.", "nosell": true},
	"q_shard": {"name": "Осколок древней печати", "type": "quest", "rarity": "rare", "price": 0, "desc": "Камень с руной. На нём тот же знак, что и на твоём медальоне…", "nosell": true},
	"q_record": {"name": "Летопись пепла", "type": "quest", "rarity": "epic", "price": 0, "desc": "Обугленная летопись о трёх стражах рода AURELION.", "nosell": true},
	"q_archive": {"name": "Ключ ледяного архива", "type": "quest", "rarity": "epic", "price": 0, "desc": "Ключ из вечного льда с гербом AURELION.", "nosell": true},
	"q_collar": {"name": "Ошейник щенка", "type": "quest", "rarity": "uncommon", "price": 0, "desc": "Маленький кожаный ошейник. Нашёлся на тропе в лесу.", "nosell": true},
}

## Сюжетные артефакты (тип artifact). id совпадают с гнёздами Великих врат.
## Исторические id гнёзд сохранены ради совместимости сцен и сохранений.
const ARTIFACT_ITEMS := {
	"core_magma_tyrant": {"name": "Сердце Углей", "en": "HEART OF EMBERS", "type": "artifact", "rarity": "legendary", "price": 0, "nosell": true,
		"desc": "Пылающее сердце Магмового Голема. Хранит частицу Огня — разрушения и силы. Первая печать Азрака.", "stats": {"atk": 6, "str": 2}},
	"heart_colossus": {"name": "Артефакт Природы", "en": "ARTIFACT OF NATURE", "type": "artifact", "rarity": "legendary", "price": 0, "nosell": true,
		"desc": "Живой изумрудный росток в оправе из корней. Магма-Лорд пленил печать Природы — потому Пепельный остров и сгорел дотла.", "stats": {"vit": 3, "hp": 60}},
	"heart_frost_yeti": {"name": "Артефакт Льда", "en": "ARTIFACT OF THE FROST", "type": "artifact", "rarity": "legendary", "price": 0, "nosell": true,
		"desc": "Кристалл вечного льда, в котором застыло мгновение. Печать Вечности, что хранил Ледяной Титан.", "stats": {"def": 3, "armor": 15}},
}


static func item(id: String) -> Dictionary:
	if ITEMS.has(id):
		return ITEMS[id]
	if ARTIFACT_ITEMS.has(id):
		return ARTIFACT_ITEMS[id]
	return {}


static func item_name(id: String) -> String:
	return String(item(id).get("name", id))


static func rarity_color(r: String) -> Color:
	return RARITY.get(r, RARITY["common"])["color"]


static func stack_max(id: String) -> int:
	return int(item(id).get("stack", 1))


static func sell_price(id: String, upgrade: int = 0) -> int:
	var d := item(id)
	if d.get("nosell", false):
		return 0
	return int(round(float(d.get("price", 0)) * 0.4 * (1.0 + upgrade * 0.25)))


## Стоимость улучшения в кузнице: [монеты, {материал: кол-во}].
static func upgrade_cost(id: String, level: int) -> Array:
	var d := item(id)
	var base := maxf(30.0, float(d.get("price", 50)) * 0.35)
	var gold := int(round(base * (1.0 + level * 0.6)))
	var mats := {"m_ore": 2 + level}
	if level >= 3:
		mats["m_ember"] = level - 2
	if level >= 6:
		mats["m_frost"] = level - 5
	if level >= 8:
		mats["m_crystal"] = 1
	return [gold, mats]


## Шанс успеха улучшения (после +5 возможна неудача; предмет не ломается).
static func upgrade_chance(level: int) -> float:
	return 1.0 if level < 5 else clampf(1.0 - (level - 4) * 0.12, 0.35, 1.0)


# ---------------------------------------------------------------- мобы
## model: модель (см. mob_models.gd). lv: [мин, макс]. hp/dmg — множители. ranged — стреляет снарядами.

const MOBS := {
	# Emerald Haven
	"slime": {"name": "Лесной слизень", "model": "slime", "color": Color(0.35, 0.85, 0.35), "lv": [1, 3], "hp": 0.8, "dmg": 0.7, "speed": 2.4, "aggro": 9.0, "reach": 1.6, "loot": [["m_slime", 0.7, 1, 2], ["p_hp_s", 0.1, 1, 1]], "xp": 0.8, "sfx": "slime"},
	"wolf": {"name": "Серый волк", "model": "wolf", "color": Color(0.45, 0.43, 0.42), "lv": [2, 5], "hp": 1.0, "dmg": 1.0, "speed": 6.0, "aggro": 16.0, "reach": 1.9, "loot": [["m_hide", 0.6, 1, 2], ["m_fang", 0.5, 1, 1]], "xp": 1.0, "sfx": "growl", "pack": true},
	"goblin": {"name": "Гоблин-налётчик", "model": "puglin", "color": Color(0.55, 0.85, 0.4), "lv": [3, 6], "hp": 1.0, "dmg": 1.1, "speed": 4.2, "aggro": 15.0, "reach": 1.9, "loot": [["m_goblin_ear", 0.55, 1, 1], ["m_ore", 0.35, 1, 2], ["r_topaz", 0.04, 1, 1]], "xp": 1.1, "sfx": "growl", "gold": 1.4},
	"boar": {"name": "Дикий кабан", "model": "boar", "color": Color(0.42, 0.3, 0.22), "lv": [4, 6], "hp": 1.4, "dmg": 1.2, "speed": 5.0, "aggro": 12.0, "reach": 2.2, "loot": [["m_hide", 0.8, 1, 3]], "xp": 1.2, "sfx": "growl", "charge": true},
	"spider": {"name": "Лесной паук", "model": "spider", "color": Color(0.22, 0.2, 0.18), "lv": [5, 8], "hp": 0.9, "dmg": 1.25, "speed": 5.2, "aggro": 13.0, "reach": 2.0, "loot": [["m_silk", 0.6, 1, 2], ["r_amethyst", 0.04, 1, 1]], "xp": 1.15, "sfx": "bones"},
	"orc": {"name": "Орк-громила", "model": "orc", "color": Color(0.38, 0.55, 0.28), "lv": [7, 10], "hp": 1.8, "dmg": 1.4, "speed": 3.6, "aggro": 16.0, "reach": 2.6, "scale": 1.35, "loot": [["m_ore", 0.6, 1, 3], ["h_helm_2", 0.06, 1, 1], ["r_emerald", 0.05, 1, 1]], "xp": 1.6, "sfx": "growl", "gold": 2.0},
	"skel_warrior": {"name": "Скелет-воин", "model": "skeleton_warrior", "color": Color(0.9, 0.88, 0.8), "lv": [6, 9], "hp": 1.2, "dmg": 1.2, "speed": 3.4, "aggro": 14.0, "reach": 2.1, "loot": [["m_bone", 0.6, 1, 2], ["m_ore", 0.3, 1, 1], ["a_chain_2", 0.04, 1, 1]], "xp": 1.3, "sfx": "bones"},
	"skel_archer": {"name": "Скелет-лучник", "model": "skeleton_archer", "color": Color(0.9, 0.88, 0.8), "lv": [6, 9], "hp": 0.85, "dmg": 1.0, "speed": 3.0, "aggro": 22.0, "reach": 18.0, "ranged": "arrow", "loot": [["m_bone", 0.6, 1, 2], ["w_bow_2", 0.03, 1, 1]], "xp": 1.3, "sfx": "bones"},
	# Infernal Dominion
	"fire_imp": {"name": "Огненный бес", "model": "orc", "color": Color(1.0, 0.45, 0.2), "lv": [11, 14], "hp": 1.0, "dmg": 1.1, "speed": 4.6, "aggro": 16.0, "reach": 2.0, "loot": [["m_ember", 0.5, 1, 2], ["r_ruby", 0.04, 1, 1]], "xp": 1.1, "sfx": "fire_cast", "glow": Color(1.0, 0.4, 0.1)},
	"fire_wolf": {"name": "Огненный волк", "model": "wolf", "color": Color(0.25, 0.1, 0.08), "lv": [11, 13], "hp": 1.0, "dmg": 1.1, "speed": 6.5, "aggro": 17.0, "reach": 2.0, "loot": [["m_hide", 0.5, 1, 2], ["m_ember", 0.35, 1, 1]], "xp": 1.0, "sfx": "growl", "glow": Color(1.0, 0.35, 0.05), "pack": true},
	"fire_lizard": {"name": "Огненная ящерица", "model": "lizard", "color": Color(0.7, 0.2, 0.08), "lv": [12, 15], "hp": 1.1, "dmg": 1.15, "speed": 5.0, "aggro": 14.0, "reach": 12.0, "ranged": "fire", "loot": [["m_scale", 0.55, 1, 2]], "xp": 1.15, "sfx": "fire_cast", "glow": Color(1.0, 0.5, 0.1)},
	"magma_slime": {"name": "Магмовый слизень", "model": "slime", "color": Color(0.95, 0.35, 0.08), "lv": [11, 13], "hp": 1.0, "dmg": 0.9, "speed": 2.6, "aggro": 10.0, "reach": 1.8, "loot": [["m_ember", 0.6, 1, 2], ["m_slime", 0.4, 1, 2]], "xp": 0.9, "sfx": "lava", "glow": Color(1.0, 0.45, 0.05)},
	"griffin": {"name": "Пламенный грифон", "model": "griffin", "color": Color(0.6, 0.28, 0.12), "lv": [14, 17], "hp": 1.3, "dmg": 1.3, "speed": 7.0, "aggro": 22.0, "reach": 2.6, "flying": true, "loot": [["m_ember", 0.6, 1, 3], ["w_bow_3", 0.03, 1, 1], ["r_ruby", 0.06, 1, 1]], "xp": 1.5, "sfx": "roar_big", "glow": Color(1.0, 0.5, 0.1)},
	"fire_golem": {"name": "Малый огненный голем", "model": "rockgolem", "color": Color(0.2, 0.16, 0.14), "lv": [15, 18], "hp": 2.0, "dmg": 1.5, "speed": 2.8, "aggro": 13.0, "reach": 2.6, "loot": [["m_ore", 0.7, 2, 4], ["m_ember", 0.5, 1, 2], ["a_ember_3", 0.04, 1, 1]], "xp": 1.8, "sfx": "hit_stone", "glow": Color(1.0, 0.4, 0.05), "scale": 1.0},
	# Frostfall Kingdom
	"ice_wolf": {"name": "Ледяной волк", "model": "wolf", "color": Color(0.78, 0.86, 0.95), "lv": [19, 22], "hp": 1.0, "dmg": 1.1, "speed": 6.8, "aggro": 18.0, "reach": 2.0, "loot": [["m_hide", 0.5, 1, 2], ["m_frost", 0.3, 1, 1]], "xp": 1.0, "sfx": "growl", "glow": Color(0.5, 0.8, 1.0), "pack": true},
	"ice_spider": {"name": "Ледяной паук", "model": "spider", "color": Color(0.6, 0.75, 0.9), "lv": [20, 23], "hp": 1.0, "dmg": 1.3, "speed": 5.4, "aggro": 14.0, "reach": 2.0, "loot": [["m_silk", 0.6, 1, 2], ["m_frost", 0.3, 1, 1]], "xp": 1.15, "sfx": "ice_cast", "glow": Color(0.5, 0.85, 1.0)},
	"snow_golem": {"name": "Снежный голем", "model": "rockgolem", "color": Color(0.88, 0.92, 0.98), "lv": [21, 24], "hp": 2.1, "dmg": 1.5, "speed": 2.8, "aggro": 13.0, "reach": 2.7, "loot": [["m_frost", 0.6, 1, 3], ["m_ore", 0.5, 1, 3], ["a_frost_4", 0.03, 1, 1]], "xp": 1.8, "sfx": "ice_shatter", "glow": Color(0.55, 0.85, 1.0)},
	"snow_troll": {"name": "Снежный тролль", "model": "yeti", "color": Color(0.85, 0.9, 1.0), "lv": [22, 26], "hp": 2.4, "dmg": 1.7, "speed": 3.8, "aggro": 16.0, "reach": 2.8, "scale": 0.85, "loot": [["m_hide", 0.7, 2, 3], ["m_frost", 0.5, 1, 2], ["r_diamond", 0.03, 1, 1], ["w_katana_4", 0.02, 1, 1]], "xp": 2.0, "sfx": "roar_big"},
	"frost_spirit": {"name": "Морозный дух", "model": "spirit", "color": Color(0.6, 0.85, 1.0), "lv": [20, 25], "hp": 0.8, "dmg": 1.2, "speed": 4.0, "aggro": 20.0, "reach": 14.0, "ranged": "ice", "flying": true, "loot": [["m_frost", 0.5, 1, 2], ["m_crystal", 0.05, 1, 1], ["r_sapphire", 0.05, 1, 1]], "xp": 1.3, "sfx": "ice_cast", "glow": Color(0.5, 0.85, 1.0)},
	"ice_skeleton": {"name": "Ледяной скелет", "model": "skeleton_warrior", "color": Color(0.7, 0.85, 1.0), "lv": [22, 25], "hp": 1.4, "dmg": 1.4, "speed": 3.6, "aggro": 15.0, "reach": 2.1, "loot": [["m_bone", 0.6, 1, 2], ["m_frost", 0.4, 1, 2]], "xp": 1.4, "sfx": "bones", "glow": Color(0.5, 0.85, 1.0)},
	# слуги Азрака
	"shade": {"name": "Тень Азрака", "model": "skeleton_warrior", "color": Color(0.25, 0.15, 0.35), "lv": [26, 28], "hp": 1.2, "dmg": 1.3, "speed": 4.4, "aggro": 30.0, "reach": 2.1, "loot": [["m_crystal", 0.15, 1, 1]], "xp": 1.0, "sfx": "bones", "glow": Color(0.7, 0.3, 1.0)},
}


static func mob_hp(level: int, k: float) -> float:
	return (34.0 + level * 20.0 + pow(level, 1.6) * 2.4) * k


static func mob_dmg(level: int, k: float) -> float:
	return (5.0 + level * 2.6) * k


static func mob_xp(level: int, k: float) -> int:
	return int(round((10.0 + pow(level, 1.35) * 6.0) * k))


static func mob_gold(level: int, k: float) -> int:
	return int(round((2.0 + level * 1.4) * k))


# ---------------------------------------------------------------- боссы

const BOSSES := {
	"magma_golem": {"name": "Магмовый Голем", "en": "MAGMA GOLEM", "level": 9, "hp": 2000.0, "dmg": 28.0, "xp": 900, "gold": 400, "artifact": "core_magma_tyrant",
		"loot": [["w_katana_3", 0.0, 1, 1], ["m_ember", 1.0, 3, 5], ["r_ruby", 0.6, 1, 1]], "music": "boss"},
	"magma_lord": {"name": "Магма-Лорд", "en": "MAGMA LORD", "level": 17, "hp": 5200.0, "dmg": 50.0, "xp": 2600, "gold": 1200, "artifact": "heart_colossus",
		"loot": [["m_scale", 1.0, 3, 5], ["m_crystal", 0.8, 1, 2], ["r_diamond", 0.5, 1, 1]], "music": "boss"},
	"frost_titan": {"name": "Ледяной Титан", "en": "FROST TITAN", "level": 25, "hp": 10500.0, "dmg": 74.0, "xp": 6000, "gold": 2500, "artifact": "heart_frost_yeti",
		"loot": [["m_frost", 1.0, 4, 6], ["m_crystal", 1.0, 2, 3], ["r_sapphire", 0.7, 1, 2]], "music": "boss"},
	"stone_colossus": {"name": "Древний Каменный Голем", "en": "ANCIENT STONE GOLEM", "level": 12, "hp": 3200.0, "dmg": 38.0, "xp": 1500, "gold": 600, "artifact": "",
		"loot": [["m_ore", 1.0, 3, 5], ["m_bone", 0.8, 2, 3], ["r_emerald", 0.5, 1, 1]], "music": "boss"},
	"azrak": {"name": "Азрак, Падший Хранитель", "en": "AZRAK, THE FALLEN GUARDIAN", "level": 30, "hp": 18000.0, "dmg": 95.0, "xp": 20000, "gold": 10000, "artifact": "",
		"loot": [["r_aurelion", 1.0, 1, 1]], "music": "final"},
}

# ---------------------------------------------------------------- острова и уровни доступа

const ISLANDS := {
	"emerald": {"name": "Изумрудная Гавань", "en": "EMERALD HAVEN", "scene": "res://game/First_Island_World.scn", "music": "village", "level": [1, 10]},
	"infernal": {"name": "Пепельное Владычество", "en": "INFERNAL DOMINION", "scene": "res://game/Infernal_World.tscn", "music": "fire", "level": [11, 18]},
	"frostfall": {"name": "Королевство Вечного Льда", "en": "FROSTFALL KINGDOM", "scene": "res://game/Frostfall_World.tscn", "music": "winter", "level": [19, 26]},
}
const DUNGEON_LEVEL := {"undead": 6, "volcano": 13, "frost": 20, "final": 24}

# ---------------------------------------------------------------- магазины

const SHOPS := {
	"emerald_general": ["p_hp_s", "p_hp_m", "p_sp_s", "p_pet", "h_cap_1", "b_boots_1", "a_leather_1", "b_swift_2", "a_ranger_2", "r_copper_1", "m_ore"],
	"emerald_smith": ["w_katana_2", "w_greatsword_2", "w_bow_2", "a_chain_2", "h_helm_2", "m_ore"],
	"emerald_alchemist": ["p_hp_s", "p_hp_m", "p_sp_s", "p_elixir", "p_pet"],
	"infernal_general": ["p_hp_m", "p_hp_l", "p_sp_s", "p_elixir", "p_pet", "w_katana_3", "w_greatsword_3", "w_bow_3", "a_ember_3", "h_ember_3", "b_ember_3", "r_ruby_3", "m_ore", "m_ember"],
	"frost_general": ["p_hp_l", "p_sp_s", "p_elixir", "p_pet", "w_katana_4", "w_greatsword_4", "w_bow_4", "a_frost_4", "h_frost_4", "r_sapphire_4", "m_ore", "m_frost", "m_crystal"],
}

# ---------------------------------------------------------------- квесты
## objectives: talk (npc), kill (mob, n), collect (item, n), reach (place id), flag (story flag), boss (boss id), level (n).
## chapter: 1..4. main: true — сюжетный (нельзя отказаться).

const QUESTS := {
	# ---- Пролог: утро в Изумрудной Гавани
	"c0_home": {"title": "Утро наследника", "chapter": 1, "main": true, "giver": "", "next": "c1_guild",
		"desc": "Рассвет над деревней. Сегодня ты станешь авантюристом — но сначала возьми семейный медальон и попрощайся с соседями.",
		"obj": [{"t": "flag", "id": "medallion_taken", "text": "Взять семейный медальон со стола у дома"},
			{"t": "talk", "id": "healer", "text": "Попрощаться с травницей Зоряной"},
			{"t": "talk", "id": "merchant", "text": "Попрощаться с торговцем Радимом на площади"}],
		"reward": {"xp": 40, "gold": 20, "items": ["p_hp_s", "p_hp_s"]}},
	# ---- Глава 1. THE LOST KINGDOM
	"c1_guild": {"title": "Первые шаги", "chapter": 1, "main": true, "giver": "", "next": "c1_elder",
		"desc": "Сегодня тот самый день: пора стать авантюристом. Гильдия — на главной площади деревни.",
		"obj": [{"t": "talk", "id": "registrar", "text": "Поговорить с регистратором Гильдии"},
			{"t": "flag", "id": "license", "text": "Получить удостоверение авантюриста"},
			{"t": "talk", "id": "hunter", "text": "Принять первое задание у охотника Бранна"},
			{"t": "reach", "id": "forest_edge", "text": "Отправиться к лесу за западными воротами"}],
		"reward": {"xp": 80, "gold": 40, "items": ["p_hp_s", "p_hp_s"]}},
	"c1_hunt": {"title": "Первая охота", "chapter": 1, "main": false, "giver": "hunter", "level": 1,
		"desc": "Охотник Бранн просит проредить слизней и волков у западного леса.",
		"obj": [{"t": "kill", "id": "slime", "n": 4, "text": "Слизни"}, {"t": "kill", "id": "wolf", "n": 4, "text": "Волки"}],
		"reward": {"xp": 220, "gold": 70, "items": ["b_swift_2"]}},
	"c1_elder": {"title": "Слово старейшины", "chapter": 1, "main": true, "giver": "", "next": "c1_orcs",
		"desc": "Староста Ведомир хочет поговорить с новым авантюристом.",
		"obj": [{"t": "talk", "id": "elder", "text": "Поговорить со старостой Ведомиром"}],
		"reward": {"xp": 60, "gold": 0, "items": ["p_hp_s"]}},
	"c1_goblins": {"title": "Гоблинский набег", "chapter": 1, "main": false, "giver": "hunter", "level": 3,
		"desc": "Гоблины из северо-восточных руин грабят обозы. Бранн платит за каждого.",
		"obj": [{"t": "kill", "id": "goblin", "n": 6, "text": "Гоблины"}],
		"reward": {"xp": 420, "gold": 140, "items": ["r_copper_1"]}},
	"c1_spiders": {"title": "Паутина на тропах", "chapter": 1, "main": false, "giver": "hunter", "level": 5,
		"desc": "Пауки и кабаны перекрыли лесные тропы на юго-западе.",
		"obj": [{"t": "kill", "id": "spider", "n": 5, "text": "Пауки"}, {"t": "kill", "id": "boar", "n": 3, "text": "Кабаны"}],
		"reward": {"xp": 620, "gold": 180, "items": ["p_hp_m", "p_hp_m"]}},
	"c1_ruins": {"title": "Тайна древних руин", "chapter": 1, "main": false, "giver": "explorer", "level": 2,
		"desc": "Исследовательница Мирна уверена: в кругу стоячих камней на юго-западе спрятан древний предмет.",
		"obj": [{"t": "reach", "id": "standing_stones", "text": "Исследовать круг стоячих камней"},
			{"t": "collect", "id": "q_shard", "n": 1, "text": "Найти осколок древней печати"},
			{"t": "talk", "id": "explorer", "text": "Вернуться к Мирне"}],
		"reward": {"xp": 380, "gold": 120, "items": ["r_emerald"]}},
	"c1_puppy": {"title": "Потерявшийся щенок", "chapter": 1, "main": false, "giver": "pup_girl", "level": 2,
		"desc": "Малуша плачет у фонтана: её щенок убежал в лес за матерью и не вернулся.",
		"obj": [{"t": "reach", "id": "pup_tracks", "text": "Найти следы щенка за западными воротами"},
			{"t": "flag", "id": "pup_trail", "text": "Пройти по следам"},
			{"t": "flag", "id": "pup_found", "text": "Найти щенка"},
			{"t": "talk", "id": "pup_girl", "text": "Рассказать Малуше"}],
		"reward": {"xp": 300, "gold": 60, "items": ["p_hp_s", "p_hp_s", "p_pet", "p_pet"], "pet": true}},
	"c1_orcs": {"title": "Орочья угроза", "chapter": 1, "main": true, "giver": "elder", "level": 6, "next": "c1_undead",
		"desc": "В северо-западной котловине собрались орки. Ведомир просит доказать, что ты готов к подземелью.",
		"obj": [{"t": "level", "id": "", "n": 6, "text": "Достичь 6 уровня"}, {"t": "kill", "id": "orc", "n": 3, "text": "Орки"}],
		"reward": {"xp": 700, "gold": 200, "items": ["p_hp_m", "p_hp_m", "p_sp_s"]}},
	"c1_undead": {"title": "Подземелье нежити", "chapter": 1, "main": true, "giver": "elder", "next": "c2_portal",
		"desc": "В горе на севере пробудилась нежить, а в глубине пылает что-то древнее. Спустись в Подземелье нежити и узнай, что охраняет первую печать.",
		"obj": [{"t": "reach", "id": "undead_gate", "text": "Найти вход в Подземелье нежити (север)"},
			{"t": "boss", "id": "magma_golem", "text": "Победить Магмового Голема"},
			{"t": "collect", "id": "core_magma_tyrant", "n": 1, "text": "Забрать Сердце Углей"}],
		"reward": {"xp": 400, "gold": 300, "items": ["w_katana_2"]}},
	"c1_smith": {"title": "Острее клинка", "chapter": 1, "main": false, "giver": "smith", "level": 3,
		"desc": "Кузнец Борислав покажет, как улучшать снаряжение. Принеси руду и улучши любой предмет.",
		"obj": [{"t": "collect", "id": "m_ore", "n": 3, "text": "Железная руда"}, {"t": "flag", "id": "upgraded_once", "text": "Улучшить предмет в кузнице"}],
		"reward": {"xp": 200, "gold": 50, "items": ["m_ore", "m_ore", "m_ore"]}},
	# ---- Глава 2. THE BURNING REALM
	"c2_portal": {"title": "Путь через небо", "chapter": 2, "main": true, "giver": "elder", "next": "c2_arrive",
		"desc": "Сердце Углей пробудило портал на площади. Он ведёт на Пепельное Владычество.",
		"obj": [{"t": "reach", "id": "isl_infernal", "text": "Пройти через портал на огненный остров"}],
		"reward": {"xp": 300, "gold": 100, "items": []}},
	"c2_arrive": {"title": "Пепельный берег", "chapter": 2, "main": true, "giver": "kael", "next": "c2_record",
		"desc": "Каэль Пеплорук командует остатками стражи огненного острова.",
		"obj": [{"t": "talk", "id": "kael", "text": "Поговорить с Каэлем Пеплоруком"}],
		"reward": {"xp": 400, "gold": 120, "items": ["p_hp_m", "p_hp_m"]}},
	"c2_hunt": {"title": "Огненные твари", "chapter": 2, "main": false, "giver": "irsa", "level": 11,
		"desc": "Ирса Шлакова просит отогнать огненных волков и магмовых слизней от посёлка.",
		"obj": [{"t": "kill", "id": "fire_wolf", "n": 6, "text": "Огненные волки"}, {"t": "kill", "id": "magma_slime", "n": 4, "text": "Магмовые слизни"}],
		"reward": {"xp": 1500, "gold": 320, "items": ["b_ember_3"]}},
	"c2_lizards": {"title": "Чешуя для кузни", "chapter": 2, "main": false, "giver": "irsa", "level": 12,
		"desc": "Кузнецам острова нужна огненная чешуя.",
		"obj": [{"t": "kill", "id": "fire_lizard", "n": 5, "text": "Огненные ящерицы"}, {"t": "collect", "id": "m_scale", "n": 3, "text": "Огненная чешуя"}],
		"reward": {"xp": 1800, "gold": 380, "items": ["r_ruby_3"]}},
	"c2_griffins": {"title": "Крылья пламени", "chapter": 2, "main": false, "giver": "kael", "level": 14,
		"desc": "Грифоны с высокогорья нападают на караваны. Голем-переростки бродят у пещер.",
		"obj": [{"t": "kill", "id": "griffin", "n": 3, "text": "Пламенные грифоны"}, {"t": "kill", "id": "fire_golem", "n": 3, "text": "Огненные големы"}],
		"reward": {"xp": 2600, "gold": 520, "items": ["h_ember_3", "p_hp_l"]}},
	"c2_record": {"title": "Летопись пепла", "chapter": 2, "main": true, "giver": "sage", "next": "c2_lord",
		"desc": "Летописец Орвин говорит, что в руинах у дороги к вулкану лежит обугленная летопись — и в ней твой знак.",
		"obj": [{"t": "talk", "id": "sage", "text": "Поговорить с летописцем Орвином"},
			{"t": "collect", "id": "q_record", "n": 1, "text": "Найти Летопись пепла в руинах у вулкана"},
			{"t": "talk", "id": "sage", "text": "Отнести летопись Орвину"}],
		"reward": {"xp": 1600, "gold": 300, "items": ["p_elixir"]}},
	"c2_lord": {"title": "Сердце вулкана", "chapter": 2, "main": true, "giver": "kael", "level": 13, "next": "c3_portal",
		"desc": "Магма-Лорд держит в плену печать Природы в глубине Древнего Святилища под вулканом.",
		"obj": [{"t": "level", "id": "", "n": 13, "text": "Достичь 13 уровня"},
			{"t": "boss", "id": "magma_lord", "text": "Победить Магма-Лорда в Святилище"},
			{"t": "collect", "id": "heart_colossus", "n": 1, "text": "Забрать Артефакт Природы"}],
		"reward": {"xp": 1200, "gold": 600, "items": ["m_crystal"]}},
	# ---- Глава 3. KINGDOM OF ETERNAL FROST
	"c3_portal": {"title": "Холодный зов", "chapter": 3, "main": true, "giver": "kael", "next": "c3_arrive",
		"desc": "Портал запомнил зов третьей печати. Путь на Королевство Вечного Льда открыт.",
		"obj": [{"t": "reach", "id": "isl_frostfall", "text": "Пройти через портал на зимний остров"}],
		"reward": {"xp": 1000, "gold": 300, "items": []}},
	"c3_arrive": {"title": "Северные ворота", "chapter": 3, "main": true, "giver": "hjalmar", "next": "c3_archive",
		"desc": "Хьялмар Инеевед — охотник на чудовищ и страж северной деревни.",
		"obj": [{"t": "talk", "id": "hjalmar", "text": "Поговорить с Хьялмаром"}],
		"reward": {"xp": 1400, "gold": 300, "items": ["p_hp_l", "p_hp_l"]}},
	"c3_wolves": {"title": "Волчья зима", "chapter": 3, "main": false, "giver": "sigrid", "level": 19,
		"desc": "Сигрид Снежная Тропа просит отогнать ледяных волков и пауков от дорог.",
		"obj": [{"t": "kill", "id": "ice_wolf", "n": 8, "text": "Ледяные волки"}, {"t": "kill", "id": "ice_spider", "n": 4, "text": "Ледяные пауки"}],
		"reward": {"xp": 4200, "gold": 700, "items": ["h_frost_4"]}},
	"c3_golems": {"title": "Ожившие сугробы", "chapter": 3, "main": false, "giver": "hjalmar", "level": 21,
		"desc": "Снежные големы и тролли спустились с гор.",
		"obj": [{"t": "kill", "id": "snow_golem", "n": 4, "text": "Снежные големы"}, {"t": "kill", "id": "snow_troll", "n": 2, "text": "Снежные тролли"}],
		"reward": {"xp": 5200, "gold": 900, "items": ["r_sapphire_4"]}},
	"c3_spirits": {"title": "Шёпот метели", "chapter": 3, "main": false, "giver": "sigrid", "level": 22,
		"desc": "В метели кружат морозные духи. Их кристаллы нужны алхимику.",
		"obj": [{"t": "kill", "id": "frost_spirit", "n": 5, "text": "Морозные духи"}],
		"reward": {"xp": 4800, "gold": 800, "items": ["m_crystal", "p_elixir"]}},
	"c3_archive": {"title": "Истина ледяного королевства", "chapter": 3, "main": true, "giver": "keeper", "next": "c3_titan",
		"desc": "Хранительница Ингрид знает, где древний архив. Ключ — у неё.",
		"obj": [{"t": "talk", "id": "keeper", "text": "Поговорить с хранительницей Ингрид"},
			{"t": "reach", "id": "frost_archive", "text": "Найти древний архив у северного озера"},
			{"t": "talk", "id": "keeper", "text": "Вернуться к Ингрид"}],
		"reward": {"xp": 3600, "gold": 600, "items": ["q_archive"]}},
	"c3_titan": {"title": "Ледяной Титан", "chapter": 3, "main": true, "giver": "hjalmar", "level": 20, "next": "c4_gate",
		"desc": "Ледяной Титан хранит последнюю печать в глубинах ледяного Святилища на горе.",
		"obj": [{"t": "level", "id": "", "n": 20, "text": "Достичь 20 уровня"},
			{"t": "boss", "id": "frost_titan", "text": "Победить Ледяного Титана"},
			{"t": "collect", "id": "heart_frost_yeti", "n": 1, "text": "Забрать Артефакт Льда"}],
		"reward": {"xp": 3000, "gold": 1000, "items": ["m_crystal", "m_crystal"]}},
	# ---- Глава 4. THE FINAL SEAL
	"c4_gate": {"title": "Последняя печать", "chapter": 4, "main": true, "giver": "", "next": "c4_azrak",
		"desc": "Три артефакта отзываются на медальон. Древние Врата Вечности — за водопадом на востоке Изумрудной Гавани.",
		"obj": [{"t": "reach", "id": "isl_emerald", "text": "Вернуться в Изумрудную Гавань"},
			{"t": "reach", "id": "final_gate", "text": "Найти Врата Вечности за восточным водопадом"},
			{"t": "flag", "id": "gate_open", "text": "Вставить три артефакта и открыть врата"}],
		"reward": {"xp": 4000, "gold": 1000, "items": ["p_hp_l", "p_hp_l", "p_hp_l"]}},
	"c4_azrak": {"title": "Наследие хранителей", "chapter": 4, "main": true, "giver": "",
		"desc": "За Вратами Вечности ждёт Азрак. Заверши дело своих предков.",
		"obj": [{"t": "boss", "id": "azrak", "text": "Победить Азрака, Падшего Хранителя"}],
		"reward": {"xp": 0, "gold": 0, "items": []}},
}
const CHAPTERS := {
	1: "Глава 1 · THE LOST KINGDOM — Потерянное королевство",
	2: "Глава 2 · THE BURNING REALM — Пылающее царство",
	3: "Глава 3 · KINGDOM OF ETERNAL FROST — Королевство вечного льда",
	4: "Глава 4 · THE FINAL SEAL — Последняя печать",
}

# ---------------------------------------------------------------- аукцион (NPC-лоты; цены колеблются)

const AUCTION_POOL := [
	["p_hp_m", 3, 0.9], ["p_hp_l", 2, 0.95], ["p_elixir", 1, 1.1], ["m_ore", 10, 0.8], ["m_ember", 6, 0.9], ["m_frost", 4, 1.0],
	["m_crystal", 1, 1.2], ["r_ruby", 1, 1.05], ["r_sapphire", 1, 1.05], ["r_emerald", 1, 1.0], ["r_diamond", 1, 1.15],
	["w_katana_2", 1, 0.95], ["w_bow_2", 1, 0.95], ["w_greatsword_2", 1, 0.95], ["a_chain_2", 1, 0.9], ["b_swift_2", 1, 0.9],
	["w_katana_3", 1, 1.1], ["w_bow_3", 1, 1.1], ["w_greatsword_3", 1, 1.1], ["a_ember_3", 1, 1.05], ["r_ruby_3", 1, 1.1],
	["h_frost_4", 1, 1.2], ["r_sapphire_4", 1, 1.25], ["p_pet", 3, 0.9], ["m_silk", 5, 0.85], ["m_scale", 3, 1.0],
]
const AUCTION_SELLERS := ["Торговец Вейл", "Гильдия Каравана", "Леди Морвен", "Старый Бьорн", "Сайра Угольная", "Кузня Хродгейра", "Неизвестный продавец", "Дом Ирис"]

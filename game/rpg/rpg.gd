extends Node
## RPG (автозагрузка): прогресс героя — уровень, опыт, характеристики, навыки, инвентарь, экипировка,
## золото, задания, питомец, аукцион. Сохраняется вместе с GameState (ключ "rpg" в save.json).
## Применяет итоговые характеристики к герою на сцене (здоровье, урон, броня, скорость, энергия).

signal changed
signal leveled(level: int)
signal quest_changed(id: String)
signal toast(text: String, color: Color)

const DB := preload("res://game/rpg/rpg_db.gd")

var cls := ""
var level := 1
var xp := 0
var stat_points := 0
var skill_points := 0
var stats := {"str": 0, "def": 0, "vit": 0, "end": 0, "agi": 0, "mag": 0}
var skill_ranks := {}
## [{id, n, up}]
var inventory: Array = []
## slot -> {id, n, up}
var equipment := {}
var gold := 0
## id -> {"s": "active"/"done", "p": [int...]}
var quests := {}
var tracked := ""
var pet := {"owned": false, "name": "Лучик", "level": 1, "xp": 0, "hp": 1.0}
var auction := {"market": [], "mine": [], "seed_t": 0, "last_t": 0}
var playtime := 0.0
var kills := {}
var buffs := {}  # id -> [k, time_left]
var hotbar := ["p_hp", "p_sp", "", "", ""]

var _player_stats_cache := {}
var _pending_toasts: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _process(dt: float) -> void:
	if cls == "":
		return
	playtime += dt
	var drop: Array = []
	for b: String in buffs:
		var a: Array = buffs[b]
		a[1] = float(a[1]) - dt
		if float(a[1]) <= 0.0:
			drop.append(b)
	for b: String in drop:
		buffs.erase(b)
		apply_to_player()


# ---------------------------------------------------------------- новая игра / сериализация

func new_game(class_id: String) -> void:
	cls = class_id
	level = 1
	xp = 0
	stat_points = 0
	skill_points = 1
	stats = (DB.CLASSES[cls]["stats"] as Dictionary).duplicate()
	skill_ranks = {}
	inventory = []
	equipment = {}
	gold = 50
	quests = {}
	tracked = ""
	pet = {"owned": false, "name": "Лучик", "level": 1, "xp": 0, "hp": 1.0}
	auction = {"market": [], "mine": [], "seed_t": 0, "last_t": 0}
	playtime = 0.0
	kills = {}
	buffs = {}
	for id: String in DB.CLASSES[cls]["start_items"]:
		add_item(id, 1, 0, true)
	# стартовое снаряжение сразу надето
	for i in range(inventory.size() - 1, -1, -1):
		var e: Dictionary = inventory[i]
		var d := DB.item(String(e["id"]))
		if d.has("slot") and not equipment.has(String(d["slot"])):
			equip(i, true)
	changed.emit()


func to_dict() -> Dictionary:
	return {"cls": cls, "level": level, "xp": xp, "stat_points": stat_points, "skill_points": skill_points,
		"stats": stats, "skill_ranks": skill_ranks, "inventory": inventory, "equipment": equipment, "gold": gold,
		"quests": quests, "tracked": tracked, "pet": pet, "auction": auction, "playtime": playtime, "kills": kills,
		"hotbar": hotbar}


func from_dict(d: Dictionary) -> void:
	cls = String(d.get("cls", ""))
	level = clampi(int(d.get("level", 1)), 1, DB.MAX_LEVEL)
	xp = maxi(0, int(d.get("xp", 0)))
	stat_points = maxi(0, int(d.get("stat_points", 0)))
	skill_points = maxi(0, int(d.get("skill_points", 0)))
	stats = {"str": 0, "def": 0, "vit": 0, "end": 0, "agi": 0, "mag": 0}
	var st: Dictionary = d.get("stats", {})
	for k: String in stats:
		stats[k] = maxi(0, int(st.get(k, 0)))
	skill_ranks = (d.get("skill_ranks", {}) as Dictionary).duplicate()
	inventory = []
	for e in d.get("inventory", []):
		if e is Dictionary and not DB.item(String(e.get("id", ""))).is_empty():
			inventory.append({"id": String(e["id"]), "n": maxi(1, int(e.get("n", 1))), "up": clampi(int(e.get("up", 0)), 0, DB.MAX_UPGRADE)})
	equipment = {}
	var eq: Dictionary = d.get("equipment", {})
	for s: String in eq:
		var e: Dictionary = eq[s]
		if DB.SLOTS.has(s) and not DB.item(String(e.get("id", ""))).is_empty():
			equipment[s] = {"id": String(e["id"]), "n": 1, "up": clampi(int(e.get("up", 0)), 0, DB.MAX_UPGRADE)}
	gold = maxi(0, int(d.get("gold", 0)))
	quests = {}
	var qd: Dictionary = d.get("quests", {})
	for q: String in qd:
		if DB.QUESTS.has(q):
			quests[q] = (qd[q] as Dictionary).duplicate(true)
	tracked = String(d.get("tracked", ""))
	var pd: Dictionary = d.get("pet", {})
	pet = {"owned": bool(pd.get("owned", false)), "name": String(pd.get("name", "Лучик")), "level": maxi(1, int(pd.get("level", 1))), "xp": int(pd.get("xp", 0)), "hp": 1.0}
	var ad: Dictionary = d.get("auction", {})
	auction = {"market": ad.get("market", []), "mine": ad.get("mine", []), "seed_t": int(ad.get("seed_t", 0)), "last_t": int(ad.get("last_t", 0))}
	playtime = float(d.get("playtime", 0.0))
	kills = (d.get("kills", {}) as Dictionary).duplicate()
	var hb: Array = d.get("hotbar", [])
	if hb.size() == 5:
		hotbar = hb.duplicate()
	buffs = {}
	changed.emit()


# ---------------------------------------------------------------- характеристики

func total_stats() -> Dictionary:
	var t := stats.duplicate()
	for k: String in ["atk", "armor", "hp", "sp", "mpow", "crit", "speed"]:
		t[k] = 0.0
	for s: String in equipment:
		var e: Dictionary = equipment[s]
		_add_item_stats(t, String(e["id"]), int(e.get("up", 0)))
	# сюжетные артефакты дают небольшие бонусы, пока они у героя (в т.ч. в гнёздах врат — сила рода остаётся)
	var gs := get_node_or_null("/root/GameState")
	for id: String in DB.ARTIFACT_ITEMS:
		if gs != null and bool(gs.call("has_artifact", id)):
			_add_item_stats(t, id, 0)
	return t


func _add_item_stats(t: Dictionary, id: String, up: int) -> void:
	var st: Dictionary = DB.item(id).get("stats", {})
	var k := 1.0 + up * 0.12
	for key: String in st:
		var v := float(st[key])
		if key in ["atk", "armor", "hp", "sp", "mpow"]:
			v *= k
		t[key] = float(t.get(key, 0.0)) + v


## Итоговые боевые параметры героя.
func derived() -> Dictionary:
	if cls == "":
		return {}
	var c: Dictionary = DB.CLASSES[cls]
	var t := total_stats()
	var prim := String(c["dmg_stat"])
	var max_hp := float(c["base_hp"]) + float(t["vit"]) * 12.0 + level * 7.0 + float(t["hp"])
	var atk := float(c["base_dmg"]) + float(t["atk"]) + float(t[prim]) * 2.0 + float(t["str"]) * (0.6 if prim != "str" else 0.0) + level * 1.4
	var mpow := float(t["mag"]) * 3.0 + float(t["mpow"]) + level * 1.2
	var armor := float(c["base_armor"]) + float(t["armor"]) + float(t["def"]) * 2.5
	var defense := clampf(armor / (armor + 70.0 + level * 7.0), 0.0, 0.75)
	var sp := 100.0 + float(t["end"]) * 4.0 + float(t["sp"])
	var speed := clampf(1.0 + float(t["agi"]) * 0.008 + float(t["speed"]) * 0.01, 1.0, 1.35)
	var crit := clampf(0.05 + float(t["agi"]) * 0.004 + float(t["crit"]) * 0.01, 0.0, 0.6)
	var dmg_k := 1.0
	for b: String in buffs:
		if b.begins_with("dmg"):
			dmg_k += float(buffs[b][0])
	if buffs.has("speed"):
		speed += float(buffs["speed"][0])
	return {"max_hp": max_hp, "atk": atk * dmg_k, "mpow": mpow * dmg_k, "armor": armor, "defense": defense, "sp": sp,
		"speed": speed, "crit": crit, "power": int(atk + mpow * 0.5 + armor * 0.5 + max_hp * 0.1)}


## Перенести характеристики на героя сцены (сохраняя долю здоровья).
func apply_to_player(p: Node = null) -> void:
	if p == null:
		p = get_tree().get_first_node_in_group("player")
	if p == null or cls == "" or not ("max_hp" in p):
		return
	var d := derived()
	var ratio := 1.0
	if float(p.get("max_hp")) > 0.0:
		ratio = clampf(float(p.get("hp")) / float(p.get("max_hp")), 0.0, 1.0)
	if not p.has_meta("rpg_base"):
		p.set_meta("rpg_base", {"walk": float(p.get("walk_speed")), "run": float(p.get("run_speed")), "jog": float(p.get("jog_speed"))})
	var base: Dictionary = p.get_meta("rpg_base")
	p.set("max_hp", float(d["max_hp"]))
	p.set("hp", float(d["max_hp"]) * ratio if float(p.get("hp")) > 0.0 else 0.0)
	p.set("damage", float(d["atk"]) if cls != "paladin" else float(d["atk"]) * 0.7 + float(d["mpow"]) * 0.45)
	p.set("defense", float(d["defense"]))
	p.set("max_stamina", float(d["sp"]))
	p.set("stamina", minf(float(p.get("stamina")), float(d["sp"])))
	p.set("walk_speed", float(base["walk"]) * float(d["speed"]))
	p.set("run_speed", float(base["run"]) * float(d["speed"]))
	p.set("jog_speed", float(base["jog"]) * float(d["speed"]))
	p.set_meta("crit", float(d["crit"]))
	if p.has_signal("health_changed"):
		p.emit_signal("health_changed", float(p.get("hp")), float(p.get("max_hp")))


func add_stat(k: String) -> bool:
	if stat_points <= 0 or not stats.has(k):
		return false
	stat_points -= 1
	stats[k] = int(stats[k]) + 1
	apply_to_player()
	changed.emit()
	return true


# ---------------------------------------------------------------- опыт и уровни

func add_xp(amount: int, source: String = "") -> void:
	if cls == "" or amount <= 0:
		return
	if level >= DB.MAX_LEVEL:
		return
	xp += amount
	var ups := 0
	while level < DB.MAX_LEVEL and xp >= DB.xp_to_next(level):
		xp -= DB.xp_to_next(level)
		level += 1
		stat_points += DB.STAT_POINTS_PER_LEVEL
		skill_points += DB.SKILL_POINTS_PER_LEVEL
		ups += 1
	if ups > 0:
		var p := get_tree().get_first_node_in_group("player")
		apply_to_player(p)
		if p != null:
			p.set("hp", float(p.get("max_hp")))
			p.set("stamina", float(p.get("max_stamina")))
			if p.has_signal("health_changed"):
				p.emit_signal("health_changed", float(p.get("hp")), float(p.get("max_hp")))
		leveled.emit(level)
		toast.emit("Новый уровень: %d!  +%d очка характеристик, +%d очко навыков" % [level, DB.STAT_POINTS_PER_LEVEL * ups, ups], Color(1.0, 0.85, 0.35))
		_check_quests()
	changed.emit()
	if source != "":
		pass


func xp_ratio() -> float:
	return clampf(float(xp) / float(DB.xp_to_next(level)), 0.0, 1.0)


## Враг побеждён: опыт, золото, учёт для заданий, опыт питомцу.
func on_kill(mob_id: String, mob_level: int) -> Dictionary:
	var m: Dictionary = DB.MOBS.get(mob_id, {})
	var k := float(m.get("xp", 1.0))
	var x := DB.mob_xp(mob_level, k)
	# опыт за слабых врагов уменьшается
	var diff := level - mob_level
	if diff > 4:
		x = int(x * clampf(1.0 - (diff - 4) * 0.15, 0.1, 1.0))
	var g := DB.mob_gold(mob_level, float(m.get("gold", 1.0)))
	g = int(g * randf_range(0.7, 1.3))
	kills[mob_id] = int(kills.get(mob_id, 0)) + 1
	add_xp(x)
	add_gold(g, false)
	if pet["owned"]:
		pet_xp(int(x * 0.35))
	quest_event("kill", mob_id, 1)
	return {"xp": x, "gold": g}


func add_gold(n: int, show: bool = true) -> void:
	gold = maxi(0, gold + n)
	if show and n != 0:
		toast.emit(("+%d" % n if n > 0 else "%d" % n) + " золота", Color(1.0, 0.85, 0.3))
	changed.emit()


# ---------------------------------------------------------------- инвентарь

func count(id: String) -> int:
	var gs := get_node_or_null("/root/GameState")
	if DB.ARTIFACT_ITEMS.has(id) and gs != null:
		return 1 if bool(gs.call("has_artifact", id)) else 0
	var n := 0
	for e: Dictionary in inventory:
		if String(e["id"]) == id:
			n += int(e["n"])
	return n


func used_slots() -> int:
	return inventory.size()


## Добавить предмет. Возвращает true, если всё поместилось.
func add_item(id: String, n: int = 1, up: int = 0, silent: bool = false) -> bool:
	var d := DB.item(id)
	if d.is_empty() or n <= 0:
		return false
	var mx := DB.stack_max(id)
	var left := n
	if mx > 1:
		for e: Dictionary in inventory:
			if String(e["id"]) == id and int(e["n"]) < mx:
				var add := mini(mx - int(e["n"]), left)
				e["n"] = int(e["n"]) + add
				left -= add
				if left <= 0:
					break
	while left > 0:
		if inventory.size() >= DB.INVENTORY_SIZE:
			toast.emit("Инвентарь полон! «%s» не поместился." % d["name"], Color(1, 0.4, 0.3))
			changed.emit()
			return false
		var put := mini(mx, left)
		inventory.append({"id": id, "n": put, "up": up})
		left -= put
	if not silent:
		toast.emit("Получено: %s%s" % [d["name"], (" ×%d" % n) if n > 1 else ""], DB.rarity_color(String(d.get("rarity", "common"))))
	changed.emit()
	_check_quests()
	return true


func remove_item(id: String, n: int = 1) -> bool:
	if count(id) < n:
		return false
	var left := n
	for i in range(inventory.size() - 1, -1, -1):
		var e: Dictionary = inventory[i]
		if String(e["id"]) != id:
			continue
		var take := mini(int(e["n"]), left)
		e["n"] = int(e["n"]) - take
		left -= take
		if int(e["n"]) <= 0:
			inventory.remove_at(i)
		if left <= 0:
			break
	changed.emit()
	return true


func remove_at(idx: int, n: int = 1) -> void:
	if idx < 0 or idx >= inventory.size():
		return
	var e: Dictionary = inventory[idx]
	e["n"] = int(e["n"]) - n
	if int(e["n"]) <= 0:
		inventory.remove_at(idx)
	changed.emit()


func sort_inventory(by: String = "type") -> void:
	inventory.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var da := DB.item(String(a["id"]))
		var db := DB.item(String(b["id"]))
		var ta := DB.TYPE_ORDER.find(String(da.get("type", "")))
		var tb := DB.TYPE_ORDER.find(String(db.get("type", "")))
		var ra := DB.RARITY_ORDER.find(String(da.get("rarity", "common")))
		var rb := DB.RARITY_ORDER.find(String(db.get("rarity", "common")))
		if by == "rarity" and ra != rb:
			return ra > rb
		if ta != tb:
			return ta < tb
		if ra != rb:
			return ra > rb
		return String(da.get("name", "")) < String(db.get("name", "")))
	changed.emit()


func can_equip(id: String) -> String:
	var d := DB.item(id)
	if not d.has("slot"):
		return "Этот предмет нельзя надеть."
	if d.has("cls") and String(d["cls"]) != cls:
		return "Не подходит вашему классу (%s)." % DB.CLASSES[String(d["cls"])]["title"]
	if int(d.get("lvl", 1)) > level:
		return "Нужен уровень %d." % int(d["lvl"])
	return ""


func equip(idx: int, silent: bool = false) -> bool:
	if idx < 0 or idx >= inventory.size():
		return false
	var e: Dictionary = inventory[idx]
	var id := String(e["id"])
	var why := can_equip(id)
	if why != "":
		if not silent:
			toast.emit(why, Color(1, 0.45, 0.35))
		return false
	var slot := String(DB.item(id)["slot"])
	inventory.remove_at(idx)
	if equipment.has(slot):
		var old: Dictionary = equipment[slot]
		inventory.insert(mini(idx, inventory.size()), old)
	equipment[slot] = {"id": id, "n": 1, "up": int(e.get("up", 0))}
	apply_to_player()
	if not silent:
		toast.emit("Надето: " + DB.item_name(id), Color(0.8, 0.95, 1.0))
		_sfx("ui_click")
	changed.emit()
	return true


func unequip(slot: String) -> bool:
	if not equipment.has(slot):
		return false
	if inventory.size() >= DB.INVENTORY_SIZE:
		toast.emit("Инвентарь полон.", Color(1, 0.45, 0.35))
		return false
	inventory.append(equipment[slot])
	equipment.erase(slot)
	apply_to_player()
	changed.emit()
	return true


## Сравнение предмета с надетым: {stat: разница}.
func compare(id: String, up: int = 0) -> Dictionary:
	var d := DB.item(id)
	if not d.has("slot"):
		return {}
	var a := {}
	_add_item_stats(a, id, up)
	var b := {}
	if equipment.has(String(d["slot"])):
		var e: Dictionary = equipment[String(d["slot"])]
		_add_item_stats(b, String(e["id"]), int(e.get("up", 0)))
	var out := {}
	for k: String in a:
		out[k] = float(a[k]) - float(b.get(k, 0.0))
	for k: String in b:
		if not out.has(k):
			out[k] = -float(b[k])
	return out


func use_item(idx: int) -> bool:
	if idx < 0 or idx >= inventory.size():
		return false
	var e: Dictionary = inventory[idx]
	var id := String(e["id"])
	var d := DB.item(id)
	if d.has("slot"):
		return equip(idx)
	if not d.has("use"):
		toast.emit("«%s» нельзя использовать." % d["name"], Color(0.9, 0.8, 0.7))
		return false
	var u: Dictionary = d["use"]
	var p := get_tree().get_first_node_in_group("player")
	if u.has("hp"):
		if p == null or float(p.get("hp")) >= float(p.get("max_hp")) - 0.5:
			toast.emit("Здоровье и так полное.", Color(0.9, 0.8, 0.7))
			return false
		heal_player(float(u["hp"]))
	if u.has("sp") and p != null:
		p.set("stamina", float(p.get("max_stamina")))
	if u.has("buff_dmg"):
		buffs["dmg_elixir"] = [float(u["buff_dmg"]), float(u.get("time", 60.0))]
		apply_to_player()
	if u.has("pet_xp"):
		if not pet["owned"]:
			toast.emit("У вас пока нет питомца.", Color(0.9, 0.8, 0.7))
			return false
		pet_xp(int(u["pet_xp"]))
	remove_at(idx, 1)
	_sfx("potion")
	return true


## Использовать лучшее зелье по типу ("p_hp" — здоровье, "p_sp" — энергия).
func quick_potion(kind: String) -> void:
	var order: Array = ["p_hp_l", "p_hp_m", "p_hp_s"] if kind == "p_hp" else ["p_sp_s"]
	var p := get_tree().get_first_node_in_group("player")
	if kind == "p_hp" and p != null:
		var missing := float(p.get("max_hp")) - float(p.get("hp"))
		# не тратить большое зелье на мелкую рану
		order = ["p_hp_s", "p_hp_m", "p_hp_l"] if missing < 120 else (["p_hp_m", "p_hp_l", "p_hp_s"] if missing < 400 else order)
	for id: String in order:
		for i in inventory.size():
			if String(inventory[i]["id"]) == id:
				use_item(i)
				return
	toast.emit("Нет подходящих зелий.", Color(1, 0.5, 0.4))


func heal_player(amount: float) -> void:
	var p := get_tree().get_first_node_in_group("player")
	if p == null:
		return
	p.set("hp", minf(float(p.get("max_hp")), float(p.get("hp")) + amount))
	if p.has_signal("health_changed"):
		p.emit_signal("health_changed", float(p.get("hp")), float(p.get("max_hp")))


# ---------------------------------------------------------------- торговля и кузница

func buy(id: String, n: int = 1) -> String:
	var price := int(DB.item(id).get("price", 0)) * n
	if gold < price:
		return "Недостаточно золота."
	if not add_item(id, n, 0, true):
		return "Инвентарь полон."
	gold -= price
	_sfx("buy")
	toast.emit("Куплено: %s%s за %d зол." % [DB.item_name(id), (" ×%d" % n) if n > 1 else "", price], Color(1.0, 0.85, 0.35))
	changed.emit()
	return ""


func sell(idx: int, n: int = 1) -> String:
	if idx < 0 or idx >= inventory.size():
		return "Нет предмета."
	var e: Dictionary = inventory[idx]
	var id := String(e["id"])
	var price := DB.sell_price(id, int(e.get("up", 0)))
	if price <= 0:
		return "Этот предмет нельзя продать."
	n = mini(n, int(e["n"]))
	remove_at(idx, n)
	gold += price * n
	_sfx("coin")
	toast.emit("Продано: %s ×%d за %d зол." % [DB.item_name(id), n, price * n], Color(1.0, 0.85, 0.35))
	changed.emit()
	return ""


## Улучшить предмет (where: "inv" — индекс в инвентаре, "eq" — слот экипировки).
func upgrade(where: String, key: Variant) -> String:
	var e: Dictionary
	if where == "eq":
		if not equipment.has(String(key)):
			return "Нет предмета."
		e = equipment[String(key)]
	else:
		if int(key) < 0 or int(key) >= inventory.size():
			return "Нет предмета."
		e = inventory[int(key)]
	var id := String(e["id"])
	if not DB.item(id).has("slot"):
		return "Улучшать можно только оружие и броню."
	var up := int(e.get("up", 0))
	if up >= DB.MAX_UPGRADE:
		return "Предмет уже улучшен до предела (+%d)." % DB.MAX_UPGRADE
	var cost: Array = DB.upgrade_cost(id, up)
	if gold < int(cost[0]):
		return "Нужно %d золота." % int(cost[0])
	var mats: Dictionary = cost[1]
	for m: String in mats:
		if count(m) < int(mats[m]):
			return "Не хватает: %s (%d/%d)." % [DB.item_name(m), count(m), int(mats[m])]
	gold -= int(cost[0])
	for m: String in mats:
		remove_item(m, int(mats[m]))
	_sfx("anvil")
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.call("set_flag", "upgraded_once", true)
	if randf() > DB.upgrade_chance(up):
		changed.emit()
		return "fail"
	e["up"] = up + 1
	apply_to_player()
	changed.emit()
	_check_quests()
	return ""


# ---------------------------------------------------------------- аукцион (рынок NPC, без «живых» игроков)

func auction_refresh(force: bool = false) -> void:
	var now := int(Time.get_unix_time_from_system())
	if force or auction["market"].is_empty() or now - int(auction["seed_t"]) > 600:
		var rng := RandomNumberGenerator.new()
		rng.seed = now / 600
		var lots: Array = []
		for i in 10:
			var e: Array = DB.AUCTION_POOL[rng.randi() % DB.AUCTION_POOL.size()]
			var id := String(e[0])
			var base := int(DB.item(id).get("price", 10))
			var price := int(round(base * float(e[2]) * rng.randf_range(0.85, 1.25)))
			lots.append({"id": id, "n": int(e[1]), "price": price * int(e[1]), "seller": DB.AUCTION_SELLERS[rng.randi() % DB.AUCTION_SELLERS.size()], "lid": "%d_%d" % [now, i]})
		auction["market"] = lots
		auction["seed_t"] = now
	_auction_sales(now)


## Лоты игрока покупают торговцы-NPC: чем ближе цена к рыночной, тем выше шанс.
func _auction_sales(now: int) -> void:
	var last := int(auction["last_t"])
	if last == 0:
		auction["last_t"] = now
		return
	var minutes := clampf((now - last) / 60.0, 0.0, 120.0)
	if minutes < 0.5:
		return
	auction["last_t"] = now
	var keep: Array = []
	for l: Dictionary in auction["mine"]:
		var fair := DB.item(String(l["id"])).get("price", 10) as int * int(l["n"])
		var ratio := float(l["price"]) / maxf(1.0, float(fair))
		var p_per_min := clampf(0.25 * (1.6 - ratio), 0.0, 0.35)
		var p := 1.0 - pow(1.0 - p_per_min, minutes)
		if randf() < p:
			var fee := int(ceil(int(l["price"]) * 0.05))
			gold += int(l["price"]) - fee
			toast.emit("Аукцион: «%s» продан за %d зол. (комиссия %d)." % [DB.item_name(String(l["id"])), int(l["price"]), fee], Color(1.0, 0.85, 0.35))
		else:
			keep.append(l)
	auction["mine"] = keep
	changed.emit()


func auction_buy(i: int) -> String:
	var lots: Array = auction["market"]
	if i < 0 or i >= lots.size():
		return "Лот уже продан."
	var l: Dictionary = lots[i]
	if gold < int(l["price"]):
		return "Недостаточно золота."
	if not add_item(String(l["id"]), int(l["n"]), 0, true):
		return "Инвентарь полон."
	gold -= int(l["price"])
	lots.remove_at(i)
	_sfx("buy")
	toast.emit("Выкуплен лот: %s ×%d" % [DB.item_name(String(l["id"])), int(l["n"])], Color(1.0, 0.85, 0.35))
	changed.emit()
	return ""


func auction_list(idx: int, n: int, price: int) -> String:
	if idx < 0 or idx >= inventory.size():
		return "Нет предмета."
	var e: Dictionary = inventory[idx]
	var id := String(e["id"])
	if DB.item(id).get("nosell", false):
		return "Этот предмет нельзя выставить."
	if (auction["mine"] as Array).size() >= 6:
		return "Не больше 6 лотов одновременно."
	if price < 1:
		return "Укажите цену."
	n = clampi(n, 1, int(e["n"]))
	var deposit := maxi(1, int(price * 0.02))
	if gold < deposit:
		return "Нужен залог %d зол." % deposit
	gold -= deposit
	(auction["mine"] as Array).append({"id": id, "n": n, "up": int(e.get("up", 0)), "price": price, "t": int(Time.get_unix_time_from_system())})
	remove_at(idx, n)
	if int(auction["last_t"]) == 0:
		auction["last_t"] = int(Time.get_unix_time_from_system())
	changed.emit()
	return ""


func auction_cancel(i: int) -> String:
	var mine: Array = auction["mine"]
	if i < 0 or i >= mine.size():
		return "Нет лота."
	var l: Dictionary = mine[i]
	if not add_item(String(l["id"]), int(l["n"]), int(l.get("up", 0)), true):
		return "Инвентарь полон."
	mine.remove_at(i)
	changed.emit()
	return ""


# ---------------------------------------------------------------- навыки

func class_skills() -> Array:
	return DB.SKILLS.get(cls, [])


func skill_rank(id: String) -> int:
	return int(skill_ranks.get(id, 0))


func learn_skill(id: String) -> String:
	for s: Dictionary in class_skills():
		if String(s["id"]) == id:
			if level < int(s["unlock"]):
				return "Откроется на уровне %d." % int(s["unlock"])
			if skill_points <= 0:
				return "Нет очков навыков."
			if skill_rank(id) >= 5:
				return "Навык изучен полностью."
			skill_points -= 1
			skill_ranks[id] = skill_rank(id) + 1
			changed.emit()
			return ""
	return "Нет такого навыка."


# ---------------------------------------------------------------- питомец

func pet_xp(n: int) -> void:
	if not pet["owned"] or n <= 0:
		return
	pet["xp"] = int(pet["xp"]) + n
	var need := 80 + int(pet["level"]) * 60
	var up := false
	while int(pet["xp"]) >= need and int(pet["level"]) < 30:
		pet["xp"] = int(pet["xp"]) - need
		pet["level"] = int(pet["level"]) + 1
		need = 80 + int(pet["level"]) * 60
		up = true
	if up:
		toast.emit("%s вырос до уровня %d!" % [pet["name"], int(pet["level"])], Color(0.7, 1.0, 0.6))
	changed.emit()


func pet_stats() -> Dictionary:
	var L := int(pet["level"])
	return {"max_hp": 80.0 + L * 28.0, "dmg": 6.0 + L * 2.6 + level * 0.8, "level": L}


# ---------------------------------------------------------------- задания

func quest_state(id: String) -> String:
	return String((quests.get(id, {}) as Dictionary).get("s", ""))


func quest_active(id: String) -> bool:
	return quest_state(id) == "active"


func quest_done(id: String) -> bool:
	return quest_state(id) == "done"


func start_quest(id: String, silent: bool = false) -> bool:
	if not DB.QUESTS.has(id) or quests.has(id):
		return false
	var q: Dictionary = DB.QUESTS[id]
	var p: Array = []
	for o in q["obj"]:
		p.append(0)
	quests[id] = {"s": "active", "p": p}
	if q.get("main", false) or tracked == "" or not quest_active(tracked):
		tracked = id
	if not silent:
		toast.emit("Новое задание: «%s»" % q["title"], Color(1.0, 0.9, 0.5))
		_sfx("quest_new")
	quest_changed.emit(id)
	changed.emit()
	_check_quests()
	return true


func obj_done(id: String, i: int) -> bool:
	var q: Dictionary = DB.QUESTS[id]
	var o: Dictionary = q["obj"][i]
	var st: Dictionary = quests.get(id, {})
	var prog: Array = st.get("p", [])
	var pv := int(prog[i]) if i < prog.size() else 0
	var gs := get_node_or_null("/root/GameState")
	match String(o["t"]):
		"kill":
			return pv >= int(o["n"])
		"collect":
			return count(String(o["id"])) >= int(o["n"]) or pv >= 1
		"level":
			return level >= int(o["n"])
		"boss":
			return gs != null and bool(gs.call("boss_defeated", String(o["id"])))
		"flag":
			return gs != null and bool(gs.call("get_flag", String(o["id"]), false))
		_:
			return pv >= 1


func obj_progress_text(id: String, i: int) -> String:
	var o: Dictionary = DB.QUESTS[id]["obj"][i]
	var prog: Array = (quests.get(id, {}) as Dictionary).get("p", [])
	match String(o["t"]):
		"kill":
			return "%s: %d/%d" % [o["text"], mini(int(prog[i]) if i < prog.size() else 0, int(o["n"])), int(o["n"])]
		"collect":
			if int(o["n"]) > 1:
				return "%s: %d/%d" % [o["text"], mini(count(String(o["id"])), int(o["n"])), int(o["n"])]
		"level":
			return "%s (сейчас %d)" % [o["text"], level]
	return String(o["text"])


## Текущая (первая невыполненная) цель задания.
func current_obj(id: String) -> int:
	if not quests.has(id):
		return -1
	var n: int = (DB.QUESTS[id]["obj"] as Array).size()
	for i in n:
		if not obj_done(id, i):
			return i
	return n


## Событие для заданий: kill (моб), talk (NPC), reach (место). Возвращает true, если что-то засчитано.
func quest_event(kind: String, what: String, n: int = 1) -> bool:
	var hit := false
	for id: String in quests.keys():
		if not quest_active(id):
			continue
		var q: Dictionary = DB.QUESTS[id]
		var objs: Array = q["obj"]
		var cur := current_obj(id)
		for i in objs.size():
			var o: Dictionary = objs[i]
			if String(o["t"]) != kind or String(o.get("id", "")) != what:
				continue
			# убийства засчитываются всегда, разговоры и места — по порядку
			if kind != "kill" and i != cur:
				continue
			var prog: Array = quests[id]["p"]
			var need := int(o.get("n", 1))
			if int(prog[i]) >= need:
				continue
			prog[i] = mini(int(prog[i]) + n, need)
			hit = true
			if kind == "kill":
				if int(prog[i]) >= need:
					toast.emit("%s — выполнено" % o["text"], Color(0.7, 1.0, 0.6))
			quest_changed.emit(id)
	if hit:
		changed.emit()
		_check_quests()
	return hit


## Проверить, не выполнены ли задания (и выдать награды).
func _check_quests() -> void:
	for id: String in quests.keys():
		if not quest_active(id):
			continue
		if current_obj(id) >= (DB.QUESTS[id]["obj"] as Array).size():
			_complete(id)


func check_quests() -> void:
	_check_quests()


func _complete(id: String) -> void:
	var q: Dictionary = DB.QUESTS[id]
	quests[id]["s"] = "done"
	# отметим collect как выполненные, чтобы не зависеть от инвентаря после сдачи
	var r: Dictionary = q.get("reward", {})
	toast.emit("Задание выполнено: «%s»" % q["title"], Color(1.0, 0.85, 0.35))
	_sfx("quest_done")
	if int(r.get("gold", 0)) > 0:
		add_gold(int(r["gold"]), false)
	for it: String in r.get("items", []):
		add_item(it, 1)
	if r.get("pet", false):
		pet["owned"] = true
	if tracked == id:
		tracked = ""
	quest_changed.emit(id)
	changed.emit()
	if int(r.get("xp", 0)) > 0:
		add_xp(int(r["xp"]))
	if q.has("next"):
		start_quest(String(q["next"]))
	if tracked == "":
		for other: String in quests:
			if quest_active(other):
				tracked = other
				break
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.call("save_game")
	var w := get_node_or_null("/root/World")
	if w != null and w.has_method("on_quest_done"):
		w.call("on_quest_done", id)


func active_quests() -> Array:
	var out: Array = []
	for id: String in quests:
		if quest_active(id):
			out.append(id)
	out.sort_custom(func(a: String, b: String) -> bool:
		var ma := bool(DB.QUESTS[a].get("main", false))
		var mb := bool(DB.QUESTS[b].get("main", false))
		if ma != mb:
			return ma
		return int(DB.QUESTS[a]["chapter"]) < int(DB.QUESTS[b]["chapter"]))
	return out


func chapter() -> int:
	var c := 1
	for id: String in quests:
		if bool(DB.QUESTS[id].get("main", false)):
			c = maxi(c, int(DB.QUESTS[id]["chapter"]))
	return c


func _sfx(n: String) -> void:
	var a := get_node_or_null("/root/Audio")
	if a != null:
		a.call("sfx", n)

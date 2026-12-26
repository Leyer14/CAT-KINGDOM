extends RefCounted
## Transactional inventory module. Only execute/restore mutate; snapshots are detached.
signal changed
const Catalog = preload("res://pack/pack_catalog.gd")
const Farming = preload("res://farm/farm_rules.gd")
const MAX_GOLD := 2000000000
const MAX_LEVEL := 5
var _data: Dictionary
var _rng := RandomNumberGenerator.new()

func _init(capacity: int = 30, seed_value: int = 73) -> void:
	_rng.seed = seed_value
	_data = {"version": 1, "capacity": clampi(capacity, 1, 120), "gold": 0, "next_uid": 1, "entries": [], "equipped": {}, "claimed": [], "drops": {}, "shop": Catalog.SHOP.duplicate(true), "rng": str(_rng.state)}
	_data.farm = Farming.initial()

func snapshot() -> Dictionary:
	return _data.duplicate(true)

func count(item: String) -> int:
	var total := 0
	for entry in _data.entries:
		if entry.item == item:
			total += int(entry.count)
	return total

func entry(uid: int) -> Dictionary:
	for value in _data.entries:
		if int(value.uid) == uid:
			return value.duplicate(true)
	return {}

func stats() -> Dictionary:
	var result := {"attack": 0, "defense": 0}
	for uid in _data.equipped.values():
		var value := entry(int(uid))
		var item: Dictionary = Catalog.ITEMS[value.item]
		result.attack += int(item.get("attack", 0)) + (3 * int(value.level) if item.category == "weapon" else 0)
		result.defense += int(item.get("defense", 0)) + (2 * int(value.level) if item.category == "armor" else 0)
	return result

func quote(action: String, args: Dictionary) -> Dictionary:
	# A detached simulation uses exactly the command path, without RNG/stock side effects.
	var simulation = get_script().new()
	simulation.restore(snapshot())
	return simulation.execute(action, args)

func execute(action: String, args: Dictionary = {}) -> Dictionary:
	var before := snapshot()
	_rng.state = int(_data.rng)
	var result := _apply(action, args)
	if not result.get("ok", false):
		_data = before
		_rng.state = int(_data.rng)
		return result
	_data.rng = str(_rng.state)
	changed.emit()
	return result

func _ok(message: String, extra: Dictionary = {}) -> Dictionary:
	var result := {"ok": true, "message": message}
	result.merge(extra)
	return result

func _fail(message: String) -> Dictionary:
	return {"ok": false, "message": message}

func _apply(action: String, args: Dictionary) -> Dictionary:
	if action.begins_with("farm_"):
		return Farming.transact(_data.farm, self, action, args)
	var uid := int(args.get("uid", 0))
	var item_id := str(args.get("item", ""))
	var amount := int(args.get("count", 1))
	match action:
		"store_reward":
			var token := str(args.get("token", ""))
			if token.is_empty() or token in _data.claimed or _data.drops.has(token) or not Catalog.ITEMS.has(item_id) or amount < 1 or amount > 11880:
				return _fail("Неверная отложенная награда.")
			var contents: Array = []
			while amount > 0:
				var moved := mini(amount, int(Catalog.ITEMS[item_id].stack))
				contents.append({"item": item_id, "count": moved, "level": 0})
				amount -= moved
			if contents.size() > 120:
				return _fail("Слишком большая награда.")
			_data.claimed.append(token)
			_data.drops[token] = {"entries": contents, "gold": 0}
			return _ok("Рюкзак полон. Награда оставлена рядом.", {"drop_id": token})
		"set_count":
			# Trusted campaign bridge for legacy scalar callers; still transactional.
			if not Catalog.ITEMS.has(item_id) or amount < 0 or amount > 11880:
				return _fail("Неверное количество ресурсов.")
			for value in _data.entries.duplicate():
				if value.item == item_id:
					if int(value.uid) in _data.equipped.values():
						return _fail("Нельзя заменить надетый предмет.")
					_remove_uid(int(value.uid), int(value.count))
			if amount > 0 and not _add(item_id, amount):
				return _fail("Нет места в рюкзаке.")
			return _ok("Ресурсы обновлены.")
		"set_gold":
			if amount < 0 or amount > MAX_GOLD:
				return _fail("Неверное количество монет.")
			_data.gold = amount
			return _ok("Монеты обновлены.")
		"pickup":
			if not _add(item_id, amount):
				return _fail("Не хватает места или неверный предмет.")
			return _ok("Получено: %s ×%d" % [Catalog.ITEMS[item_id].name, amount])
		"award_gold":
			if amount < 1 or amount > MAX_GOLD - int(_data.gold):
				return _fail("Неверное количество монет.")
			_data.gold += amount
			return _ok("Получено монет: %d" % amount)
		"equip":
			var value := entry(uid)
			if value.is_empty() or not Catalog.ITEMS[value.item].has("slot"):
				return _fail("Этот предмет нельзя надеть.")
			_data.equipped[Catalog.ITEMS[value.item].slot] = uid
			return _ok("Экипировка обновлена.")
		"unequip":
			var slot := str(args.get("slot", ""))
			if not _data.equipped.has(slot):
				return _fail("Ячейка уже пуста.")
			_data.equipped.erase(slot)
			return _ok("Предмет снят.")
		"drop", "sell", "use", "upgrade":
			var value := entry(uid)
			if value.is_empty() or amount < 1 or amount > int(value.count):
				return _fail("Предмет не найден или неверное количество.")
			var item: Dictionary = Catalog.ITEMS[value.item]
			if action == "use":
				if item.category != "consumable":
					return _fail("Этот предмет нельзя использовать.")
				var health := int(args.get("health", 100))
				var max_health := int(args.get("max_health", 100))
				var stamina := int(args.get("stamina", 100))
				var max_stamina := int(args.get("max_stamina", 100))
				if max_health < 1 or max_stamina < 1 or health < 0 or stamina < 0:
					return _fail("Неверное состояние героя.")
				var effects := {"heal": mini(int(item.get("heal", 0)), maxi(0, max_health - health)), "stamina": mini(int(item.get("stamina", 0)), maxi(0, max_stamina - stamina))}
				if effects.heal == 0 and effects.stamina == 0:
					return _fail("Запас уже полон — предмет сохранён.")
				_remove_uid(uid, 1)
				return _ok("Использовано: " + item.name, {"effects": effects})
			if action == "upgrade":
				if item.category not in ["weapon", "armor"] or int(value.level) >= MAX_LEVEL:
					return _fail("Улучшение недоступно. Предел: +5.")
				var cost := upgrade_cost(uid)
				if not _pay(cost.materials, cost.gold):
					return _fail("Для улучшения не хватает ресурсов или монет.")
				for stored in _data.entries:
					if int(stored.uid) == uid:
						stored.level += 1
				return _ok("%s улучшен до +%d" % [item.name, int(value.level) + 1])
			if uid in _data.equipped.values():
				return _fail("Сначала снимите предмет с героя.")
			if action == "sell":
				var proceeds := maxi(1, int(item.price) / 2) * amount
				if proceeds > MAX_GOLD - int(_data.gold):
					return _fail("Кошелёк полон.")
				_remove_uid(uid, amount)
				_data.gold += proceeds
				return _ok("Продано за %d монет." % proceeds)
			var dropped := value.duplicate(true)
			dropped.count = amount
			_remove_uid(uid, amount)
			var token := "dropped:%d" % int(_data.next_uid)
			_data.next_uid += 1
			_data.drops[token] = {"entries": [dropped], "gold": 0}
			return _ok("Предмет оставлен на земле.", {"drop_id": token})
		"buy":
			if not Catalog.SHOP.has(item_id) or amount < 1 or amount > int(_data.shop.get(item_id, 0)):
				return _fail("У торговца нет такого количества.")
			var price: int = int(Catalog.ITEMS[item_id].price) * amount
			if int(_data.gold) < price:
				return _fail("Не хватает монет.")
			if not _add(item_id, amount):
				return _fail("В рюкзаке нет места.")
			_data.gold -= price
			_data.shop[item_id] -= amount
			return _ok("Покупка: %s ×%d" % [Catalog.ITEMS[item_id].name, amount])
		"craft":
			if not Catalog.RECIPES.has(item_id):
				return _fail("Неизвестный рецепт.")
			var recipe: Dictionary = Catalog.RECIPES[item_id]
			if not _pay(recipe.cost, recipe.gold):
				return _fail("Не хватает материалов или монет.")
			if not _add(recipe.item, recipe.count):
				return _fail("Освободите место в рюкзаке.")
			return _ok("Создано: " + Catalog.ITEMS[recipe.item].name)
		"loot", "open_chest":
			var token := str(args.get("token", ""))
			var source := str(args.get("source", "chest" if action == "open_chest" else "slime"))
			if token.is_empty() or token.begins_with("dropped:") or token.length() > 160 or not Catalog.LOOT.has(source):
				return _fail("Неизвестный источник добычи.")
			if (action == "open_chest") != (source in ["chest", "ancient"]):
				return _fail("Неверный тип источника добычи.")
			if token in _data.claimed or _data.drops.has(token):
				return _fail("Эта добыча уже получена.")
			var profile: Dictionary = Catalog.LOOT[source]
			var contents: Array = []
			for key in profile.guaranteed:
				contents.append({"item": key, "count": int(profile.guaranteed[key]), "level": 0})
			var roll := _rng.randi_range(1, 100)
			for choice in profile.rolls:
				roll -= int(choice[1])
				if roll <= 0:
					contents.append({"item": choice[0], "count": 1, "level": 0})
					break
			_data.claimed.append(token)
			_data.drops[token] = {"entries": contents, "gold": 0 if args.get("item_only", false) else _rng.randi_range(int(profile.coins[0]), int(profile.coins[1]))}
			return _ok("Сундук открыт. Заберите добычу." if action == "open_chest" else "Выпала добыча.", {"drop_id": token})
		"collect":
			var token := str(args.get("token", ""))
			if not _data.drops.has(token):
				return _fail("Добычи здесь уже нет.")
			var drop: Dictionary = _data.drops[token]
			if int(drop.gold) > MAX_GOLD - int(_data.gold):
				return _fail("Кошелёк полон.")
			for value in drop.entries:
				if not _add(value.item, value.count, value.level):
					return _fail("Освободите место. Добыча останется на земле.")
			_data.gold += int(drop.gold)
			_data.drops.erase(token)
			return _ok("Добыча собрана. Монет: %d" % int(drop.gold))
	return _fail("Неизвестное действие.")

func upgrade_cost(uid: int) -> Dictionary:
	var value := entry(uid)
	if value.is_empty():
		return {}
	var tier := int(value.level) + 1
	var materials := {"ore": tier * 2, "stone": tier * 2}
	if tier >= 3:
		materials.crystal = tier - 1
	return {"materials": materials, "gold": tier * 20}

func _add(item_id: String, amount: int, level: int = 0) -> bool:
	if not Catalog.ITEMS.has(item_id) or amount < 1 or amount > 11880:
		return false
	var limit := int(Catalog.ITEMS[item_id].stack)
	for value in _data.entries:
		if value.item == item_id and limit > 1 and int(value.count) < limit:
			var moved := mini(amount, limit - int(value.count))
			value.count += moved
			amount -= moved
	while amount > 0:
		if _data.entries.size() >= int(_data.capacity):
			return false
		var moved := mini(amount, limit)
		_data.entries.append({"uid": int(_data.next_uid), "item": item_id, "count": moved, "level": level})
		_data.next_uid += 1
		amount -= moved
	return true

func _remove_uid(uid: int, amount: int) -> void:
	for index in range(_data.entries.size()):
		var value: Dictionary = _data.entries[index]
		if int(value.uid) == uid:
			value.count -= amount
			if int(value.count) == 0:
				_data.entries.remove_at(index)
			return

func _pay(materials: Dictionary, gold: int) -> bool:
	if int(_data.gold) < gold:
		return false
	for key in materials:
		if count(key) < int(materials[key]):
			return false
	for key in materials:
		var remaining := int(materials[key])
		for value in _data.entries.duplicate():
			if value.item == key and remaining > 0:
				var used := mini(int(value.count), remaining)
				_remove_uid(int(value.uid), used)
				remaining -= used
	_data.gold -= gold
	return true

func restore(candidate: Dictionary) -> Dictionary:
	if not _valid(candidate):
		return _fail("Сохранение повреждено или имеет другую версию.")
	_data = _integer_snapshot(candidate)
	# Older version-one packs have no farm. Never replay the starter gift on load.
	_data.farm = Farming.normalized(candidate.get("farm", Farming.initial()))
	_rng.state = int(_data.rng)
	changed.emit()
	return _ok("Рюкзак восстановлен.")

func _integer_snapshot(value: Variant) -> Variant:
	# JSON parses numbers as floats. Normalize after validation so snapshots,
	# identity comparisons and subsequent transactions retain one stable schema.
	if value is float:
		return int(value)
	if value is Array:
		var array: Array = []
		for child in value:
			array.append(_integer_snapshot(child))
		return array
	if value is Dictionary:
		var dictionary: Dictionary = {}
		for key in value:
			dictionary[key] = _integer_snapshot(value[key])
		return dictionary
	return value

func _whole(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floor(float(value)) and value >= low and value <= high

func _valid(candidate: Dictionary) -> bool:
	if candidate.has("farm") and not Farming.valid(candidate.farm):
		return false
	for key in ["version", "capacity", "gold", "next_uid", "entries", "equipped", "claimed", "drops", "shop", "rng"]:
		if not candidate.has(key):
			return false
	if candidate.version != 1 or not _whole(candidate.capacity, 1, 120) or not _whole(candidate.gold, 0, MAX_GOLD) or not _whole(candidate.next_uid, 1, MAX_GOLD):
		return false
	if not candidate.entries is Array or not candidate.equipped is Dictionary or not candidate.claimed is Array or not candidate.drops is Dictionary or not candidate.shop is Dictionary or not candidate.rng is String:
		return false
	if not candidate.rng.is_valid_int() or candidate.entries.size() > int(candidate.capacity):
		return false
	var ids: Array = []
	for value in candidate.entries:
		if not _valid_entry(value) or not value.has("uid") or not _whole(value.uid, 1, int(candidate.next_uid) - 1) or int(value.uid) in ids:
			return false
		ids.append(int(value.uid))
	for slot in candidate.equipped:
		var uid: Variant = candidate.equipped[slot]
		if not slot is String or not Catalog.SLOTS.has(slot) or not _whole(uid, 1, MAX_GOLD) or int(uid) not in ids:
			return false
		for value in candidate.entries:
			if int(value.uid) == int(uid) and Catalog.ITEMS[value.item].get("slot", "") != slot:
				return false
	var tokens: Array = []
	for token in candidate.claimed:
		if not token is String or token.is_empty() or token.length() > 160 or token in tokens:
			return false
		tokens.append(token)
	for token in candidate.drops:
		var drop: Variant = candidate.drops[token]
		if not token is String or token.is_empty() or token.length() > 160 or not drop is Dictionary:
			return false
		if not drop.get("entries") is Array or not _whole(drop.get("gold"), 0, MAX_GOLD) or drop.entries.size() > 120:
			return false
		for value in drop.entries:
			if not _valid_entry(value):
				return false
	if candidate.shop.size() != Catalog.SHOP.size():
		return false
	for item_id in Catalog.SHOP:
		if not _whole(candidate.shop.get(item_id), 0, int(Catalog.SHOP[item_id])):
			return false
	return true

func _valid_entry(value: Variant) -> bool:
	if not value is Dictionary or not value.get("item") is String or not Catalog.ITEMS.has(value.item):
		return false
	var item: Dictionary = Catalog.ITEMS[value.item]
	if not _whole(value.get("count"), 1, int(item.stack)) or not _whole(value.get("level"), 0, MAX_LEVEL):
		return false
	return int(value.level) == 0 or item.category in ["weapon", "armor"]

func save_to(path: String) -> Dictionary:
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return _fail("Не удалось записать сохранение.")
	file.store_string(JSON.stringify(snapshot()))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return _fail("Ошибка записи: прежнее сохранение не изменено.")
	var target := ProjectSettings.globalize_path(path)
	var temporary := ProjectSettings.globalize_path(path + ".tmp")
	var backup := target + ".bak"
	if FileAccess.file_exists(target):
		if FileAccess.file_exists(backup):
			DirAccess.remove_absolute(backup)
		if DirAccess.rename_absolute(target, backup) != OK:
			return _fail("Не удалось создать резервную копию.")
	if DirAccess.rename_absolute(temporary, target) != OK:
		if FileAccess.file_exists(backup):
			DirAccess.rename_absolute(backup, target)
		return _fail("Не удалось заменить сохранение.")
	return _ok("Рюкзак сохранён.")

func load_from(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return _fail("Сохранение рюкзака не найдено.")
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK:
		return _fail("Сохранение повреждено.")
	var parsed: Variant = parser.data
	if not parsed is Dictionary:
		return _fail("Сохранение повреждено.")
	return restore(parsed)

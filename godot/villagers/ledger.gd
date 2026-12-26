extends RefCounted
## Authoritative saved quest ledger. Transactions simulate the existing inventory first.
## No weapon ranks, campaign counters, Mars dialogue or global RNG are owned here.
const Catalog = preload("res://villagers/catalog.gd")
const Pack = preload("res://pack/pack_state.gd")
var _data: Dictionary

func _init() -> void:
	reset()

func reset() -> void:
	_data = {"version": 1, "visited": [], "people": {}}
	for id in Catalog.IDS:
		_data.people[id] = {"stage": 0, "accepted": false, "bond": 0, "daily_day": 0, "daily": "none", "rest_day": 0}

func snapshot() -> Dictionary:
	return _data.duplicate(true)

func person(id: String) -> Dictionary:
	return _data.people.get(id, {}).duplicate(true)

func visit(id: String) -> bool:
	if not Catalog.LANDMARKS.has(id) or id in _data.visited:
		return false
	_data.visited.append(id)
	return true

func daily_cost(id: String, day: int) -> Dictionary:
	var variants: Array = Catalog.PEOPLE[id].daily
	return variants[posmod(day - 1 + Catalog.IDS.find(id), variants.size())].duplicate()

func daily_status(id: String, day: int) -> String:
	var value := person(id)
	return str(value.daily) if int(value.daily_day) == day else "none"

func service_price(id: String) -> int:
	return int(Catalog.PEOPLE[id].gold) if int(_data.people[id].stage) < 2 else (0 if id == "sova" else maxi(1, int(Catalog.PEOPLE[id].gold) - 3))

func transact(id: String, command: String, pack: RefCounted, context: Dictionary) -> Dictionary:
	if not Catalog.IDS.has(id) or int(context.get("day", 0)) < 1:
		return _fail("Неизвестный житель или неверный день.")
	var state := snapshot()
	var inventory := Pack.new()
	if not inventory.restore(pack.snapshot()).ok:
		return _fail("Рюкзак не удалось прочитать.")
	var result := _apply(state, id, command, inventory, context)
	if not result.ok:
		return result
	# One publication point: full bag, missing material and coin cap failures change nothing.
	if not pack.restore(inventory.snapshot()).ok:
		return _fail("Не удалось применить обмен.")
	_data = state
	return result

func _apply(state: Dictionary, id: String, command: String, inventory: RefCounted, ctx: Dictionary) -> Dictionary:
	var who: Dictionary = state.people[id]
	var definition: Dictionary = Catalog.PEOPLE[id]
	var day := int(ctx.day)
	match command:
		"accept":
			if int(who.stage) >= 2 or who.accepted:
				return _fail("Это поручение уже принято или завершено.")
			who.accepted = true
			return _ok("Поручение записано · J — жители и дневник")
		"claim":
			if not who.accepted or int(who.stage) >= 2:
				return _fail("Сначала прими поручение.")
			var quest: Dictionary = definition.quests[int(who.stage)]
			if int(who.stage) == 1 and not definition.landmark in state.visited:
				return _fail("Сначала найди место: " + str(Catalog.LANDMARKS[definition.landmark].name))
			if not _pay(inventory, quest.cost, 0):
				return _fail("Не хватает: " + Catalog.materials(quest.cost))
			if not inventory.execute("award_gold", {"count": int(quest.gold)}).ok:
				return _fail("Не хватает места для монет.")
			who.stage += 1
			who.accepted = false
			who.bond += 2
			return _ok("Спасибо! +%d монет · +%d опыта" % [quest.gold, quest.xp], {"xp": int(quest.xp)})
		"daily_accept":
			if int(who.daily_day) == day and who.daily != "none":
				return _fail("Сегодняшнее поручение уже принято или выполнено.")
			who.daily_day = day
			who.daily = "accepted"
			return _ok("Ежедневное поручение принято. Срок — до конца этого игрового дня.")
		"daily_claim":
			if int(who.daily_day) != day or who.daily != "accepted":
				return _fail("Нет активного поручения на сегодня.")
			if not _pay(inventory, daily_cost(id, day), 0):
				return _fail("Не хватает: " + Catalog.materials(daily_cost(id, day)))
			if not inventory.execute("award_gold", {"count": 18}).ok:
				return _fail("Не хватает места для монет.")
			who.daily = "claimed"
			who.bond = mini(1000, int(who.bond) + 1)
			return _ok("Дневная работа закончена · +18 монет · +8 опыта", {"xp": 8})
		"service":
			if not ctx.get("working", false):
				return _fail("Работаю с 08:00 до 12:00 и с 14:00 до 18:00. Поговорить можно и сейчас.")
			if id == "sova":
				if int(who.rest_day) == day:
					return _fail("Сегодня ты уже отдыхал у сигнального огня.")
				if int(ctx.get("health", 0)) >= int(ctx.get("max_health", 0)) and float(ctx.get("stamina", 0)) >= float(ctx.get("max_stamina", 0)):
					return _fail("Ты уже полон сил. Прибереги привал.")
			if not _pay(inventory, definition.cost, service_price(id)):
				return _fail("Недостаточно материалов или монет.")
			if id == "sova":
				who.rest_day = day
				return _ok("Тёплый огонь, тихая дорога · +35 здоровья и полная выносливость", {"heal": 35, "rest": true})
			if not inventory.execute("pickup", {"item": definition.item, "count": definition.count}).ok:
				return _fail("Рюкзак полон. Освободи место — материалы не списаны.")
			return _ok("Готово. Береги себя в дороге.")
	return _fail("Неизвестное действие.")

func _pay(inventory: RefCounted, cost: Dictionary, gold: int) -> bool:
	if int(inventory.snapshot().gold) < gold:
		return false
	for item in cost:
		if inventory.count(item) < int(cost[item]):
			return false
	for item in cost:
		if not inventory.execute("set_count", {"item": item, "count": inventory.count(item) - int(cost[item])}).ok:
			return false
	return inventory.execute("set_gold", {"count": int(inventory.snapshot().gold) - gold}).ok

func restore(candidate: Variant) -> bool:
	if not candidate is Dictionary or candidate.get("version") != 1:
		return false
	if not candidate.get("visited") is Array or not candidate.get("people") is Dictionary:
		return false
	for point in candidate.visited:
		if not point is String or not Catalog.LANDMARKS.has(point):
			return false
	if candidate.visited.size() > Catalog.LANDMARKS.size():
		return false
	for id in Catalog.IDS:
		var value: Variant = candidate.people.get(id)
		if not value is Dictionary:
			return false
		for key in ["stage", "bond", "daily_day", "rest_day"]:
			var number: Variant = value.get(key)
			if not (number is int or number is float) or not is_finite(float(number)) or float(number) != floor(float(number)):
				return false
			var limit := 2 if key == "stage" else (1000 if key == "bond" else 2000000000)
			if int(number) < 0 or int(number) > limit:
				return false
		if not value.get("accepted") is bool or not value.get("daily") in ["none", "accepted", "claimed"]:
			return false
		if int(value.stage) == 2 and value.accepted:
			return false
	_data = candidate.duplicate(true)
	return true

func _ok(message: String, extra: Dictionary = {}) -> Dictionary:
	var result := {"ok": true, "message": message}
	result.merge(extra)
	return result

func _fail(message: String) -> Dictionary:
	return {"ok": false, "message": message}

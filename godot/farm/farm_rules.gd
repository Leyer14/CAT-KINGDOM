extends RefCounted
## Farm rules live inside the pack transaction. No second wallet or save file.
## All time is active-play game minutes: menus/offline never silently advance crops.
const CROPS := {
	"carrot": {"name": "Морковь", "minutes": 90.0, "yield": 3, "seed_price": 4, "row": 0},
	"wheat": {"name": "Пшеница", "minutes": 150.0, "yield": 4, "seed_price": 5, "row": 1},
	"cabbage": {"name": "Капуста", "minutes": 180.0, "yield": 3, "seed_price": 6, "row": 2},
	"tomato": {"name": "Томаты", "minutes": 210.0, "yield": 4, "seed_price": 7, "row": 3},
	"pumpkin": {"name": "Тыква", "minutes": 300.0, "yield": 2, "seed_price": 9, "row": 4},
}
const UPGRADE_COSTS := [
	{"materials": {"wood": 12, "stone": 8}, "gold": 30},
	{"materials": {"wood": 24, "stone": 16, "ore": 4}, "gold": 90},
]
const LEVEL_NAMES := ["Семейные грядки", "Ухоженный огород", "Большое хозяйство"]
const MAX_HARVESTS := 2000000000

static func cells() -> Array[Vector2i]:
	# Exact fenced ridges authored in Wildwood, not a second procedural field.
	var result: Array[Vector2i] = []
	for bounds in [Vector2i(6, 10), Vector2i(15, 20)]:
		for y in range(57, 61):
			for x in range(bounds.x, bounds.y + 1):
				result.append(Vector2i(x, y))
	return result

static func initial() -> Dictionary:
	var plots: Array = []
	for cell in cells():
		plots.append({"crop": "", "age": 0.0, "watered": false})
	return {"version": 1, "level": 0, "water": 8, "kit_claimed": false, "harvests": 0, "plots": plots}

static func normalized(value: Dictionary) -> Dictionary:
	var result := value.duplicate(true)
	for key in ["version", "level", "water", "harvests"]:
		result[key] = int(result[key])
	for plot in result.plots:
		plot.age = float(plot.age)
	return result

static func unlocked(level: int) -> int:
	return [10, 20, 44][clampi(level, 0, 2)]

static func water_capacity(level: int) -> int:
	return 8 + level * 4

static func duration(crop: String, level: int) -> float:
	return float(CROPS[crop].minutes) / [1.0, 1.15, 1.35][clampi(level, 0, 2)]

static func stage(plot: Dictionary, level: int) -> int:
	if str(plot.crop).is_empty():
		return -1
	return mini(3, int(float(plot.age) / duration(plot.crop, level) * 3.0))

static func valid(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	if value.get("version") != 1 or not _whole(value.get("level"), 0, 2):
		return false
	if not _whole(value.get("water"), 0, water_capacity(int(value.level))) or not _whole(value.get("harvests"), 0, MAX_HARVESTS):
		return false
	if not value.get("kit_claimed") is bool or not value.get("plots") is Array or value.plots.size() != 44:
		return false
	for index in range(value.plots.size()):
		var plot: Variant = value.plots[index]
		if not plot is Dictionary or not plot.get("crop") is String or not plot.get("watered") is bool:
			return false
		if not plot.get("age") is float and not plot.get("age") is int:
			return false
		if not is_finite(float(plot.age)) or plot.age < 0.0 or plot.age > 300.0:
			return false
		if plot.crop == "":
			if plot.age != 0.0 or plot.watered:
				return false
		elif not CROPS.has(plot.crop) or index >= unlocked(int(value.level)) or (not plot.watered and plot.age != 0.0):
			return false
	return true

static func _whole(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floor(float(value)) and value >= low and value <= high

static func _result(ok: bool, message: String) -> Dictionary:
	return {"ok": ok, "message": message}

static func transact(farm: Dictionary, pack: RefCounted, action: String, args: Dictionary) -> Dictionary:
	# Pack.execute owns rollback, RNG and one changed signal for the entire action.
	match action:
		"farm_tick":
			var minutes: Variant = args.get("minutes", 0.0)
			if not (minutes is float or minutes is int) or not is_finite(float(minutes)) or minutes <= 0.0 or minutes > 1440.0:
				return _result(false, "Неверный шаг времени.")
			for plot in farm.plots:
				if plot.crop != "" and plot.watered:
					plot.age = minf(float(CROPS[plot.crop].minutes), float(plot.age) + float(minutes))
			return _result(true, "")
		"farm_kit":
			if farm.kit_claimed:
				return _result(false, "Подарок уже получен.")
			for crop in ["carrot", "wheat", "tomato"]:
				if not pack._add("seed_" + crop, 3):
					return _result(false, "Освободи место для трёх пакетиков семян.")
			farm.kit_claimed = true
			return _result(true, "Семена получены! E — посадить, ещё E — полить.")
		"farm_buy_seed":
			var crop := str(args.get("crop", ""))
			if not CROPS.has(crop):
				return _result(false, "Неизвестные семена.")
			if not pack._pay({}, int(CROPS[crop].seed_price)):
				return _result(false, "Не хватает монет на семена.")
			if not pack._add("seed_" + crop, 1):
				return _result(false, "Нет места в рюкзаке. Монеты сохранены.")
			return _result(true, "Куплены семена: " + CROPS[crop].name)
		"farm_refill":
			if int(farm.water) == water_capacity(int(farm.level)):
				return _result(false, "Лейка уже полна.")
			farm.water = water_capacity(int(farm.level))
			return _result(true, "Лейка наполнена у бочки.")
		"farm_upgrade":
			if int(farm.level) >= 2:
				return _result(false, "Хозяйство уже полностью улучшено.")
			var cost: Dictionary = UPGRADE_COSTS[int(farm.level)]
			if not pack._pay(cost.materials, int(cost.gold)):
				return _result(false, "Не хватает ресурсов или монет для хозяйства.")
			farm.level += 1
			farm.water = water_capacity(int(farm.level))
			return _result(true, "Хозяйство улучшено: " + LEVEL_NAMES[int(farm.level)])
	if action not in ["farm_plant", "farm_water", "farm_harvest"]:
		return _result(false, "Неизвестное действие фермы.")
	if not _whole(args.get("plot"), 0, 43):
		return _result(false, "Нет такой грядки.")
	var index := int(args.plot)
	if index >= unlocked(int(farm.level)):
		return _result(false, "Улучши хозяйство, чтобы открыть эту грядку.")
	var plot: Dictionary = farm.plots[index]
	match action:
		"farm_plant":
			var crop := str(args.get("crop", ""))
			if not CROPS.has(crop) or plot.crop != "":
				return _result(false, "Нужны семена и свободная грядка.")
			if not pack._pay({"seed_" + crop: 1}, 0):
				return _result(false, "Нет семян. H — хозяйство и лавка семян.")
			plot.crop = crop
			plot.age = 0.0
			plot.watered = false
			return _result(true, "Посажено: %s · E — полить" % CROPS[crop].name)
		"farm_water":
			if plot.crop == "" or plot.watered:
				return _result(false, "Эта грядка не нуждается в поливе.")
			if int(farm.water) <= 0:
				return _result(false, "Лейка пуста. H у хозяйства — наполнить.")
			farm.water -= 1
			plot.watered = true
			return _result(true, "Полито. Растение растёт, пока ты играешь.")
		"farm_harvest":
			if plot.crop == "" or stage(plot, int(farm.level)) < 3:
				return _result(false, "Урожай ещё не созрел.")
			if int(farm.harvests) >= MAX_HARVESTS:
				return _result(false, "Достигнут предел счётчика урожая.")
			var crop: String = plot.crop
			var amount := int(CROPS[crop].yield) + (1 if int(farm.level) == 2 else 0)
			if not pack._add(crop, amount):
				return _result(false, "Рюкзак полон. Урожай останется на грядке.")
			plot.crop = ""
			plot.age = 0.0
			plot.watered = false
			farm.harvests += 1
			return _result(true, "Урожай: %s ×%d · продай или используй в рюкзаке" % [CROPS[crop].name, amount])
	return _result(false, "Неизвестное действие фермы.")

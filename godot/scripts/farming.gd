extends Node2D
class_name KingdomFarming

signal changed

const GRID_WIDTH := 5
const GRID_HEIGHT := 4
const TILE_SIZE := 42.0
const FARM_ORIGIN := Vector2(1270, 1330)
var CROP_DATA: Dictionary = {}

var plots: Array[Dictionary] = []
var seeds: Dictionary = {}
var harvest: Dictionary = {}
var selected_seed := "turnip"
var harvested_total := 0

func _ready() -> void:
	_load_crop_data()
	_create_default_plots()
	queue_redraw()

func _load_crop_data() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/crops.json"))
	if not parsed is Dictionary or not parsed.get("crops", []) is Array:
		push_error("CAT KINGDOM crop data is invalid.")
		return
	CROP_DATA.clear()
	seeds.clear()
	harvest.clear()
	for entry in parsed.crops:
		if not entry is Dictionary:
			continue
		var crop_id := String(entry.get("id", ""))
		if crop_id.is_empty():
			continue
		CROP_DATA[crop_id] = {
			"label": String(entry.get("label", crop_id)),
			"grow_days": maxi(1, int(entry.get("grow_days", 2))),
			"sell_price": maxi(1, int(entry.get("sell_price", 1))),
			"seed_price": maxi(1, int(entry.get("seed_price", 1))),
			"color": Color(String(entry.get("color", "#FFFFFF"))),
			"short": String(entry.get("short", crop_id.to_upper()))
		}
		seeds[crop_id] = maxi(0, int(entry.get("initial_seeds", 0)))
		harvest[crop_id] = 0

func get_crop_ids() -> Array[String]:
	var result: Array[String] = []
	for crop_id in CROP_DATA.keys():
		result.append(String(crop_id))
	return result

func _create_default_plots() -> void:
	if not plots.is_empty():
		return
	for y in range(GRID_HEIGHT):
		for x in range(GRID_WIDTH):
			plots.append({
				"position": FARM_ORIGIN + Vector2(x * TILE_SIZE, y * TILE_SIZE),
				"tilled": false,
				"crop": "",
				"days_left": 0,
				"watered": false,
				"mature": false
			})

func select_seed(seed_id: String) -> void:
	if CROP_DATA.has(seed_id):
		selected_seed = seed_id
		changed.emit()
		queue_redraw()

func get_selected_seed_name() -> String:
	return String(CROP_DATA.get(selected_seed, CROP_DATA.turnip).label)

func get_seed_count(seed_id: String) -> int:
	return int(seeds.get(seed_id, 0))

func get_seed_price(seed_id: String) -> int:
	if not CROP_DATA.has(seed_id):
		return 999999
	return int(CROP_DATA[seed_id].seed_price)

func add_seed(seed_id: String, amount: int = 1) -> void:
	if CROP_DATA.has(seed_id) and amount > 0:
		seeds[seed_id] = get_seed_count(seed_id) + amount
		changed.emit()
		queue_redraw()

func get_total_harvest() -> int:
	var total := 0
	for amount in harvest.values():
		total += int(amount)
	return total

func sell_all() -> int:
	var income := 0
	for seed_id in CROP_DATA.keys():
		income += int(harvest.get(seed_id, 0)) * int(CROP_DATA[seed_id].sell_price)
		harvest[seed_id] = 0
	if income > 0:
		changed.emit()
		queue_redraw()
	return income

func interact_at(world_position: Vector2) -> String:
	var nearest_index := -1
	var nearest_distance := 48.0
	for index in range(plots.size()):
		var plot: Dictionary = plots[index]
		var distance: float = world_position.distance_to(plot.position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_index = index
	if nearest_index < 0:
		return ""
	var plot: Dictionary = plots[nearest_index]
	if not bool(plot.get("tilled", false)):
		plot.tilled = true
		plots[nearest_index] = plot
		changed.emit()
		queue_redraw()
		return "Грядка подготовлена. Нажми E ещё раз, чтобы посадить семена."
	if String(plot.get("crop", "")).is_empty():
		var seed_count := get_seed_count(selected_seed)
		if seed_count <= 0:
			return "Семена закончились. Купи их у Марса."
		plot.crop = selected_seed
		plot.days_left = int(CROP_DATA[selected_seed].grow_days)
		plot.watered = false
		plot.mature = false
		seeds[selected_seed] = seed_count - 1
		plots[nearest_index] = plot
		changed.emit()
		queue_redraw()
		return "Посажена культура: %s. Теперь полей её." % get_selected_seed_name()
	if bool(plot.get("mature", false)):
		var crop_id := String(plot.crop)
		harvest[crop_id] = int(harvest.get(crop_id, 0)) + 1
		harvested_total += 1
		plot.crop = ""
		plot.days_left = 0
		plot.watered = false
		plot.mature = false
		plots[nearest_index] = plot
		changed.emit()
		queue_redraw()
		return "Урожай собран: %s." % String(CROP_DATA[crop_id].label)
	if bool(plot.get("watered", false)):
		return "Эта грядка уже полита сегодня."
	plot.watered = true
	plots[nearest_index] = plot
	changed.emit()
	queue_redraw()
	return "Грядка полита. Урожай растёт!"

func advance_day(is_raining: bool = false) -> int:
	var matured := 0
	for index in range(plots.size()):
		var plot: Dictionary = plots[index]
		if not String(plot.get("crop", "")).is_empty() and not bool(plot.get("mature", false)):
			if bool(plot.get("watered", false)):
				plot.days_left = maxi(0, int(plot.get("days_left", 0)) - 1)
				if plot.days_left == 0:
					plot.mature = true
					matured += 1
			plot.watered = is_raining
			plots[index] = plot
	changed.emit()
	queue_redraw()
	return matured

func get_save_data() -> Dictionary:
	return {
		"plots": plots.duplicate(true),
		"seeds": seeds.duplicate(true),
		"harvest": harvest.duplicate(true),
		"selected_seed": selected_seed,
		"harvested_total": harvested_total
	}

func load_save_data(data: Dictionary) -> void:
	var saved_plots: Variant = data.get("plots", [])
	if saved_plots is Array and not saved_plots.is_empty():
		plots.clear()
		for value in saved_plots:
			if value is Dictionary:
				plots.append(value.duplicate(true))
	_create_default_plots()
	var saved_seeds: Variant = data.get("seeds", {})
	if saved_seeds is Dictionary:
		for key in CROP_DATA.keys():
			seeds[key] = maxi(0, int(saved_seeds.get(key, seeds.get(key, 0))))
	var saved_harvest: Variant = data.get("harvest", {})
	if saved_harvest is Dictionary:
		for key in CROP_DATA.keys():
			harvest[key] = maxi(0, int(saved_harvest.get(key, 0)))
	harvested_total = maxi(0, int(data.get("harvested_total", get_total_harvest())))
	var saved_selected := String(data.get("selected_seed", "turnip"))
	if CROP_DATA.has(saved_selected):
		selected_seed = saved_selected
	changed.emit()
	queue_redraw()

func _draw() -> void:
	var field_rect := Rect2(FARM_ORIGIN - Vector2(28, 38), Vector2(GRID_WIDTH * TILE_SIZE + 32, GRID_HEIGHT * TILE_SIZE + 58))
	draw_rect(field_rect, Color("#4b603b"), true)
	draw_rect(field_rect, Color("#d9c18c"), false, 3.0)
	draw_string(ThemeDB.fallback_font, FARM_ORIGIN + Vector2(-18, -22), "ФЕРМА КОРОЛЕВСТВА", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#f6dfaa"))
	for plot in plots:
		var center: Vector2 = plot.position
		var rect := Rect2(center - Vector2(18, 18), Vector2(36, 36))
		draw_rect(rect, Color("#8a6443") if bool(plot.get("tilled", false)) else Color("#5d7544"), true)
		draw_rect(rect, Color("#d4ae78"), false, 1.2)
		if bool(plot.get("watered", false)):
			draw_rect(rect.grow(-3), Color("#5b6d79"), true)
		var crop_id := String(plot.get("crop", ""))
		if crop_id.is_empty():
			if bool(plot.get("tilled", false)):
				draw_line(center + Vector2(-10, -5), center + Vector2(10, -5), Color("#b58a5b"), 2.0)
				draw_line(center + Vector2(-10, 4), center + Vector2(10, 4), Color("#b58a5b"), 2.0)
			continue
		var crop_color: Color = CROP_DATA[crop_id].color
		var height := 1.0 if bool(plot.get("mature", false)) else (0.45 if int(plot.get("days_left", 0)) <= 1 else 0.2)
		draw_line(center + Vector2(0, 11), center + Vector2(0, 11 - 15 * height), Color("#4f9b4e"), 3.0)
		draw_circle(center + Vector2(-7, 7 - 8 * height), 5 + height * 2, Color("#75b96a"))
		draw_circle(center + Vector2(7, 7 - 8 * height), 5 + height * 2, Color("#5d9c50"))
		if bool(plot.get("mature", false)):
			draw_circle(center + Vector2(0, -8), 7, crop_color)
			draw_circle(center + Vector2(-3, -10), 2, Color("#fff1be"))


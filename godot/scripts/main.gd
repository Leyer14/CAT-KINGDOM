extends Node2D
const WorldScript = preload("res://scripts/world.gd")
const PlayerScript = preload("res://scripts/player.gd")
const ControlsScript = preload("res://scripts/virtual_controls.gd")
const MiniMapScript = preload("res://scripts/minimap.gd")
const FarmingScript = preload("res://scripts/farming.gd")
const WeatherScript = preload("res://scripts/weather_overlay.gd")
const SaveManagerScript = preload("res://scripts/save_manager.gd")
const InteriorRoomScript = preload("res://scripts/interior_room.gd")
var player: KingdomPlayer
var world: KingdomWorld
var farm
var trader: AnimatedSprite2D
var trader_name_tag: Label
var interior_catalog: Dictionary = {}
var interior_room: KingdomInteriorRoom
var interior_return_position := Vector2.ZERO
var interior_map_was_visible := true
var villagers: Array[Dictionary] = []
var relationships: Dictionary = {"Mira": 0, "Bruno": 0, "Luna": 0, "Ellie": 0}
var gifts_today: Dictionary = {}
var sfx_player: AudioStreamPlayer
var impact_player: AudioStreamPlayer
var footstep_timer := 0.0
var hp_label: Label
var stamina_label: Label
var resource_label: Label
var quest_label: Label
var farm_label: Label
var clock_label: Label
var interaction_prompt: Label
var toast_label: Label
var pause_panel: PanelContainer
var inventory_dialog: AcceptDialog
var journal_dialog: AcceptDialog
var virtual_controls: Control
var mini_map: Control
var context_menu: PopupMenu
var context_menu_mode := ""
var sound_button: Button
var ui_theme: Theme
var appearance_options: Dictionary = {}
var character_appearance: Dictionary = {"coat": "ginger", "pattern": "tabby", "features": "classic_long", "outfit": "traveler", "eyes": "amber"}
var character_creator_panel: PanelContainer
var character_creator_labels: Dictionary = {}
var weather_overlay: KingdomWeatherOverlay
var weather_catalog: Dictionary = {}
var weather_type := ""
var npc_schedule_timer := 0.0
var save_manager: KingdomSaveManager
var active_save_slot := 1
var sound_enabled := true
var wood := 0
var wood_gathered_total := 0
var stone := 0
var stone_gathered_total := 0
var berries := 0
var fish := 0
var meals := 0
var fishing_state := "idle"
var fishing_timer := 0.0
var coins := 0
var kills := 0
var xp := 0
var weapon_level := 1
var hunt_claimed := false
var gather_claimed := false
var crystals_gathered_total := 0
var herbs_gathered_total := 0
var rare_quest_claimed := false
var harvest_quest_claimed := false
var quest_catalog: Array[Dictionary] = []
var recipe_catalog: Array[Dictionary] = []
var craft_menu_recipe_ids: Dictionary = {}
var story_stage := 0
var boss_defeated := false
var game_day := 1
var game_minutes := 480.0
var toast_time := 0.0
var enemy_hit_cooldown := 0.0
const LAKE_FISHING_CENTER := Vector2(1200, 850)
const LAKE_FISHING_RADIUS := 360.0
const RESOURCE_INTERACTION_RANGE := 112.0
func _ready() -> void:
	add_to_group("game_root")
	_load_appearance_options()
	_load_weather_data()
	_load_quest_data()
	_load_recipe_data()
	_load_interior_data()
	save_manager = SaveManagerScript.new()
	save_manager.name = "SaveManager"
	add_child(save_manager)
	var existing_save := save_manager.slot_has_save(active_save_slot)
	_setup_gamepad_controls()
	world = WorldScript.new()
	world.name = "World"
	add_child(world)
	var exterior_doors: Variant = interior_catalog.get("exterior_doors", [])
	if exterior_doors is Array:
		world.set_exterior_doors(exterior_doors)
	farm = FarmingScript.new()
	farm.name = "Farm"
	add_child(farm)
	player = PlayerScript.new()
	player.name = "Player"
	player.add_to_group("player")
	player.position = world.get_spawn_point()
	player.health_changed.connect(_update_hud)
	player.stamina_changed.connect(_update_hud)
	player.attacked.connect(_on_attack)
	player.gather_requested.connect(_on_gather_requested)
	add_child(player)
	_create_trader()
	_create_villagers()
	_setup_audio()
	_build_hud()
	_load_game()
	if weather_type.is_empty():
		_roll_weather()
	else:
		_apply_weather()
	_apply_character_appearance()
	_update_hud()
	if not existing_save:
		_open_character_creator()
func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	ui_theme = load("res://assets/ui/catkingdom_theme.tres") as Theme
	weather_overlay = WeatherScript.new()
	weather_overlay.name = "WeatherOverlay"
	layer.add_child(weather_overlay)

	# Compact status panel: the playfield stays open and readable.
	var info_panel := PanelContainer.new()
	info_panel.name = "StatusPanel"
	info_panel.position = Vector2(8, 8)
	info_panel.custom_minimum_size = Vector2(206, 0)
	info_panel.theme = ui_theme
	info_panel.add_theme_stylebox_override("panel", _panel_style())
	layer.add_child(info_panel)
	var info_stack := VBoxContainer.new()
	info_stack.add_theme_constant_override("separation", 2)
	info_panel.add_child(info_stack)

	var title := Label.new()
	title.text = "CAT KINGDOM"
	title.add_theme_color_override("font_color", Color("#f3d69a"))
	title.add_theme_font_size_override("font_size", 12)
	info_stack.add_child(title)

	clock_label = Label.new()
	clock_label.add_theme_font_size_override("font_size", 8)
	info_stack.add_child(clock_label)
	hp_label = Label.new()
	hp_label.add_theme_font_size_override("font_size", 8)
	info_stack.add_child(hp_label)
	stamina_label = Label.new()
	stamina_label.add_theme_font_size_override("font_size", 8)
	info_stack.add_child(stamina_label)
	resource_label = Label.new()
	resource_label.add_theme_font_size_override("font_size", 8)
	resource_label.add_theme_color_override("font_color", Color("#e8d9b2"))
	info_stack.add_child(resource_label)
	quest_label = Label.new()
	quest_label.add_theme_font_size_override("font_size", 8)
	quest_label.add_theme_color_override("font_color", Color("#e6d9ac"))
	quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_label.custom_minimum_size = Vector2(0, 30)
	info_stack.add_child(quest_label)
	farm_label = Label.new()
	farm_label.add_theme_font_size_override("font_size", 8)
	farm_label.add_theme_color_override("font_color", Color("#cde6b7"))
	info_stack.add_child(farm_label)

	# Context prompt is centered above the character and only appears when useful.
	interaction_prompt = Label.new()
	interaction_prompt.name = "InteractionPrompt"
	interaction_prompt.anchor_left = 0.5
	interaction_prompt.anchor_right = 0.5
	interaction_prompt.offset_left = -210
	interaction_prompt.offset_right = 210
	interaction_prompt.offset_top = 60
	interaction_prompt.offset_bottom = 82
	interaction_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	interaction_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	interaction_prompt.add_theme_font_size_override("font_size", 9)
	interaction_prompt.add_theme_color_override("font_color", Color("#fff1c8"))
	interaction_prompt.visible = false
	layer.add_child(interaction_prompt)

	toast_label = Label.new()
	toast_label.anchor_left = 0.5
	toast_label.anchor_right = 0.5
	toast_label.offset_left = -220
	toast_label.offset_right = 220
	toast_label.offset_top = 30
	toast_label.offset_bottom = 54
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 11)
	toast_label.add_theme_color_override("font_color", Color("#fff0b8"))
	layer.add_child(toast_label)

	# Inventory and journal are separate full-size PC windows.
	inventory_dialog = AcceptDialog.new()
	inventory_dialog.title = "Рюкзак королевства"
	inventory_dialog.dialog_text = ""
	inventory_dialog.min_size = Vector2i(360, 280)
	inventory_dialog.theme = ui_theme
	layer.add_child(inventory_dialog)
	journal_dialog = AcceptDialog.new()
	journal_dialog.title = "Журнал путешественника"
	journal_dialog.dialog_text = ""
	journal_dialog.min_size = Vector2i(380, 300)
	journal_dialog.theme = ui_theme
	layer.add_child(journal_dialog)

	var credits_button := Button.new()
	credits_button.text = "АВТОРЫ И ЛИЦЕНЗИИ"
	credits_button.add_theme_font_size_override("font_size", 10)
	credits_button.add_theme_stylebox_override("normal", _button_style(Color("#425a62")))
	var credits_dialog := AcceptDialog.new()
	credits_dialog.title = "Авторы и лицензии"
	credits_dialog.dialog_text = "CAT KINGDOM — оригинальный проект.\n\nКот и анимации: skristi, Gray Cat Asset Pack, CC BY 4.0.\nhttps://opengameart.org/content/gray-cat-asset-pack\n\nТайлы, окружение и звуки: Kenney, CC0 1.0.\nhttps://kenney.nl\n\nОригинальные враги и предметы: CAT KINGDOM."
	layer.add_child(credits_dialog)
	credits_button.pressed.connect(credits_dialog.popup_centered)

	# Compact hotbar: actions are labelled by intent, not by hidden letter shortcuts.
	var action_panel := PanelContainer.new()
	action_panel.name = "Quickbar"
	action_panel.anchor_left = 0.5
	action_panel.anchor_right = 0.5
	action_panel.anchor_top = 1.0
	action_panel.anchor_bottom = 1.0
	action_panel.offset_left = -304
	action_panel.offset_right = 304
	action_panel.offset_top = -88
	action_panel.offset_bottom = -8
	action_panel.theme = ui_theme
	action_panel.add_theme_stylebox_override("panel", _panel_style())
	layer.add_child(action_panel)
	var action_stack := VBoxContainer.new()
	action_stack.add_theme_constant_override("separation", 2)
	action_panel.add_child(action_stack)

	var quick_row := HBoxContainer.new()
	quick_row.add_theme_constant_override("separation", 4)
	action_stack.add_child(quick_row)
	var action_buttons := [
		{"label": "КРАФТ", "callback": _open_craft_menu, "color": Color("#80633d")},
		{"label": "РЮКЗАК", "callback": _open_inventory, "color": Color("#425a62")},
		{"label": "ЖУРНАЛ", "callback": _open_journal, "color": Color("#6b5147")},
		{"label": "НАГРАДЫ", "callback": _claim_quests, "color": Color("#8c6840")},
		{"label": "ПАУЗА", "callback": _toggle_pause, "color": Color("#6b5147")}
	]
	for item in action_buttons:
		var action_button := Button.new()
		action_button.text = String(item.label)
		action_button.custom_minimum_size = Vector2(0, 28)
		action_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action_button.theme = ui_theme
		action_button.add_theme_font_size_override("font_size", 8)
		action_button.add_theme_stylebox_override("normal", _button_style(item.color))
		action_button.pressed.connect(item.callback)
		quick_row.add_child(action_button)

	var farm_row := HBoxContainer.new()
	farm_row.add_theme_constant_override("separation", 4)
	action_stack.add_child(farm_row)
	var crop_ids: Array[String] = farm.get_crop_ids()
	for seed_index in range(mini(8, crop_ids.size())):
		var seed_id: String = crop_ids[seed_index]
		var short_name := String(farm.CROP_DATA[seed_id].get("short", seed_id.to_upper()))
		var seed_button := Button.new()
		seed_button.text = "%d · %s" % [seed_index + 1, short_name]
		seed_button.custom_minimum_size = Vector2(0, 24)
		seed_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seed_button.theme = ui_theme
		seed_button.add_theme_font_size_override("font_size", 7)
		seed_button.add_theme_stylebox_override("normal", _button_style(Color("#527448")))
		seed_button.pressed.connect(_select_seed.bind(seed_id))
		farm_row.add_child(seed_button)

	credits_button.custom_minimum_size = Vector2(0, 26)
	credits_button.add_theme_font_size_override("font_size", 9)
	# Keep credits accessible from the pause panel instead of adding another HUD row.
	_build_pause_menu(layer)
	var pause_stack := pause_panel.get_child(0) as VBoxContainer
	pause_stack.add_child(credits_button)
	var appearance_button := Button.new()
	appearance_button.text = "ИЗМЕНИТЬ ВНЕШНОСТЬ"
	appearance_button.custom_minimum_size = Vector2(260, 24)
	appearance_button.pressed.connect(_open_character_creator)
	pause_stack.add_child(appearance_button)

	virtual_controls = ControlsScript.new()
	virtual_controls.name = "VirtualControls"
	layer.add_child(virtual_controls)
	_setup_context_menu(layer)
	mini_map = MiniMapScript.new()
	mini_map.name = "MiniMap"
	layer.add_child(mini_map)
	_build_character_creator(layer)
func _load_appearance_options() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/character_options.json"))
	if parsed is Dictionary:
		appearance_options = parsed
	else:
		push_error("Character customization option data is invalid.")

func _load_weather_data() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/weather.json"))
	if parsed is Dictionary:
		weather_catalog = parsed
	else:
		push_error("CAT KINGDOM weather data is invalid.")

func _load_quest_data() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/quests.json"))
	if parsed is Dictionary and parsed.get("quests", []) is Array:
		quest_catalog.clear()
		for value in parsed.quests:
			if value is Dictionary:
				quest_catalog.append(value.duplicate(true))
	else:
		push_error("CAT KINGDOM quest data is invalid.")

func _load_recipe_data() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/recipes.json"))
	if parsed is Dictionary and parsed.get("recipes", []) is Array:
		recipe_catalog.clear()
		for value in parsed.recipes:
			if value is Dictionary:
				recipe_catalog.append(value.duplicate(true))
	else:
		push_error("CAT KINGDOM recipe data is invalid.")

func _load_interior_data() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/interiors.json"))
	if parsed is Dictionary and parsed.get("rooms", []) is Array and parsed.get("exterior_doors", []) is Array:
		interior_catalog = parsed
	else:
		push_error("CAT KINGDOM interior data is invalid.")

func _get_quest_progress_value(progress_id: String) -> int:
	match progress_id:
		"kills": return kills
		"wood": return wood_gathered_total
		"stone": return stone_gathered_total
		"crystals": return crystals_gathered_total
		"herbs": return herbs_gathered_total
		"crops": return farm.harvested_total
	return 0

func _is_side_quest_claimed(quest_id: String) -> bool:
	match quest_id:
		"hunt": return hunt_claimed
		"gather": return gather_claimed
		"rare": return rare_quest_claimed
		"harvest": return harvest_quest_claimed
	return false

func _set_side_quest_claimed(quest_id: String) -> void:
	match quest_id:
		"hunt": hunt_claimed = true
		"gather": gather_claimed = true
		"rare": rare_quest_claimed = true
		"harvest": harvest_quest_claimed = true



func _get_weather_definition() -> Dictionary:
	var values: Variant = weather_catalog.get("weather", [])
	if values is Array:
		for value in values:
			if value is Dictionary and String(value.get("id", "")) == weather_type:
				return value
	return {"id": "sunny", "name": "Ясно", "rain": false, "modulate": "#FFFFFF"}

func _roll_weather() -> void:
	var values: Variant = weather_catalog.get("weather", [])
	if not values is Array or values.is_empty():
		weather_type = "sunny"
		_apply_weather()
		return
	var total_weight := 0
	for value in values:
		if value is Dictionary:
			total_weight += maxi(0, int(value.get("weight", 1)))
	if total_weight <= 0:
		weather_type = "sunny"
		_apply_weather()
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 241226 + game_day * 7919
	var roll := rng.randi_range(1, total_weight)
	for value in values:
		if not value is Dictionary:
			continue
		roll -= maxi(0, int(value.get("weight", 1)))
		if roll <= 0:
			weather_type = String(value.get("id", "sunny"))
			break
	_apply_weather()

func _apply_weather() -> void:
	var definition := _get_weather_definition()
	if is_instance_valid(weather_overlay):
		weather_overlay.set_rain_enabled(bool(definition.get("rain", false)))
	if is_instance_valid(clock_label):
		_update_clock()

func _get_villager_schedule_target(villager: Dictionary) -> Vector2:
	var hour := int(game_minutes / 60.0) % 24
	if weather_type == "rainy" and hour >= 6 and hour < 19:
		return villager.get("home_position", villager.sprite.position)
	if hour >= 19 or hour < 6:
		return villager.get("home_position", villager.sprite.position)
	if hour < 13:
		return villager.get("work_position", villager.sprite.position)
	return villager.get("hangout_position", villager.sprite.position)

func _update_villager_schedules(delta: float) -> void:
	npc_schedule_timer -= delta
	if npc_schedule_timer <= 0.0:
		npc_schedule_timer = 5.0
		for villager in villagers:
			villager.schedule_target = _get_villager_schedule_target(villager)
	for villager in villagers:
		var actor := villager.sprite as AnimatedSprite2D
		if not is_instance_valid(actor):
			continue
		var target: Vector2 = villager.get("schedule_target", actor.position)
		actor.position = actor.position.move_toward(target, delta * 42.0)
		actor.z_index = clampi(int(actor.position.y / 32.0), 0, 100)
		var tag := villager.get("name_tag") as Label
		if is_instance_valid(tag):
			tag.position = actor.position + Vector2(-58, -42)


func _build_character_creator(layer: CanvasLayer) -> void:
	character_creator_panel = PanelContainer.new()
	character_creator_panel.name = "CharacterCreator"
	character_creator_panel.anchor_left = 0.5
	character_creator_panel.anchor_right = 0.5
	character_creator_panel.anchor_top = 0.5
	character_creator_panel.anchor_bottom = 0.5
	character_creator_panel.offset_left = -202
	character_creator_panel.offset_right = 202
	character_creator_panel.offset_top = -142
	character_creator_panel.offset_bottom = 142
	character_creator_panel.theme = ui_theme
	character_creator_panel.add_theme_stylebox_override("panel", _panel_style())
	character_creator_panel.visible = false
	layer.add_child(character_creator_panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 3)
	character_creator_panel.add_child(stack)
	var title := Label.new()
	title.text = "СОЗДАЙ СВОЕГО КОТА"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("#f3d69a"))
	title.add_theme_font_size_override("font_size", 12)
	stack.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Выбери шерсть, рисунок и одежду. Внешность сохранится в игре."
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 7)
	stack.add_child(subtitle)
	var groups: Array[Dictionary] = [
		{"id": "coat", "label": "ОКРАС"},
		{"id": "pattern", "label": "РИСУНОК"},
		{"id": "features", "label": "УШИ / ХВОСТ"},
		{"id": "outfit", "label": "ОДЕЖДА"},
		{"id": "eyes", "label": "ГЛАЗА"}
	]
	for group in groups:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		stack.add_child(row)
		var heading := Label.new()
		heading.text = String(group.label)
		heading.custom_minimum_size = Vector2(76, 20)
		heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		heading.add_theme_font_size_override("font_size", 8)
		row.add_child(heading)
		var previous := Button.new()
		previous.text = "◀"
		previous.custom_minimum_size = Vector2(26, 22)
		previous.theme = ui_theme
		previous.pressed.connect(_cycle_appearance.bind(String(group.id), -1))
		row.add_child(previous)
		var value_label := Label.new()
		value_label.custom_minimum_size = Vector2(220, 20)
		value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		value_label.add_theme_font_size_override("font_size", 8)
		row.add_child(value_label)
		character_creator_labels[String(group.id)] = value_label
		var next := Button.new()
		next.text = "▶"
		next.custom_minimum_size = Vector2(26, 22)
		next.theme = ui_theme
		next.pressed.connect(_cycle_appearance.bind(String(group.id), 1))
		row.add_child(next)
	var begin_button := Button.new()
	begin_button.text = "НАЧАТЬ ПРИКЛЮЧЕНИЕ"
	begin_button.custom_minimum_size = Vector2(0, 28)
	begin_button.theme = ui_theme
	begin_button.add_theme_font_size_override("font_size", 9)
	begin_button.pressed.connect(_complete_character_creation)
	stack.add_child(begin_button)
	_update_character_creator_labels()

func _appearance_group_key(group_id: String) -> String:
	match group_id:
		"coat": return "coats"
		"pattern": return "patterns"
		"features": return "features"
		"outfit": return "outfits"
		"eyes": return "eyes"
	return ""

func _update_character_creator_labels() -> void:
	for group_id in character_creator_labels.keys():
		var label := character_creator_labels[group_id] as Label
		var values: Variant = appearance_options.get(_appearance_group_key(String(group_id)), [])
		var current_id := String(character_appearance.get(group_id, ""))
		if values is Array:
			for value in values:
				if value is Dictionary and String(value.get("id", "")) == current_id:
					label.text = String(value.get("name", current_id))
					break

func _cycle_appearance(group_id: String, direction: int) -> void:
	var values: Variant = appearance_options.get(_appearance_group_key(group_id), [])
	if not values is Array or values.is_empty():
		return
	var selected_index := 0
	for index in range(values.size()):
		if values[index] is Dictionary and String(values[index].get("id", "")) == String(character_appearance.get(group_id, "")):
			selected_index = index
			break
	selected_index = posmod(selected_index + direction, values.size())
	character_appearance[group_id] = String(values[selected_index].get("id", ""))
	_apply_character_appearance()
	_update_character_creator_labels()

func _apply_character_appearance() -> void:
	if is_instance_valid(player):
		player.apply_appearance(character_appearance)

func _open_character_creator() -> void:
	if not is_instance_valid(character_creator_panel):
		return
	_update_character_creator_labels()
	character_creator_panel.visible = true

func _complete_character_creation() -> void:
	if is_instance_valid(character_creator_panel):
		character_creator_panel.visible = false
	_apply_character_appearance()
	_save_game()
	_show_toast("Добро пожаловать в CAT KINGDOM!")

func _open_save_menu() -> void:
	if context_menu == null or save_manager == null:
		return
	context_menu_mode = "save_slots"
	context_menu.clear()
	for slot in range(1, save_manager.SLOT_COUNT + 1):
		var summary := save_manager.get_slot_summary(slot)
		context_menu.add_item("СОХРАНИТЬ В СЛОТ %d · %s" % [slot, summary], slot)
	context_menu.position = Vector2i((get_viewport().get_visible_rect().size * 0.5).round())
	context_menu.popup()

func _open_load_menu() -> void:
	if context_menu == null or save_manager == null:
		return
	context_menu_mode = "load_slots"
	context_menu.clear()
	for slot in range(1, save_manager.SLOT_COUNT + 1):
		var summary := save_manager.get_slot_summary(slot)
		var label := "ЗАГРУЗИТЬ СЛОТ %d · %s" % [slot, summary]
		context_menu.add_item(label, slot)
		context_menu.set_item_disabled(context_menu.get_item_count() - 1, not save_manager.slot_has_save(slot))
	context_menu.position = Vector2i((get_viewport().get_visible_rect().size * 0.5).round())
	context_menu.popup()

func _setup_context_menu(layer: CanvasLayer) -> void:
	context_menu = PopupMenu.new()
	context_menu.name = "ContextActions"
	context_menu.theme = ui_theme
	context_menu.id_pressed.connect(_on_context_action_selected)
	layer.add_child(context_menu)

func _open_context_menu(mode: String) -> void:
	if context_menu == null:
		return
	context_menu_mode = mode
	context_menu.clear()
	match mode:
		"campfire":
			context_menu.add_item("Отдохнуть", 1)
			context_menu.add_item("Приготовить рыбное рагу", 2)
			context_menu.add_item("Съесть рагу", 3)
			context_menu.add_item("Спать до утра", 4)
			context_menu.add_item("Рецепты и строительство", 5)
		"trader":
			context_menu.add_item("Купить выбранные семена", 1)
			context_menu.add_item("Продать товары и урожай", 2)
		"villager":
			context_menu.add_item("Поговорить", 1)
			context_menu.add_item("Подарить предмет", 2)
		"craft":
			craft_menu_recipe_ids.clear()
			for index in range(recipe_catalog.size()):
				var recipe: Dictionary = recipe_catalog[index]
				var recipe_id := String(recipe.get("id", ""))
				var recipe_name := String(recipe.get("name", recipe_id))
				var cost: Dictionary = recipe.get("cost", {})
				var cost_text := _recipe_cost_text(cost)
				var item_id := index + 1
				craft_menu_recipe_ids[item_id] = recipe_id
				context_menu.add_item("%s · %s" % [recipe_name, cost_text], item_id)

	var mouse_position := get_viewport().get_mouse_position()
	context_menu.position = Vector2i(mouse_position.round())
	context_menu.popup()

func _on_context_action_selected(action_id: int) -> void:
	match context_menu_mode:
		"save_slots":
			active_save_slot = action_id
			_save_game()
			_show_toast("Игра сохранена в слот %d" % active_save_slot)
			_update_hud()
		"load_slots":
			active_save_slot = action_id
			_load_game()
			_apply_character_appearance()
			_update_hud()
			_show_toast("Загружен слот %d" % active_save_slot)
		"campfire":
			match action_id:
				1: _rest_at_campfire()
				2: _cook_meal()
				3: _eat_meal()
				4: _sleep_at_campfire()
				5:
					context_menu.hide()
					_open_context_menu("craft")
		"trader":
			match action_id:
				1: _buy_selected_seed()
				2: _sell_all_goods()
		"villager":
			match action_id:
				1: _talk_to_villager()
				2: _give_villager_gift()
		"craft":
			var recipe_id := String(craft_menu_recipe_ids.get(action_id, ""))
			if not recipe_id.is_empty():
				_craft_recipe(recipe_id)
	context_menu_mode = ""

func _recipe_cost_text(cost: Dictionary) -> String:
	var labels := {"wood": "д", "stone": "к", "berries": "я", "fish": "р"}
	var parts := PackedStringArray()
	for key in ["wood", "stone", "berries", "fish"]:
		var amount := int(cost.get(key, 0))
		if amount > 0:
			parts.append("%s%d" % [String(labels[key]), amount])
	return " ".join(parts) if not parts.is_empty() else "бесплатно"

func _has_recipe_ingredients(cost: Dictionary) -> bool:
	return (
		wood >= int(cost.get("wood", 0))
		and stone >= int(cost.get("stone", 0))
		and berries >= int(cost.get("berries", 0))
		and fish >= int(cost.get("fish", 0))
	)

func _craft_recipe(recipe_id: String) -> void:
	var recipe: Dictionary = {}
	for value in recipe_catalog:
		if String(value.get("id", "")) == recipe_id:
			recipe = value
			break
	if recipe.is_empty():
		_show_toast("Рецепт не найден")
		return
	var station := String(recipe.get("station", "any"))
	if station == "campfire" and not _is_near_campfire():
		_show_toast("Этот рецепт можно приготовить только у костра")
		return
	var cost: Dictionary = recipe.get("cost", {})
	if not _has_recipe_ingredients(cost):
		_show_toast("Не хватает ресурсов: %s" % _recipe_cost_text(cost))
		return
	var output: Dictionary = recipe.get("output", {})
	var output_type := String(output.get("type", ""))
	var place_position := (player.position + player.facing * 52.0).snapped(Vector2(32, 32))
	if output_type == "structure" and not world.can_place_structure(place_position):
		_show_toast("Здесь нельзя разместить предмет — выбери свободное место")
		return
	wood -= int(cost.get("wood", 0))
	stone -= int(cost.get("stone", 0))
	berries -= int(cost.get("berries", 0))
	fish -= int(cost.get("fish", 0))
	match output_type:
		"structure":
			var structure_kind := String(output.get("kind", ""))
			world.add_built_structure(structure_kind, place_position)
			_show_toast("Создано: %s" % String(recipe.get("name", structure_kind)))
		"meal":
			meals += maxi(1, int(output.get("amount", 1)))
			_show_toast("Приготовлено: %s" % String(recipe.get("name", "блюдо")))
		"upgrade":
			weapon_level += 1
			_show_toast("Оружие улучшено: уровень %d" % weapon_level)
		_:
			_show_toast("Рецепт пока недоступен")
	_play_sfx("chop.ogg")
	_update_hud()
	_save_game()

func _is_near_campfire() -> bool:
	for structure in world.structures:
		if structure.kind == "campfire" and player.position.distance_to(structure.position) < 92.0:
			return true
	return false

func _open_craft_menu() -> void:
	_open_context_menu("craft")

func _rest_at_campfire() -> void:
	for structure in world.structures:
		if structure.kind == "campfire" and player.position.distance_to(structure.position) < 92.0:
			player.heal(30)
			player.stamina = player.MAX_STAMINA
			player.stamina_changed.emit(player.stamina)
			_show_toast("У костра ты восстановил силы")
			_save_game()
			return
	_show_toast("Подойди к костру, чтобы отдохнуть")

func _sell_all_goods() -> void:
	var berry_income := berries * 4
	var fish_income := fish * 6
	var crop_income: int = farm.sell_all()
	var income := berry_income + fish_income + crop_income
	if income <= 0:
		_show_toast("Пока нечего продавать")
		return
	berries = 0
	fish = 0
	coins += income
	_play_sfx("handleCoins.ogg")
	_show_toast("Товары проданы: +%d монет" % income)
	_update_hud()
	_save_game()

func _create_villagers() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/npcs.json"))
	if not parsed is Dictionary or not parsed.get("npcs", []) is Array:
		push_error("CAT KINGDOM NPC data is invalid.")
		return
	for definition in parsed.npcs:
		if not definition is Dictionary:
			continue
		var start_data: Array = definition.get("position", [800, 900])
		var home_data: Array = definition.get("home", start_data)
		var work_data: Array = definition.get("work", start_data)
		var hangout_data: Array = definition.get("hangout", start_data)
		var start_position := Vector2(float(start_data[0]), float(start_data[1]))
		var home_position := Vector2(float(home_data[0]), float(home_data[1]))
		var work_position := Vector2(float(work_data[0]), float(work_data[1]))
		var hangout_position := Vector2(float(hangout_data[0]), float(hangout_data[1]))
		var villager_sprite := AnimatedSprite2D.new()
		villager_sprite.name = "Villager_" + String(definition.id)
		villager_sprite.sprite_frames = player.hero_sprite.sprite_frames if player.hero_sprite != null else null
		villager_sprite.position = start_position
		villager_sprite.scale = Vector2.ONE
		villager_sprite.offset = Vector2(0, -24)
		villager_sprite.modulate = Color(String(definition.get("color", "#FFFFFF")))
		villager_sprite.z_index = clampi(int(start_position.y / 32.0), 0, 100)
		if villager_sprite.sprite_frames != null:
			villager_sprite.play("idle_5")
		add_child(villager_sprite)
		var name_tag := Label.new()
		name_tag.text = String(definition.display)
		name_tag.position = villager_sprite.position + Vector2(-58, -42)
		name_tag.add_theme_font_size_override("font_size", 8)
		name_tag.add_theme_color_override("font_color", Color("#f7e6bd"))
		add_child(name_tag)
		villagers.append({
			"id": String(definition.id),
			"display": String(definition.display),
			"sprite": villager_sprite,
			"name_tag": name_tag,
			"dialogue": String(definition.dialogue),
			"home_position": home_position,
			"work_position": work_position,
			"hangout_position": hangout_position,
			"schedule_target": start_position,
			"work_name": String(definition.get("work_name", "Работа"))
		})

func _find_nearby_villager() -> Dictionary:
	for villager in villagers:
		var villager_sprite: AnimatedSprite2D = villager.sprite
		if player.position.distance_to(villager_sprite.position) < 88.0:
			return villager
	return {}

func _talk_to_villager() -> bool:
	var villager := _find_nearby_villager()
	if villager.is_empty():
		return false
	var npc_id := String(villager.id)
	var friendship := int(relationships.get(npc_id, 0))
	_show_toast("%s: %s Дружба %d/10 · подарок доступен в меню действий" % [
		String(villager.display), String(villager.dialogue), friendship
	])
	return true

func _give_villager_gift() -> void:
	var villager := _find_nearby_villager()
	if villager.is_empty():
		_show_toast("Подойди к жителю деревни, чтобы вручить подарок")
		return
	var npc_id := String(villager.id)
	if int(gifts_today.get(npc_id, -1)) == game_day:
		_show_toast("Сегодня ты уже дарил подарок этому жителю")
		return
	var gift_name := ""
	if fish > 0:
		fish -= 1
		gift_name = "свежую рыбу"
	elif berries > 0:
		berries -= 1
		gift_name = "лесную ягоду"
	else:
		for crop_id in farm.get_crop_ids():
			if int(farm.harvest.get(crop_id, 0)) > 0:
				farm.harvest[crop_id] = int(farm.harvest[crop_id]) - 1
				gift_name = String(farm.CROP_DATA[crop_id].label)
				break
	if gift_name.is_empty():
		_show_toast("Нужен подарок: рыба, ягода или собранный урожай")
		return
	var new_friendship: int = mini(10, int(relationships.get(npc_id, 0)) + 1)
	relationships[npc_id] = new_friendship
	gifts_today[npc_id] = game_day
	var reward_text := ""
	if new_friendship == 3 or new_friendship == 6 or new_friendship == 9:
		coins += 25
		xp += 20
		reward_text = " Бонус доверия: +25 монет и +20 опыта!"
	_show_toast("Подарок принят: %s · дружба %d/10.%s" % [gift_name, new_friendship, reward_text])
	_update_hud()
	_save_game()

func _setup_gamepad_controls() -> void:
	var motion_bindings: Array[Dictionary] = [
		{"action": "move_left", "axis": JOY_AXIS_LEFT_X, "value": -1.0},
		{"action": "move_right", "axis": JOY_AXIS_LEFT_X, "value": 1.0},
		{"action": "move_up", "axis": JOY_AXIS_LEFT_Y, "value": -1.0},
		{"action": "move_down", "axis": JOY_AXIS_LEFT_Y, "value": 1.0}
	]
	for binding in motion_bindings:
		var motion := InputEventJoypadMotion.new()
		motion.axis = int(binding.axis)
		motion.axis_value = float(binding.value)
		InputMap.action_add_event(String(binding.action), motion)
	var button_bindings: Array[Dictionary] = [
		{"action": "interact", "button": JOY_BUTTON_A},
		{"action": "attack", "button": JOY_BUTTON_X},
		{"action": "dodge", "button": JOY_BUTTON_B}
	]
	for binding in button_bindings:
		var button := InputEventJoypadButton.new()
		button.button_index = int(binding.button)
		InputMap.action_add_event(String(binding.action), button)

func _refresh_inventory_dialog() -> void:
	if not is_instance_valid(inventory_dialog):
		return
	var harvest_text := PackedStringArray()
	var seed_text := PackedStringArray()
	for crop_id in farm.get_crop_ids():
		var crop_label := String(farm.CROP_DATA[crop_id].label)
		harvest_text.append("%s %d" % [crop_label, int(farm.harvest.get(crop_id, 0))])
		seed_text.append("%s %d" % [crop_label, farm.get_seed_count(crop_id)])
	inventory_dialog.dialog_text = "РЮКЗАК КОРОЛЕВСТВА\n\nРЕСУРСЫ\nДерево: %d\nКамень: %d\nЯгоды и травы: %d\nРыба: %d\nРагу: %d\nМонеты: %d\n\nФЕРМА\nСемена: %s\nСобранный урожай: %s\n\nСНАРЯЖЕНИЕ\nМеч: уровень %d\nЗдоровье: %d/%d\nВыносливость: %d/%d\nОпыт: %d" % [
		wood, stone, berries, fish, meals, coins, " · ".join(seed_text), " · ".join(harvest_text),
		weapon_level, player.health, player.MAX_HEALTH, roundi(player.stamina),
		player.MAX_STAMINA, xp
	]

func _refresh_journal_dialog() -> void:
	if not is_instance_valid(journal_dialog):
		return
	var seasons := ["Весна", "Лето", "Осень", "Зима"]
	var season_index := int((game_day - 1) / 28) % seasons.size()
	var season_day := ((game_day - 1) % 28) + 1
	var story_text := "Поговори с Марсом у деревни" if story_stage == 0 else ("Собери 10 дерева и 5 камня" if story_stage == 1 else ("Найди Лесного стража в древних руинах" if story_stage == 2 else "Лес спасён — королевство развивается"))
	var hunt_status := "Выполнено" if hunt_claimed else "%d/5 поверженных врагов" % kills
	var gather_status := "Выполнено" if gather_claimed else "%d/10 дерева · %d/5 камня" % [wood_gathered_total, stone_gathered_total]
	var rare_status := "Выполнено" if rare_quest_claimed else "%d/3 кристаллов · %d/5 трав" % [crystals_gathered_total, herbs_gathered_total]
	var harvest_status := "Выполнено" if harvest_quest_claimed else "%d/5 собранных культур" % farm.harvested_total
	var friendship_text := "Мира %d/10 · Бруно %d/10 · Луна %d/10 · Элли %d/10" % [
		int(relationships.get("Mira", 0)), int(relationships.get("Bruno", 0)), int(relationships.get("Luna", 0)), int(relationships.get("Ellie", 0))
	]
	journal_dialog.dialog_text = "ЖУРНАЛ ПУТЕШЕСТВЕННИКА\n\nКАЛЕНДАРЬ\n%s, день %d из 28\nОбщий день: %d\n\nГЛАВНАЯ ИСТОРИЯ\n%s\n\nЗАДАНИЯ\nОхота: %s\nЛесные припасы: %s\nРедкие находки: %s\nПервый урожай: %s\n\nОТНОШЕНИЯ\n%s\nПоговори с жителями и дари им по одному подарку в день через меню действий.\n\nИССЛЕДОВАНИЕ\nЛесная деревня · Морозная роща · Пепельные топи · Древние руины" % [
		seasons[season_index], season_day, game_day, story_text, hunt_status, gather_status, rare_status, harvest_status, friendship_text
	]

func _open_inventory() -> void:
	_refresh_inventory_dialog()
	inventory_dialog.popup_centered()

func _open_journal() -> void:
	_refresh_journal_dialog()
	journal_dialog.popup_centered()

func _setup_audio() -> void:
	sfx_player = AudioStreamPlayer.new()
	sfx_player.volume_db = -9.0
	add_child(sfx_player)
	impact_player = AudioStreamPlayer.new()
	impact_player.volume_db = -7.0
	add_child(impact_player)
func _play_sfx(file_name: String, impact: bool = false) -> void:
	if not sound_enabled:
		return
	var stream := load("res://assets/audio/kenney/" + file_name) as AudioStream
	if stream == null:
		return
	var channel := impact_player if impact else sfx_player
	channel.stream = stream
	channel.play()
func _update_footsteps(delta: float) -> void:
	if player.velocity.length() < 12.0:
		footstep_timer = 0.0
		return
	footstep_timer -= delta
	if footstep_timer <= 0.0:
		footstep_timer = 0.34
		if not sfx_player.playing:
			_play_sfx("footstep_grass_00%d.ogg" % randi_range(0, 1))
func _create_trader() -> void:
	trader = AnimatedSprite2D.new()
	trader.name = "TraderMars"
	trader.sprite_frames = player.hero_sprite.sprite_frames if player.hero_sprite != null else null
	trader.position = Vector2(920, 900)
	trader.scale = Vector2.ONE
	trader.offset = Vector2(0, -24)
	trader.modulate = Color("#e8bf83")
	trader.z_index = clampi(int(trader.position.y / 32.0), 0, 100)
	if trader.sprite_frames != null:
		trader.play("idle")
	add_child(trader)
	trader_name_tag = Label.new()
	trader_name_tag.text = "МАРС · ТОРГОВЕЦ"
	trader_name_tag.position = trader.position + Vector2(-50, -42)
	trader_name_tag.add_theme_font_size_override("font_size", 10)
	trader_name_tag.add_theme_color_override("font_color", Color("#ffe4a3"))
	add_child(trader_name_tag)
func _build_pause_menu(layer: CanvasLayer) -> void:
	pause_panel = PanelContainer.new()
	pause_panel.name = "PauseMenu"
	pause_panel.anchor_left = 0.5
	pause_panel.anchor_right = 0.5
	pause_panel.anchor_top = 0.5
	pause_panel.anchor_bottom = 0.5
	pause_panel.offset_left = -148
	pause_panel.offset_right = 148
	pause_panel.offset_top = -158
	pause_panel.offset_bottom = 158
	pause_panel.theme = ui_theme
	pause_panel.add_theme_stylebox_override("panel", _panel_style())
	pause_panel.visible = false
	layer.add_child(pause_panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 4)
	pause_panel.add_child(stack)
	var title := Label.new()
	title.text = "ПАУЗА"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("#f3d69a"))
	title.add_theme_font_size_override("font_size", 14)
	stack.add_child(title)
	var resume := Button.new()
	resume.text = "ПРОДОЛЖИТЬ"
	resume.custom_minimum_size = Vector2(260, 25)
	resume.pressed.connect(_toggle_pause)
	stack.add_child(resume)
	var save_button := Button.new()
	save_button.text = "СОХРАНИТЬ ИГРУ"
	save_button.custom_minimum_size = Vector2(260, 25)
	save_button.pressed.connect(_open_save_menu)
	stack.add_child(save_button)
	sound_button = Button.new()
	sound_button.text = "ЗВУК: ВКЛ"
	sound_button.custom_minimum_size = Vector2(260, 25)
	sound_button.pressed.connect(_toggle_sound)
	stack.add_child(sound_button)
	var load_button := Button.new()
	load_button.text = "ЗАГРУЗИТЬ СЛОТ"
	load_button.custom_minimum_size = Vector2(260, 24)
	load_button.pressed.connect(_open_load_menu)
	stack.add_child(load_button)
	var exit_button := Button.new()
	exit_button.text = "ВЫЙТИ ИЗ ИГРЫ"
	exit_button.custom_minimum_size = Vector2(260, 25)
	exit_button.pressed.connect(_exit_game)
	stack.add_child(exit_button)
func _toggle_pause() -> void:
	var should_pause := not get_tree().paused
	pause_panel.visible = should_pause
	if virtual_controls != null:
		virtual_controls.visible = not should_pause
	get_tree().paused = should_pause
func _toggle_sound() -> void:
	sound_enabled = not sound_enabled
	sound_button.text = "ЗВУК: ВКЛ" if sound_enabled else "ЗВУК: ВЫКЛ"
	_save_game()
func _save_from_pause() -> void:
	_save_game()
	_show_toast("Игра сохранена")
	_toggle_pause()
func _exit_game() -> void:
	get_tree().paused = false
	get_tree().quit()
func _panel_style() -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = load("res://assets/ui/panel_9slice.svg") as Texture2D
	style.texture_margin_left = 8.0
	style.texture_margin_top = 8.0
	style.texture_margin_right = 8.0
	style.texture_margin_bottom = 8.0
	style.content_margin_left = 10.0
	style.content_margin_top = 8.0
	style.content_margin_right = 10.0
	style.content_margin_bottom = 8.0
	return style

func _button_style(color: Color) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = load("res://assets/ui/button_9slice.svg") as Texture2D
	style.modulate_color = color
	style.texture_margin_left = 8.0
	style.texture_margin_top = 8.0
	style.texture_margin_right = 8.0
	style.texture_margin_bottom = 8.0
	return style

func _process(delta: float) -> void:
	toast_time = maxf(0.0, toast_time - delta)
	if toast_time == 0.0:
		toast_label.text = ""
	enemy_hit_cooldown = maxf(0.0, enemy_hit_cooldown - delta)
	game_minutes += delta * 2.0
	while game_minutes >= 1440.0:
		game_minutes -= 1440.0
		game_day += 1
		_roll_weather()
		var matured: int = farm.advance_day(weather_type == "rainy")
		if matured > 0:
			_show_toast("Новый день! Созрело культур: %d" % matured)
	if Input.is_action_just_pressed("interact"):
		player.gather()
	if not player.in_interior:
		if Input.is_action_just_pressed("attack"):
			player.do_attack()
		_update_enemies(delta)
		_update_villager_schedules(delta)
		_update_footsteps(delta)
	_update_fishing(delta)
	_update_clock()
	_update_context_prompt()
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		player.face_towards(get_global_mouse_position())
		if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
			return
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_START:
			_toggle_pause()
			return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_ESCAPE:
			_toggle_pause()
		KEY_1:
			_select_seed_by_index(0)
		KEY_2:
			_select_seed_by_index(1)
		KEY_3:
			_select_seed_by_index(2)
		KEY_4:
			_select_seed_by_index(3)
		KEY_5:
			_select_seed_by_index(4)
		KEY_6:
			_select_seed_by_index(5)
		KEY_7:
			_select_seed_by_index(6)
		KEY_8:
			_select_seed_by_index(7)
		KEY_I:
			_open_inventory()
		KEY_J:
			_open_journal()
		KEY_M:
			_toggle_map()
		KEY_F11:
			_toggle_fullscreen()
		KEY_F3:
			world.set_collision_debug(not world.show_collision_debug)
			_show_toast("Отладка коллизий: ВКЛ" if world.show_collision_debug else "Отладка коллизий: ВЫКЛ")

func _toggle_map() -> void:
	if is_instance_valid(mini_map):
		mini_map.visible = not mini_map.visible

func _get_nearest_resource_index(max_distance: float = RESOURCE_INTERACTION_RANGE) -> int:
	var target_index := -1
	var best_distance := max_distance
	for i in range(world.resources.size()):
		var node: Dictionary = world.resources[i]
		if not bool(node.get("alive", true)):
			continue
		var distance: float = player.position.distance_to(node.position)
		if distance <= best_distance:
			best_distance = distance
			target_index = i
	return target_index

func _is_at_lake_shore() -> bool:
	# A deliberately small authored fishing spot, rather than a huge circle
	# that steals E from nearby harvest nodes and NPCs.
	return not player.in_dungeon and Rect2(850, 760, 280, 250).has_point(player.position)

func _resource_stamina_cost(kind: String) -> float:
	match kind:
		"tree":
			return 5.0
		"rock", "crystal":
			return 6.0
		"berry", "herb":
			return 3.0
	return 4.0

func _get_nearest_exterior_door(max_distance: float = 68.0) -> Dictionary:
	if player.in_interior or player.in_dungeon:
		return {}
	var nearest: Dictionary = {}
	var best_distance := max_distance
	for door in world.exterior_doors:
		var raw_position: Variant = door.get("position", [])
		if not raw_position is Array or raw_position.size() < 2:
			continue
		var door_position := Vector2(float(raw_position[0]), float(raw_position[1]))
		var distance := player.position.distance_to(door_position)
		if distance <= best_distance:
			best_distance = distance
			nearest = door
	return nearest

func _set_exterior_visuals_enabled(enabled: bool) -> void:
	world.set_exterior_enabled(enabled)
	farm.visible = enabled
	if is_instance_valid(trader):
		trader.visible = enabled
	if is_instance_valid(trader_name_tag):
		trader_name_tag.visible = enabled
	for villager in villagers:
		var actor := villager.get("sprite") as CanvasItem
		var name_tag := villager.get("name_tag") as CanvasItem
		if is_instance_valid(actor):
			actor.visible = enabled
		if is_instance_valid(name_tag):
			name_tag.visible = enabled
	if is_instance_valid(weather_overlay):
		weather_overlay.visible = enabled
	if is_instance_valid(mini_map):
		mini_map.visible = enabled and interior_map_was_visible

func _enter_interior(door: Dictionary) -> void:
	if player.in_interior:
		return
	var room_id := String(door.get("id", ""))
	var room_data: Dictionary = {}
	var room_values: Variant = interior_catalog.get("rooms", [])
	if room_values is Array:
		for value in room_values:
			if value is Dictionary and String(value.get("id", "")) == room_id:
				room_data = value.duplicate(true)
				break
	if room_data.is_empty():
		_show_toast("Интерьер этого здания ещё не открыт")
		return
	var raw_door_position: Variant = door.get("position", [])
	var raw_return_offset: Variant = door.get("return_offset", [0, 40])
	if not raw_door_position is Array or raw_door_position.size() < 2:
		_show_toast("У двери нет корректной точки входа")
		return
	var door_position := Vector2(float(raw_door_position[0]), float(raw_door_position[1]))
	var return_offset := Vector2.ZERO
	if raw_return_offset is Array and raw_return_offset.size() >= 2:
		return_offset = Vector2(float(raw_return_offset[0]), float(raw_return_offset[1]))
	interior_return_position = door_position + return_offset
	interior_map_was_visible = mini_map.visible if is_instance_valid(mini_map) else true
	_set_exterior_visuals_enabled(false)
	interior_room = InteriorRoomScript.new()
	interior_room.configure(room_data)
	interior_room.z_index = -10
	add_child(interior_room)
	player.in_dungeon = false
	player.in_interior = true
	player.position = interior_room.spawn_position
	player.velocity = Vector2.ZERO
	if is_instance_valid(player.camera):
		player.camera.reset_smoothing()
	_show_toast("Ты вошёл: %s" % String(room_data.get("title", room_id)))
	_update_context_prompt()
	_save_game()

func _exit_interior() -> void:
	if not player.in_interior:
		return
	if is_instance_valid(interior_room):
		interior_room.queue_free()
	interior_room = null
	player.in_interior = false
	player.position = interior_return_position
	player.velocity = Vector2.ZERO
	_set_exterior_visuals_enabled(true)
	if is_instance_valid(player.camera):
		player.camera.reset_smoothing()
	_show_toast("Ты вышел из здания")
	_update_context_prompt()
	_save_game()

func _update_context_prompt() -> void:
	if not is_instance_valid(interaction_prompt) or not is_instance_valid(player):
		return
	if player.in_interior:
		if is_instance_valid(interior_room) and player.position.distance_to(interior_room.exit_position) < 58.0:
			interaction_prompt.text = "E / ПКМ  —  ВЫЙТИ ИЗ ЗДАНИЯ"
		else:
			interaction_prompt.text = "ПОДОЙДИ К ВХОДНОЙ ДВЕРИ, ЧТОБЫ ВЫЙТИ"
		interaction_prompt.visible = true
		return
	world.highlighted_resource_index = -1
	var prompt := ""
	var door := _get_nearest_exterior_door()
	if not door.is_empty():
		prompt = "E / ПКМ  —  ВОЙТИ: " + String(door.get("label", "ДОМ")).to_upper()
	else:
		var portal_position: Vector2 = world.DUNGEON_PORTAL if player.in_dungeon else world.FOREST_PORTAL
		if player.position.distance_to(portal_position) < 112.0:
			prompt = "E / ПКМ  —  " + ("ВЕРНУТЬСЯ В ЛЕС" if player.in_dungeon else "ВОЙТИ В ШАХТУ")
		elif player.in_dungeon and player.dungeon_floor == 1 and player.position.distance_to(world.MINE_FLOOR_2_ENTRANCE) < 80.0:
			prompt = "E / ПКМ  —  СПУСТИТЬСЯ НА 2-Й ЭТАЖ"
		elif player.in_dungeon and player.dungeon_floor == 2 and player.position.distance_to(world.MINE_FLOOR_1_RETURN) < 80.0:
			prompt = "E / ПКМ  —  ВЕРНУТЬСЯ НА 1-Й ЭТАЖ"
		elif player.in_dungeon and player.dungeon_floor == 2 and player.position.distance_to(world.MINE_TREASURE_CHEST) < 72.0 and not world.loot_chest_opened:
			prompt = "E / ПКМ  —  ОТКРЫТЬ СОКРОВИЩНИЦУ"
		elif fishing_state == "bite":
			prompt = "E / ПКМ  —  ВЫТАЩИТЬ РЫБУ"
		elif fishing_state == "waiting":
			prompt = "ЖДИ ПОКЛЁВКУ  ·  ДВИГАТЬСЯ НЕЛЬЗЯ"
		elif fishing_state == "idle" and _is_at_lake_shore():
			prompt = "E / ПКМ  —  ЗАБРОСИТЬ УДОЧКУ"
		elif not _find_nearby_villager().is_empty():
			prompt = "E / ПКМ  —  ДЕЙСТВИЯ С ЖИТЕЛЕМ"
		elif trader != null and player.position.distance_to(trader.position) < 92.0:
			prompt = "E / ПКМ  —  ТОРГОВЛЯ И ЗАДАНИЯ"
		else:
			for plot in farm.plots:
				if player.position.distance_to(plot.position) < 46.0:
					prompt = "E / ПКМ  —  ГРЯДКА: ВСКОПАТЬ · ПОСАДИТЬ · ПОЛИТЬ · СОБРАТЬ"
					break
			if prompt.is_empty():
				for structure in world.structures:
					if structure.kind == "campfire" and player.position.distance_to(structure.position) < 94.0:
						prompt = "E / ПКМ  —  ДЕЙСТВИЯ У КОСТРА"
						break
			if prompt.is_empty():
				var target_index := _get_nearest_resource_index()
				world.highlighted_resource_index = target_index
				if target_index >= 0:
					var resource: Dictionary = world.resources[target_index]
					var labels := {"tree": "ДЕРЕВО", "rock": "КАМЕНЬ", "berry": "ЯГОДЫ", "herb": "ТРАВУ", "crystal": "КРИСТАЛЛ"}
					var kind := String(resource.kind)
					prompt = "E / ПКМ  —  СОБРАТЬ %s  ·  %d ЭНЕРГИИ" % [
						String(labels.get(kind, "РЕСУРС")),
						int(_resource_stamina_cost(kind))
					]
	interaction_prompt.text = prompt
	interaction_prompt.visible = not prompt.is_empty()

func _update_clock() -> void:
	if not is_instance_valid(clock_label):
		return
	var total_minutes := int(game_minutes)
	var hour := int(total_minutes / 60) % 24
	var minute := total_minutes % 60
	var sun := "☀" if hour >= 6 and hour < 19 else "☾"
	var seasons := ["Весна", "Лето", "Осень", "Зима"]
	var season_index := int((game_day - 1) / 28) % seasons.size()
	var season_day := ((game_day - 1) % 28) + 1
	var weather_name := String(_get_weather_definition().get("name", "Ясно"))
	var floor_suffix := " · Шахта %d/2" % player.dungeon_floor if player.in_dungeon else ""
	clock_label.text = "%s %s · День %d · %02d:%02d · %s%s" % [sun, seasons[season_index], season_day, hour, minute, weather_name, floor_suffix]
	var tint := Color("#d5dfe7") if weather_type == "rainy" else Color.WHITE
	if hour >= 20 or hour < 5:
		tint = tint * Color("#8794c4")
	elif hour >= 18:
		tint = tint * Color("#e9b18a")
	world.modulate = tint
	if is_instance_valid(interior_room):
		interior_room.modulate = tint
func _on_attack() -> void:
	_play_sfx("knifeSlice.ogg")
	var target_index := -1
	var best_distance := 76.0
	for i in range(world.enemies.size()):
		var enemy: Dictionary = world.enemies[i]
		if not enemy.alive:
			continue
		var offset: Vector2 = enemy.position - player.position
		var distance := offset.length()
		if distance < best_distance and (distance == 0.0 or player.facing.dot(offset.normalized()) > 0.05):
			target_index = i
			best_distance = distance
	if target_index >= 0:
		var enemy: Dictionary = world.enemies[target_index]
		enemy.hit_flash = 0.18
		enemy.hp -= 28 + (weapon_level - 1) * 8
		_play_sfx("impactPunch_medium_000.ogg", true)
		if enemy.hp <= 0:
			enemy.alive = false
			enemy.respawn = 24.0
			kills += 1
			var xp_reward := 100 if enemy.kind == "boss" else 18
			var coin_reward := 25 if enemy.kind == "boss" else (4 if enemy.kind == "slime" else 7)
			if enemy.kind == "boss":
				boss_defeated = true
			xp += xp_reward
			coins += coin_reward
			_show_toast("Лесной страж повержен! +100 опыта" if enemy.kind == "boss" else "Победа! +18 опыта и монеты")
		else:
			_show_toast("Попадание!")
		world.queue_redraw()
		_save_game()
	else:
		_show_toast("Удар в воздух")
	_update_hud()
func _on_gather_requested() -> void:
	if player.in_interior:
		if is_instance_valid(interior_room) and player.position.distance_to(interior_room.exit_position) < 58.0:
			_exit_interior()
		else:
			_show_toast("Подойди к входной двери, чтобы выйти")
		return
	var nearest_door := _get_nearest_exterior_door()
	if not nearest_door.is_empty():
		_enter_interior(nearest_door)
		return
	if fishing_state == "bite":
		fishing_state = "idle"
		fish += 1
		xp += 12
		_play_sfx("handleCoins.ogg")
		_show_toast("Поймана рыба! +1 рыба · +12 опыта")
		_update_hud()
		_save_game()
		return
	if fishing_state == "waiting":
		_show_toast("Леска натянута. Подожди поклёвку!")
		return
	if player.in_dungeon and player.dungeon_floor == 1 and player.position.distance_to(world.MINE_FLOOR_2_ENTRANCE) < 80.0:
		player.dungeon_floor = 2
		player.position = world.MINE_FLOOR_1_RETURN + Vector2(32, 0)
		_show_toast("Второй этаж шахты. В глубине охраняют древнюю руду!")
		_save_game()
		return
	if player.in_dungeon and player.dungeon_floor == 2 and player.position.distance_to(world.MINE_FLOOR_1_RETURN) < 80.0:
		player.dungeon_floor = 1
		player.position = world.MINE_FLOOR_2_ENTRANCE - Vector2(60, 0)
		_show_toast("Ты вернулся на первый этаж шахты")
		_save_game()
		return
	var portal_position: Vector2 = world.FOREST_PORTAL if not player.in_dungeon else world.DUNGEON_PORTAL
	if player.position.distance_to(portal_position) < 110.0:
		if not player.in_dungeon:
			player.in_dungeon = true
			player.dungeon_floor = 1
			player.position = world.DUNGEON_PORTAL + Vector2(90, 0)
			_show_toast("Ты вошёл в шахту. Найди путь глубже!")
		else:
			player.in_dungeon = false
			player.dungeon_floor = 1
			player.position = world.FOREST_PORTAL + Vector2(-70, 0)
			_show_toast("Ты вернулся в лесную деревню")
		_save_game()
		return
	if player.in_dungeon and player.dungeon_floor == 2 and not world.loot_chest_opened and player.position.distance_to(world.MINE_TREASURE_CHEST) < 72.0:
		world.loot_chest_opened = true
		coins += 25
		crystals_gathered_total += 1
		xp += 40
		world.queue_redraw()
		_show_toast("Сундук шахты: +25 монет · редкий кристалл · +40 опыта")
		_update_hud()
		_save_game()
		return
	var farm_message: String = farm.interact_at(player.position)
	if not farm_message.is_empty():
		_show_toast(farm_message)
		_update_hud()
		_save_game()
		return
	for structure in world.structures:
		if structure.kind == "campfire" and player.position.distance_to(structure.position) < 72.0:
			_open_context_menu("campfire")
			return
	if trader != null and player.position.distance_to(trader.position) < 76.0:
		if story_stage == 0:
			story_stage = 1
			_show_toast("Марс: лесу грозит беда. Собери 10 дерева и 5 камня!")
			_update_hud()
			_save_game()
			return
		if story_stage == 1:
			if wood_gathered_total >= 10 and stone_gathered_total >= 5:
				story_stage = 2
				_show_toast("Марс: отлично! Найди Лесного стража в древних руинах.")
			else:
				_show_toast("Марс: нужно ещё дерево и камень. Не сдавайся!")
			_update_hud()
			_save_game()
			return
		if story_stage == 2 and boss_defeated:
			story_stage = 3
			_show_toast("Марс: ты спас лес! Теперь это королевство котов.")
			_update_hud()
			_save_game()
			return
		_open_context_menu("trader")
		return
	if not _find_nearby_villager().is_empty():
		_open_context_menu("villager")
		return
	if _is_at_lake_shore():
		_start_fishing()
		return
	var target_index := _get_nearest_resource_index()
	if target_index < 0:
		_show_toast("Рядом нет ресурсов — подойди к дереву, камню или кусту")
		return
	var node: Dictionary = world.resources[target_index]
	var kind := String(node.kind)
	var stamina_cost := _resource_stamina_cost(kind)
	if not player.spend_stamina(stamina_cost):
		_show_toast("Не хватает выносливости: нужно %d" % int(stamina_cost))
		return
	node.amount = int(node.amount) - 1
	node.hit_flash = 0.24
	world.highlighted_resource_index = target_index
	match kind:
		"tree":
			wood += 1
			wood_gathered_total += 1
			_play_sfx("chop.ogg")
			_show_toast("Древесина +1  ·  ударов осталось: %d" % int(node.amount))
		"rock":
			stone += 1
			stone_gathered_total += 1
			_play_sfx("metalClick.ogg")
			_show_toast("Камень +1  ·  ударов осталось: %d" % int(node.amount))
		"berry":
			berries += 1
			_play_sfx("handleCoins.ogg")
			_show_toast("Ягоды +1  ·  осталось собрать: %d" % int(node.amount))
		"herb":
			berries += 1
			herbs_gathered_total += 1
			xp += 3
			_play_sfx("handleCoins.ogg")
			_show_toast("Целебная трава +1  ·  +3 опыта")
		"crystal":
			crystals_gathered_total += 1
			coins += 6
			xp += 8
			_play_sfx("metalClick.ogg")
			_show_toast("Кристалл +1  ·  +6 монет и 8 опыта")
	if int(node.amount) <= 0:
		node.alive = false
		node.respawn = 90.0
	world.queue_redraw()
	_update_hud()
	_save_game()
func eat_berry() -> void:
	if berries <= 0:
		_show_toast("У тебя нет ягод")
		return
	if player.health >= player.MAX_HEALTH:
		_show_toast("Здоровье уже полное")
		return
	berries -= 1
	_play_sfx("handleCoins.ogg")
	player.heal(25)
	_show_toast("Съедена ягода: +25 здоровья")
	_update_hud()
	_save_game()
func build_campfire() -> void:
	if wood < 5 or stone < 3:
		_show_toast("Для костра нужно 5 дерева и 3 камня")
		return
	wood -= 5
	stone -= 3
	_play_sfx("chop.ogg")
	world.structures.append({"kind": "campfire", "position": player.position - player.facing * 48.0})
	world.queue_redraw()
	_show_toast("Костёр построен! Подойди к нему и нажми E")
	_update_hud()
	_save_game()
func upgrade_weapon() -> void:
	if weapon_level >= 3:
		_show_toast("Меч уже улучшен до максимума")
		return
	if wood < 8 or stone < 6:
		_show_toast("Улучшение требует 8 дерева и 6 камня")
		return
	wood -= 8
	stone -= 6
	_play_sfx("metalClick.ogg")
	weapon_level += 1
	_show_toast("Меч улучшен до уровня %d" % weapon_level)
	_update_hud()
	_save_game()
func _start_fishing() -> void:
	if player.in_dungeon:
		_show_toast("В подземелье ловить рыбу нельзя")
		return
	if fishing_state != "idle":
		fishing_state = "idle"
		fishing_timer = 0.0
		_show_toast("Рыбалка отменена")
		return
	if player.position.distance_to(LAKE_FISHING_CENTER) > LAKE_FISHING_RADIUS:
		_show_toast("Для рыбалки подойди к берегу большого озера")
		return
	fishing_state = "waiting"
	fishing_timer = randf_range(3.0, 6.0)
	_show_toast("Заброшена леска... жди поклёвку и нажми E")
	_update_hud()

func _update_fishing(delta: float) -> void:
	if fishing_state == "idle":
		return
	if player.velocity.length() > 12.0:
		fishing_state = "idle"
		fishing_timer = 0.0
		_show_toast("Ты отошёл от берега — рыбалка отменена")
		_update_hud()
		return
	if fishing_state == "waiting":
		fishing_timer = maxf(0.0, fishing_timer - delta)
		if fishing_timer <= 0.0:
			fishing_state = "bite"
			_show_toast("КЛЁВ! Нажми E, чтобы вытащить рыбу")
			_update_hud()

func _cook_meal() -> void:
	for structure in world.structures:
		if structure.kind == "campfire" and player.position.distance_to(structure.position) < 92.0:
			if fish <= 0 or berries <= 0:
				_show_toast("Для рыбного рагу нужны 1 рыба и 1 ягода")
				return
			fish -= 1
			berries -= 1
			meals += 1
			_play_sfx("chop.ogg")
			_show_toast("Приготовлено рыбное рагу! Съесть можно в меню костра")
			_update_hud()
			_save_game()
			return
	_show_toast("Готовить можно у построенного костра")

func _eat_meal() -> void:
	if meals <= 0:
		_show_toast("В сумке нет готовых блюд")
		return
	meals -= 1
	player.heal(45)
	player.stamina = minf(player.MAX_STAMINA, player.stamina + 45.0)
	player.stamina_changed.emit(player.stamina)
	_show_toast("Рыбное рагу восстановило здоровье и выносливость")
	_update_hud()
	_save_game()

func _select_seed(seed_id: String) -> void:
	farm.select_seed(seed_id)
	_show_toast("Выбраны семена: %s" % farm.get_selected_seed_name())
	_update_hud()

func _select_seed_by_index(index: int) -> void:
	var crop_ids: Array[String] = farm.get_crop_ids()
	if index >= 0 and index < crop_ids.size():
		_select_seed(crop_ids[index])



func _buy_selected_seed() -> void:
	if trader == null or player.position.distance_to(trader.position) > 120.0:
		_show_toast("Покупать семена можно у Марса в деревне")
		return
	var price: int = farm.get_seed_price(farm.selected_seed)
	if coins < price:
		_show_toast("Не хватает монет: нужно %d" % price)
		return
	coins -= price
	farm.add_seed(farm.selected_seed)
	_play_sfx("handleCoins.ogg")
	_show_toast("Куплены семена: %s" % farm.get_selected_seed_name())
	_update_hud()
	_save_game()

func _sell_crops() -> void:
	if trader == null or player.position.distance_to(trader.position) > 120.0:
		_show_toast("Продать урожай можно у Марса в деревне")
		return
	var income: int = farm.sell_all()
	if income <= 0:
		_show_toast("Пока нечего продавать")
		return
	coins += income
	_play_sfx("handleCoins.ogg")
	_show_toast("Урожай продан: +%d монет" % income)
	_update_hud()
	_save_game()

func _sleep_at_campfire() -> void:
	for structure in world.structures:
		if structure.kind == "campfire" and player.position.distance_to(structure.position) < 92.0:
			game_day += 1
			game_minutes = 8.0 * 60.0
			_roll_weather()
			var matured: int = farm.advance_day(weather_type == "rainy")
			player.heal(player.MAX_HEALTH)
			player.stamina = player.MAX_STAMINA
			player.stamina_changed.emit(player.stamina)
			_show_toast("Доброе утро! Новый день. Созрело культур: %d" % matured)
			_update_hud()
			_save_game()
			return
	_show_toast("Чтобы лечь спать, построй костёр и подойди к нему")

func _toggle_fullscreen() -> void:
	var current_mode := DisplayServer.window_get_mode()
	var target_mode := DisplayServer.WINDOW_MODE_WINDOWED if current_mode == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(target_mode)

func _claim_quests() -> void:
	var reward_count := 0
	var coins_awarded := 0
	var xp_awarded := 0
	for quest in quest_catalog:
		var quest_id := String(quest.get("id", ""))
		if quest_id.is_empty() or _is_side_quest_claimed(quest_id):
			continue
		var requirements: Variant = quest.get("requirements", {})
		if not requirements is Dictionary:
			continue
		var completed := true
		for progress_id in requirements.keys():
			if _get_quest_progress_value(String(progress_id)) < int(requirements[progress_id]):
				completed = false
				break
		if not completed:
			continue
		_set_side_quest_claimed(quest_id)
		var reward: Dictionary = quest.get("reward", {})
		var coin_reward := int(reward.get("coins", 0))
		var xp_reward := int(reward.get("xp", 0))
		coins += coin_reward
		xp += xp_reward
		coins_awarded += coin_reward
		xp_awarded += xp_reward
		reward_count += 1
	if reward_count > 0:
		_show_toast("Выполнено поручений: %d · +%d монет · +%d опыта" % [reward_count, coins_awarded, xp_awarded])
	else:
		_show_toast("Поручения: охота, припасы, редкие находки и урожай")
	_update_hud()
	_save_game()

func _update_enemies(delta: float) -> void:
	for enemy in world.enemies:
		if not enemy.alive:
			continue
		var offset: Vector2 = player.position - enemy.position
		var distance := offset.length()
		if distance < 240.0 and distance > 34.0:
			enemy.position += offset.normalized() * 38.0 * delta
			world.queue_redraw()
		elif distance <= 34.0 and enemy_hit_cooldown <= 0.0:
			if player.invulnerable_timer > 0.0:
				continue
			enemy_hit_cooldown = 1.1
			var damage := 15 if enemy.kind == "boss" else (9 if enemy.kind == "wraith" else 7)
			player.take_damage(damage)
			_show_toast("Лесной страж наносит тяжёлый удар!" if enemy.kind == "boss" else "Враг ранил тебя!")
			if player.health <= 0:
				player.health = 60
				player.health_changed.emit(player.health)
				player.position = world.get_spawn_point()
				coins = maxi(0, coins - 10)
				_show_toast("Ты потерял сознание. -10 монет")
			_save_game()
func _show_toast(message: String) -> void:
	toast_label.text = message
	toast_time = 1.7
func _update_hud(_value = null) -> void:
	if not is_instance_valid(player) or not is_instance_valid(hp_label):
		return
	hp_label.text = "❤ Здоровье: %d / %d" % [player.health, player.MAX_HEALTH]
	stamina_label.text = "⚡ Выносливость: %d / %d" % [roundi(player.stamina), roundi(player.MAX_STAMINA)]
	resource_label.text = "Дерево %d · Камень %d · Ягоды %d\nРыба %d · Рагу %d · 🪙 %d · Меч %d · Слот %d" % [wood, stone, berries, fish, meals, coins, weapon_level, active_save_slot]
	var hunt_status := "✓" if hunt_claimed else "%d/5" % kills
	var wood_status := "✓" if gather_claimed else "%d/10" % wood_gathered_total
	var rare_status := "✓" if rare_quest_claimed else "%d/3 крист. · %d/5 трав" % [crystals_gathered_total, herbs_gathered_total]
	var story_text := "Поговори с Марсом у деревни" if story_stage == 0 else ("Собери дерево %d/10 и камень %d/5" % [wood_gathered_total, stone_gathered_total] if story_stage == 1 else ("Найди Лесного стража в древних руинах" if story_stage == 2 else "Лес спасён! Исследуй королевство"))
	quest_label.text = "СЮЖЕТ: %s\nОхота %s  ·  Древесина %s\nРедкие находки: %s" % [story_text, hunt_status, wood_status, rare_status]
	if is_instance_valid(farm_label):
		farm_label.text = "ФЕРМА · %s: %d семян · урожай %d" % [farm.get_selected_seed_name(), farm.get_seed_count(farm.selected_seed), farm.get_total_harvest()]
func _save_game() -> void:
	var cfg := ConfigFile.new()
	var save_position: Vector2 = interior_return_position if player.in_interior else player.position
	cfg.set_value("player", "position", save_position)
	cfg.set_value("player", "health", player.health)
	cfg.set_value("player", "in_dungeon", player.in_dungeon)
	cfg.set_value("player", "dungeon_floor", player.dungeon_floor)
	cfg.set_value("player", "appearance", character_appearance.duplicate(true))
	cfg.set_value("meta", "schema_version", 1)
	cfg.set_value("inventory", "wood", wood)
	cfg.set_value("inventory", "wood_gathered_total", wood_gathered_total)
	cfg.set_value("inventory", "stone", stone)
	cfg.set_value("inventory", "stone_gathered_total", stone_gathered_total)
	cfg.set_value("inventory", "berries", berries)
	cfg.set_value("inventory", "fish", fish)
	cfg.set_value("inventory", "meals", meals)
	cfg.set_value("progress", "coins", coins)
	cfg.set_value("progress", "kills", kills)
	cfg.set_value("progress", "xp", xp)
	cfg.set_value("progress", "weapon_level", weapon_level)
	cfg.set_value("progress", "hunt_claimed", hunt_claimed)
	cfg.set_value("progress", "gather_claimed", gather_claimed)
	cfg.set_value("progress", "crystals_gathered_total", crystals_gathered_total)
	cfg.set_value("progress", "herbs_gathered_total", herbs_gathered_total)
	cfg.set_value("progress", "rare_quest_claimed", rare_quest_claimed)
	cfg.set_value("progress", "harvest_quest_claimed", harvest_quest_claimed)
	cfg.set_value("progress", "story_stage", story_stage)
	cfg.set_value("progress", "boss_defeated", boss_defeated)
	cfg.set_value("progress", "sound_enabled", sound_enabled)
	cfg.set_value("progress", "game_day", game_day)
	cfg.set_value("progress", "game_minutes", game_minutes)
	cfg.set_value("progress", "weather_type", weather_type)
	cfg.set_value("world", "structures", world.structures)
	cfg.set_value("world", "mine_chest_opened", world.loot_chest_opened)
	cfg.set_value("world", "resources", world.resources)
	cfg.set_value("world", "enemies", world.enemies)
	cfg.set_value("farm", "state", farm.get_save_data())
	cfg.set_value("relationships", "levels", relationships)
	cfg.set_value("relationships", "gifts_today", gifts_today)
	save_manager.save_config(active_save_slot, cfg)
func _load_game() -> void:
	if save_manager == null or not save_manager.slot_has_save(active_save_slot):
		return
	var cfg: ConfigFile = save_manager.load_config(active_save_slot)
	if save_manager.last_error != "" or cfg.get_sections().is_empty():
		_show_toast(save_manager.last_error if save_manager.last_error != "" else "Слот сохранения пуст")
		return
	if player.in_interior:
		if is_instance_valid(interior_room):
			interior_room.queue_free()
		interior_room = null
		player.in_interior = false
		_set_exterior_visuals_enabled(true)
	player.position = cfg.get_value("player", "position", player.position)
	player.health = int(cfg.get_value("player", "health", 100))
	player.in_dungeon = bool(cfg.get_value("player", "in_dungeon", false))
	player.dungeon_floor = clampi(int(cfg.get_value("player", "dungeon_floor", 1)), 1, 2)
	var saved_appearance: Variant = cfg.get_value("player", "appearance", {})
	if saved_appearance is Dictionary:
		for appearance_key in character_appearance.keys():
			if saved_appearance.has(appearance_key):
				character_appearance[appearance_key] = String(saved_appearance[appearance_key])
	wood = int(cfg.get_value("inventory", "wood", 0))
	wood_gathered_total = int(cfg.get_value("inventory", "wood_gathered_total", wood))
	stone = int(cfg.get_value("inventory", "stone", 0))
	stone_gathered_total = int(cfg.get_value("inventory", "stone_gathered_total", stone))
	berries = int(cfg.get_value("inventory", "berries", 0))
	fish = int(cfg.get_value("inventory", "fish", 0))
	meals = int(cfg.get_value("inventory", "meals", 0))
	coins = int(cfg.get_value("progress", "coins", 0))
	kills = int(cfg.get_value("progress", "kills", 0))
	xp = int(cfg.get_value("progress", "xp", 0))
	weapon_level = int(cfg.get_value("progress", "weapon_level", 1))
	hunt_claimed = bool(cfg.get_value("progress", "hunt_claimed", false))
	gather_claimed = bool(cfg.get_value("progress", "gather_claimed", false))
	crystals_gathered_total = int(cfg.get_value("progress", "crystals_gathered_total", 0))
	herbs_gathered_total = int(cfg.get_value("progress", "herbs_gathered_total", 0))
	rare_quest_claimed = bool(cfg.get_value("progress", "rare_quest_claimed", false))
	harvest_quest_claimed = bool(cfg.get_value("progress", "harvest_quest_claimed", false))
	story_stage = int(cfg.get_value("progress", "story_stage", 0))
	boss_defeated = bool(cfg.get_value("progress", "boss_defeated", false))
	sound_enabled = bool(cfg.get_value("progress", "sound_enabled", true))
	if sound_button != null:
		sound_button.text = "ЗВУК: ВКЛ" if sound_enabled else "ЗВУК: ВЫКЛ"
	game_day = int(cfg.get_value("progress", "game_day", 1))
	game_minutes = float(cfg.get_value("progress", "game_minutes", 480.0))
	weather_type = String(cfg.get_value("progress", "weather_type", ""))
	for key in ["structures", "resources", "enemies"]:
		var saved: Array = cfg.get_value("world", key, [])
		var target: Array = world.structures if key == "structures" else (world.resources if key == "resources" else world.enemies)
		target.clear()
		for entry in saved:
			if entry is Dictionary:
				target.append(entry)
	world.ensure_starting_resources()
	world.loot_chest_opened = bool(cfg.get_value("world", "mine_chest_opened", false))
	world.rebuild_structure_collisions()
	var farm_data: Variant = cfg.get_value("farm", "state", {})
	if farm_data is Dictionary:
		farm.load_save_data(farm_data)
	var saved_relationships: Variant = cfg.get_value("relationships", "levels", {})
	if saved_relationships is Dictionary:
		for npc_id in relationships.keys():
			relationships[npc_id] = clampi(int(saved_relationships.get(npc_id, 0)), 0, 10)
	var saved_gifts: Variant = cfg.get_value("relationships", "gifts_today", {})
	if saved_gifts is Dictionary:
		gifts_today = saved_gifts.duplicate(true)
	world.queue_redraw()
	farm.queue_redraw()

extends Control
## Standalone mouse/keyboard Windows UI. Does not own world/player/save lifecycle.
signal close_requested
signal action_performed(action: String, result: Dictionary)
signal weapon_upgrade_requested(uid: int)
const PackState = preload("res://pack/pack_state.gd")
const Catalog = preload("res://pack/pack_catalog.gd")
const ICONS = preload("res://pack/assets/items.png")
const PORTRAIT = preload("res://pack/assets/portrait.png")
const FLOOR = preload("res://pack/assets/workshop_floor.png")
var campaign_damage := 0
var campaign_rank := 1
var trade_allowed := true
var crafting_allowed := true
var restrict_loot := false
var accessible_drops: Array = []
var state: RefCounted
var mode := "bag"
var category := "all"
var selected_uid := 0
var selected_item := ""
var selected_drop := ""
var page := 0
var external_weapon_upgrades := false:
	set(value):
		external_weapon_upgrades = value
		if _built:
			_show_detail()
var context := {"health": 100, "max_health": 100, "stamina": 100, "max_stamina": 100}
var _grid: GridContainer
var _wallet: Label
var _status: Label
var _capacity: Label
var _stats: Label
var _equipment: VBoxContainer
var _detail_title: Label
var _rarity: Label
var _description: Label
var _detail_stats: Label
var _requirements: Label
var _detail_icon: TextureRect
var _primary: Button
var _secondary: Button
var _tertiary: Button
var _sell: Button
var _category: OptionButton
var _heading: Label
var _tabs: Dictionary = {}
var _page_label: Label
var _previous: Button
var _next: Button
var _built := false
var _slots: Array[Button] = []

func bind_state(value: RefCounted) -> void:
	if state != null and state.changed.is_connected(_refresh):
		state.changed.disconnect(_refresh)
	state = value
	state.changed.connect(_refresh)
	if _built:
		_refresh()

func refresh_context(value: Dictionary) -> void:
	for key in context:
		if value.has(key):
			context[key] = int(value[key])
	_refresh()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build()
	_built = true
	if state == null:
		bind_state(PackState.new())
	_refresh()

func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey and event.physical_keycode in [KEY_ESCAPE, KEY_I]:
		close_requested.emit()
		get_viewport().set_input_as_handled()

func _style(fill: String, border: String = "#536c70", width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(fill)
	style.border_color = Color(border)
	style.set_border_width_all(width)
	style.content_margin_left = 8
	style.content_margin_right = 8
	return style

func _panel(rect: Rect2, parent: Node = self) -> Panel:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.add_theme_stylebox_override("panel", _style("#152731f5", "#6a7b70", 2))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	return panel

func _label(text: String, rect: Rect2, font_size: int = 16, color: String = "#e7e4cd", parent: Node = self) -> Label:
	var label := Label.new()
	label.text = text
	label.position = rect.position
	label.size = rect.size
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(color))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _button(text: String, rect: Rect2, callback: Callable, parent: Node = self) -> Button:
	var button := Button.new()
	button.text = text
	button.position = rect.position
	button.custom_minimum_size = rect.size
	button.size = rect.size
	button.add_theme_stylebox_override("normal", _style("#304a50", "#6b827a"))
	button.add_theme_stylebox_override("hover", _style("#415f60", "#e2c888", 2))
	button.add_theme_stylebox_override("pressed", _style("#1e343f", "#e2c888", 2))
	button.add_theme_stylebox_override("focus", _style("#00000000", "#ffe2a1", 2))
	button.add_theme_stylebox_override("disabled", _style("#20333d", "#3b5058"))
	button.add_theme_color_override("font_disabled_color", Color("#708389"))
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _texture(item_id: String) -> AtlasTexture:
	var texture := AtlasTexture.new()
	var item: Dictionary = Catalog.ITEMS[item_id]
	if item.has("farm_icon"):
		texture.atlas = preload("res://farm/assets/crops.png")
		texture.region = Rect2(int(item.farm_icon[0]) * 16, int(item.farm_icon[1]) * 16, 16, 16)
		return texture
	texture.atlas = ICONS
	var index := int(item.icon)
	texture.region = Rect2((index % 10) * 24, (index / 10) * 24, 24, 24)
	return texture

func _image(texture: Texture2D, rect: Rect2, parent: Node = self) -> TextureRect:
	var view := TextureRect.new()
	view.texture = texture
	view.position = rect.position
	view.size = rect.size
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(view)
	return view

func _build() -> void:
	var ui_theme := Theme.new()
	ui_theme.default_font_size = 16
	if ResourceLoader.exists("res://pack/assets/Tiny5-Regular.ttf"):
		ui_theme.default_font = load("res://pack/assets/Tiny5-Regular.ttf")
	theme = ui_theme
	_image(FLOOR, Rect2(0, 0, 960, 540))
	_label("CAT KINGDOM", Rect2(24, 19, 360, 32), 30, "#f1d293")
	_label("СУМКА СТРАННИКА  /  ДЕРЕВЕНСКАЯ МАСТЕРСКАЯ", Rect2(25, 53, 680, 22), 14, "#a8bdb5")
	_wallet = _label("", Rect2(718, 26, 180, 28), 22, "#f3d38d")
	_button("×", Rect2(908, 25, 28, 28), func(): close_requested.emit())
	var tabs := {"bag": "01  РЮКЗАК", "craft": "02  РЕМЕСЛО", "trade": "03  ТОРГОВЛЯ", "loot": "04  ДОБЫЧА"}
	var index := 0
	for key in tabs:
		var tab := _button(tabs[key], Rect2(24 + index * 232, 86, 216, 30), _set_mode.bind(key))
		_tabs[key] = tab
		index += 1
	_panel(Rect2(24, 128, 178, 348))
	_panel(Rect2(216, 128, 364, 348))
	_panel(Rect2(594, 128, 342, 348))
	_label("СНАРЯЖЕНИЕ", Rect2(39, 137, 152, 20), 16, "#e6c88f")
	_image(PORTRAIT, Rect2(77, 159, 72, 80))
	_stats = _label("", Rect2(37, 242, 156, 33), 15, "#b5d6be")
	_equipment = VBoxContainer.new()
	_equipment.position = Vector2(34, 286)
	_equipment.size = Vector2(158, 174)
	_equipment.add_theme_constant_override("separation", 4)
	add_child(_equipment)
	_heading = _label("РЮКЗАК", Rect2(230, 139, 155, 22), 16, "#e6c88f")
	_category = OptionButton.new()
	_category.position = Vector2(405, 137)
	_category.size = Vector2(160, 24)
	_category.add_theme_font_size_override("font_size", 14)
	for key in Catalog.CATEGORIES:
		_category.add_item(Catalog.CATEGORIES[key])
	_category.item_selected.connect(func(value: int): category = Catalog.CATEGORIES.keys()[value]; page = 0; _refresh())
	add_child(_category)
	_grid = GridContainer.new()
	_grid.columns = 6
	_grid.position = Vector2(230, 174)
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	add_child(_grid)
	_capacity = _label("", Rect2(230, 447, 190, 20), 14, "#9bb5b5")
	_previous = _button("‹", Rect2(452, 443, 26, 24), func(): page -= 1; _refresh())
	_page_label = _label("", Rect2(484, 445, 48, 22), 14, "#acc8be")
	_next = _button("›", Rect2(536, 443, 26, 24), func(): page += 1; _refresh())
	_detail_icon = _image(null, Rect2(612, 146, 72, 72))
	_detail_title = _label("", Rect2(696, 146, 224, 48), 22, "#e7e4cd")
	_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rarity = _label("", Rect2(696, 202, 222, 20), 14)
	_description = _label("", Rect2(612, 234, 306, 54), 16, "#bacbc3")
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_stats = _label("", Rect2(612, 293, 306, 25), 18, "#ebd8aa")
	_requirements = _label("", Rect2(612, 325, 306, 55), 14, "#a7beb7")
	_requirements.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_primary = _button("", Rect2(612, 385, 306, 30), _primary_action)
	_secondary = _button("", Rect2(612, 421, 98, 28), _secondary_action)
	_tertiary = _button("", Rect2(820, 421, 98, 28), _tertiary_action)
	_sell = _button("ПРОДАТЬ 1", Rect2(716, 421, 98, 28), func(): _dispatch("sell", {"uid": selected_uid}))
	for button in [_secondary, _tertiary, _sell]:
		button.add_theme_font_size_override("font_size", 14)
	_status = _label("Выберите предмет. Двойной щелчок — надеть или использовать.", Rect2(25, 487, 910, 22), 16, "#d8cfad")
	_label("ЛКМ — выбор  ·  Tab / стрелки / Enter — навигация  ·  I / Esc — закрыть", Rect2(25, 517, 880, 18), 14, "#9eb3af")

func _set_mode(value: String) -> void:
	if (value == "trade" and not trade_allowed) or (value == "craft" and not crafting_allowed):
		_status.text = "Подойди к Марсу в деревне: торговля и кузня доступны рядом с ним."
		return
	mode = value
	page = 0
	selected_item = ""
	selected_drop = ""
	_refresh()

func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _refresh() -> void:
	if not _built or state == null:
		return
	var focus := get_viewport().gui_get_focus_owner()
	var focused_name := str(focus.name) if focus != null else ""
	var data: Dictionary = state.snapshot()
	_wallet.text = "%d  МОНЕТ" % int(data.gold)
	var totals: Dictionary = state.stats()
	_stats.text = "АТК +%d  /  ЗАЩ +%d\nЗдоровье %d/%d" % [int(totals.attack), int(totals.defense), context.health, context.max_health]
	if external_weapon_upgrades:
		_stats.text = "УРОН %d / ЗАЩ +%d\nЗдоровье %d/%d" % [campaign_damage, totals.defense, context.health, context.max_health]
	for key in _tabs:
		_tabs[key].add_theme_color_override("font_color", Color("#ffe1a2" if mode == key else "#a5beb8"))
	_clear(_equipment)
	for slot in Catalog.SLOTS:
		var value: Dictionary = state.entry(int(data.equipped.get(slot, 0)))
		var text: String = Catalog.SLOTS[slot] + "  —"
		if not value.is_empty():
			text = "   " + Catalog.SLOTS[slot] + "  +%d" % int(value.level)
		var button := _button(text, Rect2(0, 0, 156, 30), _select_equipment.bind(slot), _equipment)
		button.add_theme_font_size_override("font_size", 14)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if not value.is_empty():
			_image(_texture(value.item), Rect2(3, 3, 24, 24), button)
			button.text = "      " + Catalog.SLOTS[slot]
			button.tooltip_text = Catalog.ITEMS[value.item].name + " — нажмите, чтобы выбрать"
	_clear(_grid)
	_slots.clear()
	_category.visible = mode != "loot"
	_grid.columns = 6 if mode == "bag" else 2
	var values: Array = []
	match mode:
		"bag":
			_heading.text = "РЮКЗАК"
			for value in data.entries:
				if category == "all" or Catalog.ITEMS[value.item].category == category:
					values.append(value)
		"craft":
			_heading.text = "РЕЦЕПТЫ"
			for key in Catalog.RECIPES:
				if category == "all" or Catalog.ITEMS[key].category == category:
					values.append({"item": key, "count": 1, "uid": 0, "level": 0})
		"trade":
			_heading.text = "ЛАВКА МАРСА" if external_weapon_upgrades else "ЛАВКА ЛИСА"
			for key in Catalog.SHOP:
				if category == "all" or Catalog.ITEMS[key].category == category:
					values.append({"item": key, "count": int(data.shop[key]), "uid": 0, "level": 0})
		"loot":
			_heading.text = "НА ЗЕМЛЕ / СУНДУКИ"
			for key in data.drops:
				if restrict_loot and key not in accessible_drops:
					continue
				values.append({"token": key})
	var per_page := 30 if mode == "bag" else 8
	var pages := maxi(1, ceili(float(values.size()) / per_page))
	page = clampi(page, 0, pages - 1)
	var visible_values := values.slice(page * per_page, (page + 1) * per_page)
	for value in visible_values:
		if mode == "loot":
			_drop_card(value.token, data.drops[value.token])
		else:
			_item_card(value)
	if mode == "bag":
		for unused in range(30 - visible_values.size()):
			var empty := _button("", Rect2(0, 0, 50, 48), func(): pass, _grid)
			empty.disabled = true
			empty.focus_mode = Control.FOCUS_NONE
			if category == "all" and page * per_page + visible_values.size() + unused >= int(data.capacity):
				empty.text = "×"
			else:
				_label("·", Rect2(20, 13, 15, 22), 16, "#40565b", empty)
	if mode == "loot" and values.is_empty():
		_label("Рядом нет добычи.\nПобеждай врагов и открывай сундуки.", Rect2(0, 0, 320, 80), 16, "#9eb6b0", _grid)
	_capacity.text = "%d / %d ячеек" % [data.entries.size(), int(data.capacity)]
	_page_label.text = "%d / %d" % [page + 1, pages]
	_previous.disabled = page <= 0
	_next.disabled = page >= pages - 1
	_show_detail()
	for button in _slots:
		if str(button.name) == focused_name:
			call_deferred("_focus_named", focused_name)

func _focus_named(target: String) -> void:
	if not is_inside_tree():
		return
	for button in _slots:
		if is_instance_valid(button) and button.is_inside_tree() and str(button.name) == target:
			button.grab_focus()
			return

func _item_card(value: Dictionary) -> void:
	var item: Dictionary = Catalog.ITEMS[value.item]
	var bag := mode == "bag"
	var selected: bool = (bag and int(value.uid) == selected_uid) or (not bag and value.item == selected_item)
	var color: String = Catalog.COLORS[int(item.rarity)]
	var button := _button("", Rect2(0, 0, 50 if bag else 164, 48 if bag else 60), _select_item.bind(value), _grid)
	button.name = "Item_%s_%d" % [value.item, int(value.uid)]
	button.tooltip_text = "%s · %s\n%s" % [item.name, Catalog.RARITIES[int(item.rarity)], item.description]
	button.add_theme_stylebox_override("normal", _style("#3d5155" if selected else "#233943", "#ffe3a4" if selected else color, 2 if selected else 1))
	button.gui_input.connect(_item_input.bind(value))
	_image(_texture(value.item), Rect2(4, 2, 40, 40), button)
	var mark := ColorRect.new()
	mark.color = Color(color)
	mark.position = Vector2(3, 44 if bag else 56)
	mark.size = Vector2(44 if bag else 158, 2)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(mark)
	if bag:
		if int(value.count) > 1:
			var label := _label(str(int(value.count)), Rect2(22, 28, 24, 18), 14, "#fff1cb", button)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			label.add_theme_color_override("font_shadow_color", Color("#10232e"))
			label.add_theme_constant_override("shadow_offset_x", 1)
			label.add_theme_constant_override("shadow_offset_y", 1)
		if int(value.level) > 0:
			_label("+%d" % int(value.level), Rect2(3, 1, 26, 18), 14, "#ffde92", button)
		if int(value.uid) in state.snapshot().equipped.values():
			_label("◆", Rect2(34, 1, 14, 16), 10, "#f2d38f", button)
	else:
		var title := _label(item.name, Rect2(48, 4, 110, 33), 14, color, button)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.size = Vector2(110, 33)
		title.clip_text = true
		var text: String = "%d монет · %d шт." % [int(item.price), int(value.count)] if mode == "trade" else ("Можно создать" if state.quote("craft", {"item": value.item}).ok else "Нужны ресурсы")
		_label(text, Rect2(48, 38, 112, 18), 12, "#b1c5bc", button)
	_slots.append(button)

func _drop_card(token: String, drop: Dictionary) -> void:
	var text := "СУМОЧКА ДОБЫЧИ\n%d предм. · %d монет" % [drop.entries.size(), int(drop.gold)]
	var button := _button(text, Rect2(0, 0, 164, 60), func(): selected_drop = token; _show_detail(), _grid)
	button.add_theme_font_size_override("font_size", 13)
	button.tooltip_text = token
	button.name = "Drop_" + token.validate_node_name()

func _select_equipment(slot: String) -> void:
	var data: Dictionary = state.snapshot()
	if data.equipped.has(slot):
		mode = "bag"
		selected_uid = int(data.equipped[slot])
		_refresh()

func _select_item(value: Dictionary) -> void:
	selected_uid = int(value.uid)
	selected_item = value.item
	# Update detail without rebuilding the focused button; Tab/Enter remains usable.
	_show_detail()
	for button in _slots:
		var active := button.name == "Item_%s_%d" % [value.item, int(value.uid)]
		var id := str(button.name).trim_prefix("Item_")
		var split := id.rfind("_")
		var key := id.substr(0, split)
		if Catalog.ITEMS.has(key):
			button.add_theme_stylebox_override("normal", _style("#3d5155" if active else "#233943", "#ffe3a4" if active else Catalog.COLORS[int(Catalog.ITEMS[key].rarity)], 2 if active else 1))

func _item_input(event: InputEvent, value: Dictionary) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.double_click and mode == "bag":
		selected_uid = int(value.uid)
		selected_item = value.item
		_show_detail()
		_primary_action()

func _show_detail() -> void:
	var data: Dictionary = state.snapshot()
	var value: Dictionary = state.entry(selected_uid) if mode == "bag" else {}
	var key: String = value.get("item", "") if mode == "bag" else selected_item
	_primary.visible = false
	_secondary.visible = false
	_tertiary.visible = false
	_sell.visible = false
	if mode == "loot":
		_show_drop_detail(data)
		return
	if not Catalog.ITEMS.has(key):
		_detail_icon.texture = null
		_detail_title.text = "ВЫБЕРИТЕ ПРЕДМЕТ"
		_rarity.text = ""
		_description.text = "Здесь появятся свойства, материалы и доступные действия."
		_detail_stats.text = ""
		_requirements.text = "Рамка и подпись показывают редкость.\nСнаряжение занимает место и после надевания."
		return
	var item: Dictionary = Catalog.ITEMS[key]
	var level := int(value.get("level", 0))
	_detail_icon.texture = _texture(key)
	_detail_title.text = item.name + (" +%d" % level if level > 0 else "")
	_detail_title.add_theme_color_override("font_color", Color(Catalog.COLORS[int(item.rarity)]))
	_rarity.text = Catalog.RARITIES[int(item.rarity)].to_upper() + " · " + Catalog.CATEGORIES[item.category]
	_rarity.add_theme_color_override("font_color", Color(Catalog.COLORS[int(item.rarity)]))
	_description.text = item.description
	if external_weapon_upgrades and item.category == "weapon":
		_description.text = "Клинок семейства мечей. Бонус действует только с мечом; ранг 1–5 задаёт арсенал."
	var attack: int = int(item.get("attack", 0)) + (level * 3 if item.category == "weapon" else 0)
	var defense: int = int(item.get("defense", 0)) + (level * 2 if item.category == "armor" else 0)
	_detail_stats.text = ("АТК +%d  " % attack if attack > 0 else "") + ("ЗАЩ +%d" % defense if defense > 0 else "")
	if item.category == "weapon" and external_weapon_upgrades:
		_detail_stats.text = "К мечу +%d · ранг семьи %d/5" % [maxi(0, int(item.attack) - int(Catalog.ITEMS.sword.attack)), campaign_rank]
	if item.category == "consumable":
		_detail_stats.text = "Здоровье +%d" % int(item.heal) if item.has("heal") else "Выносливость +%d" % int(item.stamina)
	_requirements.text = "В рюкзаке: %d · Продажа: %d монет/шт." % [state.count(key), maxi(1, int(item.price) / 2)]
	match mode:
		"bag":
			var equipped: bool = selected_uid in data.equipped.values()
			if item.has("slot"):
				_configure(_primary, "СНЯТЬ" if equipped else "НАДЕТЬ", "unequip" if equipped else "equip", {"slot": item.slot, "uid": selected_uid})
			elif item.category == "consumable":
				_configure(_primary, "ИСПОЛЬЗОВАТЬ · 1 ШТ.", "use", _use_args())
			if item.category in ["weapon", "armor"]:
				var cost: Dictionary = state.upgrade_cost(selected_uid)
				_requirements.text = "Достигнут предел улучшения +5." if level >= PackState.MAX_LEVEL else "Улучшение: " + _cost_text(cost.materials) + " · %d монет" % int(cost.gold)
				if item.category == "weapon" and external_weapon_upgrades:
					_requirements.text = "Ранги 1–5 улучшает арсенал.\nЗа переход ресурсы не списываются."
					_secondary.visible = true
					_secondary.disabled = false
					_secondary.text = "В АРСЕНАЛ"
					_secondary.tooltip_text = "Открыть внешний арсенал без оплаты в рюкзаке"
				else:
					_configure(_secondary, "ПРЕДЕЛ +5" if level >= PackState.MAX_LEVEL else "УЛУЧШИТЬ +%d" % (level + 1), "upgrade", {"uid": selected_uid})
				_configure(_sell, "ПРОДАТЬ 1", "sell", {"uid": selected_uid})
			else:
				_configure(_secondary, "ПРОДАТЬ 1", "sell", {"uid": selected_uid})
			_configure(_tertiary, "ВЫБРОСИТЬ", "drop", {"uid": selected_uid})
		"craft":
			var recipe: Dictionary = Catalog.RECIPES[key]
			_requirements.text = _cost_text(recipe.cost) + "\nКузнецу: %d / %d монет" % [int(recipe.gold), int(data.gold)]
			_configure(_primary, "СОЗДАТЬ ПРЕДМЕТ", "craft", {"item": key})
		"trade":
			_requirements.text = "Цена: %d монет · В лавке: %d\nПродать предметы можно на вкладке «Рюкзак»." % [int(item.price), int(data.shop[key])]
			_configure(_primary, "КУПИТЬ · %d МОНЕТ" % int(item.price), "buy", {"item": key})
			if state.count(key) > 0:
				for owned in data.entries:
					if owned.item == key and int(owned.uid) not in data.equipped.values():
						_secondary.set_meta("sell_uid", int(owned.uid))
						_configure(_secondary, "ПРОДАТЬ 1", "sell", {"uid": int(owned.uid)})
						break

func _show_drop_detail(data: Dictionary) -> void:
	_detail_icon.texture = _texture("charm")
	_detail_title.text = "СОБРАТЬ ДОБЫЧУ"
	_detail_title.add_theme_color_override("font_color", Color("#e7d49e"))
	_rarity.text = "БЕЗ ПОТЕРЬ ПРИ ПОЛНОЙ СУМКЕ"
	_rarity.add_theme_color_override("font_color", Color("#9ebfb4"))
	_description.text = "Выберите сумочку слева. Содержимое сохранится, пока вы не освободите место."
	_detail_stats.text = ""
	_requirements.text = "Каждый сундук и трофей выдаётся только один раз."
	if data.drops.has(selected_drop):
		var drop: Dictionary = data.drops[selected_drop]
		var lines := PackedStringArray()
		for value in drop.entries:
			lines.append("%s ×%d" % [Catalog.ITEMS[value.item].name, int(value.count)])
		_description.text = "\n".join(lines)
		_detail_stats.text = "%d МОНЕТ" % int(drop.gold)
		_configure(_primary, "ЗАБРАТЬ ВСЁ", "collect", {"token": selected_drop})

func _cost_text(materials: Dictionary) -> String:
	var parts := PackedStringArray()
	for key in materials:
		parts.append("%s %d/%d" % [Catalog.ITEMS[key].name, state.count(key), int(materials[key])])
	return " · ".join(parts)

func _configure(button: Button, text: String, action: String, args: Dictionary) -> void:
	button.visible = true
	button.text = text
	if (action in ["buy", "sell"] and not trade_allowed) or (action == "craft" and not crafting_allowed):
		button.disabled = true
		button.tooltip_text = "Нужен торговец Марс в деревне."
		return
	var preview: Dictionary = state.quote(action, args)
	button.disabled = not preview.ok
	button.tooltip_text = preview.message if not preview.ok else text
	if not preview.ok and button == _primary:
		_requirements.text += "\n" + preview.message

func _use_args() -> Dictionary:
	var args := context.duplicate()
	args.uid = selected_uid
	return args

func _dispatch(action: String, args: Dictionary) -> void:
	if (action in ["buy", "sell"] and not trade_allowed) or (action == "craft" and not crafting_allowed):
		return
	if action == "collect" and restrict_loot and str(args.get("token", "")) not in accessible_drops:
		return
	var result: Dictionary = state.execute(action, args)
	_status.text = result.message
	_status.add_theme_color_override("font_color", Color("#c7dfb0" if result.ok else "#efa78b"))
	action_performed.emit(action, result)
	_show_detail()

func _primary_action() -> void:
	if _primary.disabled or not _primary.visible:
		return
	match mode:
		"craft": _dispatch("craft", {"item": selected_item})
		"trade": _dispatch("buy", {"item": selected_item})
		"loot": _dispatch("collect", {"token": selected_drop})
		"bag":
			var value: Dictionary = state.entry(selected_uid)
			if value.is_empty(): return
			var item: Dictionary = Catalog.ITEMS[value.item]
			if item.has("slot"):
				var equipped: bool = selected_uid in state.snapshot().equipped.values()
				_dispatch("unequip" if equipped else "equip", {"uid": selected_uid, "slot": item.slot})
			elif item.category == "consumable":
				_dispatch("use", _use_args())

func _secondary_action() -> void:
	if mode == "trade" and _secondary.has_meta("sell_uid"):
		_dispatch("sell", {"uid": int(_secondary.get_meta("sell_uid"))})
	elif mode == "bag":
		var value: Dictionary = state.entry(selected_uid)
		if value.is_empty(): return
		if Catalog.ITEMS[value.item].category == "weapon" and external_weapon_upgrades:
			weapon_upgrade_requested.emit(selected_uid)
			return
		var action := "upgrade" if Catalog.ITEMS[value.item].category in ["weapon", "armor"] else "sell"
		_dispatch(action, {"uid": selected_uid})

func _tertiary_action() -> void:
	if mode == "bag":
		_dispatch("drop", {"uid": selected_uid})

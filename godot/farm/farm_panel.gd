extends Control
## Mouse/keyboard farm ledger. Economy commands use the same path as quick E.
const Rules = preload("res://farm/farm_rules.gd")
const ATLAS = preload("res://farm/assets/crops.png")
var farm: Node2D
var notice := ""
var close_button: Button
var _header: Label
var _instructions: Label
var _status: Label
var _notice: Label
var _kit: Button
var _refill: Button
var _upgrade: Button
var _choices: Dictionary = {}
var _buy: Dictionary = {}
var _times: Dictionary = {}

func _ready() -> void:
	name = "FarmLedger"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color("#101b20dc")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var container := PanelContainer.new()
	container.position = Vector2(44, 24)
	container.size = Vector2(872, 492)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#182a30")
	style.border_color = Color("#c4aa72")
	style.set_border_width_all(2)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	container.add_theme_stylebox_override("panel", style)
	add_child(container)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	container.add_child(column)
	var heading := HBoxContainer.new()
	column.add_child(heading)
	_header = _label("", 23)
	_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_header)
	close_button = _button("ЗАКРЫТЬ · Esc / H", func(): farm.close())
	close_button.name = "Close"
	heading.add_child(close_button)
	_status = _label("", 16)
	column.add_child(_status)
	_instructions = _label("E на грядке: посадить → полить → собрать. H: выбор семян и хозяйство.\nРост идёт только во время игры, не в меню и не после выхода.", 15)
	column.add_child(_instructions)
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 8)
	column.add_child(cards)
	for crop: String in Rules.CROPS:
		var row := int(Rules.CROPS[crop].row)
		var card := VBoxContainer.new()
		card.custom_minimum_size.x = 158
		cards.add_child(card)
		var icon := TextureRect.new()
		var texture := AtlasTexture.new()
		texture.atlas = ATLAS
		texture.region = Rect2(48, row * 16, 16, 16)
		icon.texture = texture
		icon.custom_minimum_size = Vector2(48, 48)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		card.add_child(icon)
		_choices[crop] = _button("", func(): _select(crop))
		_choices[crop].name = "Choose_" + crop
		card.add_child(_choices[crop])
		_times[crop] = _label("", 13)
		card.add_child(_times[crop])
		_buy[crop] = _button("Семя · %d монет" % Rules.CROPS[crop].seed_price, func(): farm.perform("farm_buy_seed", {"crop": crop}))
		_buy[crop].name = "Buy_" + crop
		card.add_child(_buy[crop])
	column.add_child(_label("Овощи можно есть / продать. Пшеница — для пайка. Рецепты семян:\n1 плод → 2 семени бесплатно у торговца, чтобы посевы не закончились.", 15))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	column.add_child(actions)
	_kit = _button("ЗАБРАТЬ СТАРТОВЫЕ СЕМЕНА", func(): farm.perform("farm_kit"))
	_kit.name = "StarterSeeds"
	actions.add_child(_kit)
	_refill = _button("НАПОЛНИТЬ ЛЕЙКУ", func(): farm.perform("farm_refill"))
	_refill.name = "Refill"
	actions.add_child(_refill)
	_upgrade = _button("", func(): farm.perform("farm_upgrade"))
	_upgrade.name = "Upgrade"
	column.add_child(_upgrade)
	_notice = _label("", 15)
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.custom_minimum_size = Vector2(820, 44)
	_notice.add_theme_color_override("font_color", Color("#edcf91"))
	column.add_child(_notice)

func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("#e1e8d7"))
	return label

func _button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 32
	button.add_theme_font_size_override("font_size", 14)
	button.pressed.connect(callback)
	return button

func _select(crop: String) -> void:
	farm.selected_crop = crop
	notice = "Выбрано: %s. Закрой меню и подойди к свободной грядке." % Rules.CROPS[crop].name
	refresh()

func refresh() -> void:
	if _header == null:
		return
	var data: Dictionary = farm.game.pack.snapshot()
	var state: Dictionary = data.farm
	var level := int(state.level)
	var growing := 0
	var ready := 0
	for plot in state.plots:
		if plot.crop != "":
			growing += 1
			if Rules.stage(plot, level) == 3:
				ready += 1
	_header.text = "ДЕРЕВЕНСКОЕ ХОЗЯЙСТВО · %d / 3" % (level + 1)
	_status.text = "%s · грядки %d · занято %d · созрело %d · вода %d / %d · монеты %d" % [Rules.LEVEL_NAMES[level], Rules.unlocked(level), growing, ready, state.water, Rules.water_capacity(level), data.gold]
	for crop: String in Rules.CROPS:
		_choices[crop].text = "%s%s · %d" % ["✓ " if farm.selected_crop == crop else "", Rules.CROPS[crop].name, farm.game.pack.count("seed_" + crop)]
		_times[crop].text = "%d мин · урожай ×%d" % [ceili(Rules.duration(crop, level)), int(Rules.CROPS[crop].yield) + (1 if level == 2 else 0)]
		_buy[crop].disabled = not farm.game.pack.quote("farm_buy_seed", {"crop": crop}).ok
	_kit.disabled = state.kit_claimed
	_kit.text = "СЕМЕНА УЖЕ ПОЛУЧЕНЫ" if state.kit_claimed else "ЗАБРАТЬ СТАРТОВЫЕ СЕМЕНА"
	_refill.disabled = int(state.water) == Rules.water_capacity(level)
	if level < 2:
		var cost: Dictionary = Rules.UPGRADE_COSTS[level]
		_upgrade.text = "УЛУЧШИТЬ → %d ГРЯДОК · %d дерева · %d камня%s · %d монет" % [Rules.unlocked(level + 1), cost.materials.wood, cost.materials.stone, " · 4 руды" if level == 1 else "", cost.gold]
		_upgrade.disabled = not farm.game.pack.quote("farm_upgrade", {}).ok
	else:
		_upgrade.text = "БОЛЬШОЕ ХОЗЯЙСТВО · 44 ГРЯДКИ · РОСТ +35% · УРОЖАЙ +1"
		_upgrade.disabled = true
	_notice.text = notice if not notice.is_empty() else "Улучшения открывают грядки, ускоряют рост и расширяют лейку.\nПолить нужно один раз на весь цикл. Спелый урожай не исчезает."

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE, KEY_H]:
		farm.close()
		get_viewport().set_input_as_handled()

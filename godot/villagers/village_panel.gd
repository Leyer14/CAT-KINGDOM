extends Control
## Keyboard/mouse-friendly journal and conversation window, on the existing HUD.
const Catalog = preload("res://villagers/catalog.gd")
var village: Node2D
var selected := "borey"
var talking := false
var notice := ""
var topic := "intro"
var _title: Label
var _portrait: TextureRect
var _speech: Label
var _content: VBoxContainer
var _status: Label
var close_button: Button
var buttons: Dictionary = {}
var _window: PanelContainer
var _scroll: ScrollContainer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color("#111b29c9")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var panel := PanelContainer.new()
	_window = panel
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#202b35")
	style.border_color = Color("#b59b65")
	style.set_border_width_all(2)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	panel.add_child(stack)
	var top := HBoxContainer.new()
	stack.add_child(top)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 22)
	_title.add_theme_color_override("font_color", Color("#f2d89e"))
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	close_button = _button("Закрыть · Esc", village.close)
	close_button.name = "CloseVillage"
	top.add_child(close_button)
	var roster := HBoxContainer.new()
	stack.add_child(roster)
	for id in Catalog.IDS:
		var button := _button(Catalog.PEOPLE[id].name, _choose.bind(id))
		button.name = "Resident_" + id
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		roster.add_child(button)
	var header := HBoxContainer.new()
	header.custom_minimum_size.y = 120
	header.add_theme_constant_override("separation", 16)
	stack.add_child(header)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(112, 112)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	header.add_child(_portrait)
	_speech = Label.new()
	_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speech.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speech.add_theme_font_size_override("font_size", 16)
	header.add_child(_speech)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 13)
	_status.add_theme_color_override("font_color", Color("#b9c8c7"))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(_status)
	var topics := HBoxContainer.new()
	topics.add_child(_button("О себе", _topic.bind("intro")))
	topics.add_child(_button("О деревне и дорогах", _topic.bind("rumor")))
	stack.add_child(topics)
	var scroll := ScrollContainer.new()
	_scroll = scroll
	scroll.name = "VillageScroll"
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 10)
	scroll.add_child(_content)
	get_viewport().size_changed.connect(_layout)
	_layout()
	hide()

func _layout() -> void:
	# The project renders 1280×720 with a 960×540 logical canvas.
	# Clamp in logical units, not pixels from a screenshot.
	var available := get_viewport_rect().size
	var half_width := minf(408.0, available.x * 0.5 - 16.0)
	var half_height := minf(300.0, available.y * 0.5 - 16.0)
	_window.offset_left = -half_width
	_window.offset_right = half_width
	_window.offset_top = -half_height
	_window.offset_bottom = half_height

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE, KEY_J]:
		village.close()
		get_viewport().set_input_as_handled()

func _choose(id: String) -> void:
	selected = id
	topic = "intro"
	notice = ""
	refresh()

func _topic(value: String) -> void:
	topic = value
	refresh()

func _button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 34
	button.add_theme_font_size_override("font_size", 14)
	button.pressed.connect(callback)
	return button

func _text(text: String, color := Color("#dae0d6"), font_size := 14) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(label)

func _action(text: String, command: String, available: bool) -> void:
	var button := _button(text, _perform.bind(command))
	button.disabled = not available
	button.name = "Village_" + command
	_content.add_child(button)
	buttons[command] = button

func _perform(command: String) -> void:
	var result: Dictionary = village.perform(selected, command)
	notice = result.message
	refresh()
	# Newly rebuilt controls have no final position until container layout runs.
	# Focusing immediately would scroll to their temporary (0,0), then hide them.
	await get_tree().process_frame
	await get_tree().process_frame
	if not visible:
		return
	if buttons.has(command) and not buttons[command].disabled:
		buttons[command].grab_focus()
		_scroll.ensure_control_visible(buttons[command])
	else:
		close_button.grab_focus()

func refresh() -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	buttons.clear()
	var definition: Dictionary = Catalog.PEOPLE[selected]
	var state: Dictionary = village.ledger.person(selected)
	var actor: Node2D = village.residents[selected]
	var nearby: bool = talking and village.can_talk(selected)
	var period: Dictionary = Catalog.schedule(selected, village.game.game_minutes)
	var completed := int(state.stage) == 2
	_title.text = ("БЕСЕДА" if nearby else "ЖИТЕЛИ И ДНЕВНИК") + " · день %d" % village.game.game_day
	_portrait.texture = load("res://villagers/art/" + selected + "_portrait.png")
	_speech.text = "%s · %s\n\n%s" % [definition.name, definition.role, definition.thanks if completed and topic == "intro" else definition[topic]]
	_status.text = "%s · %s · доверие %d\n08–12 и 14–18 — работа · 12–14 — площадь · 18–21 — трактир · ночью — у дома" % [
		period.place, "на месте" if actor.arrived else "в пути", state.bond]
	if not nearby:
		_text("Подойди к жителю и нажми E для поручений и услуг. Сейчас: X %d · Y %d. J — закрыть дневник." % [actor.position.x, actor.position.y], Color("#d4c08f"))
	if not notice.is_empty():
		_text(notice, Color("#f3d68f"), 15)
	if not completed:
		var quest: Dictionary = definition.quests[int(state.stage)]
		_text("ЛИЧНОЕ · %s  [%d/2]" % [quest.title, int(state.stage) + 1], Color("#efcd8e"), 17)
		_text(quest.text)
		var needs := Catalog.materials(quest.cost)
		if int(state.stage) == 1:
			var landmark: Dictionary = Catalog.LANDMARKS[definition.landmark]
			needs += "\n%s: %s · %s" % [landmark.name, "найдено" if definition.landmark in village.ledger.snapshot().visited else "не найдено", landmark.hint]
		_text("Нужно: %s\nНаграда: %d монет · %d опыта" % [needs, quest.gold, quest.xp])
		_action("Передать припасы и завершить" if state.accepted else "Принять личное поручение", "claim" if state.accepted else "accept", nearby)
	else:
		_text("Личная история завершена · постоянная скидка на услуги", Color("#a7d1a1"), 16)
	var day: int = village.game.game_day
	var daily: String = village.ledger.daily_status(selected, day)
	_text("СЕГОДНЯ · " + ("Выполнено" if daily == "claimed" else Catalog.materials(village.ledger.daily_cost(selected, day))), Color("#b9cce6"), 16)
	_text("18 монет · 8 опыта. Срок до полуночи; завтра новое поручение. Материалы передаются только при сдаче.")
	if daily != "claimed":
		_action("Передать припасы дня" if daily == "accepted" else "Принять ежедневное поручение", "daily_claim" if daily == "accepted" else "daily_accept", nearby)
	_text("МАСТЕРСТВО · " + definition.service % village.ledger.service_price(selected), Color("#c0d8b3"), 15)
	_action("Воспользоваться услугой" if village.working(selected) else "Услуга доступна на рабочем месте в часы работы", "service", nearby and village.working(selected))

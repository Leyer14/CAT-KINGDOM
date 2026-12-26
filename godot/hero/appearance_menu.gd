extends Control
## Campaign-owned cosmetic selection. The dungeon, not this UI, grants access.
var game: Node2D
var buttons: Dictionary = {}
var status: Label
var close_button: Button

func _ready() -> void:
	name = "AppearanceMenu"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color("#101b20e8")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var panel := PanelContainer.new()
	panel.position = Vector2(36, 62)
	panel.size = Vector2(888, 416)
	panel.add_theme_stylebox_override("panel", game._panel_style())
	add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 18)
	panel.add_child(stack)
	var title := Label.new()
	title.text = "ОБЛИК ПУТЕШЕСТВЕННИКА"
	title.add_theme_font_size_override("font_size", 25)
	title.add_theme_color_override("font_color", Color("#f3d69a"))
	stack.add_child(title)
	var note := Label.new()
	note.text = "Только внешний вид · оружие, броня и характеристики не меняются"
	note.add_theme_font_size_override("font_size", 16)
	stack.add_child(note)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	stack.add_child(row)
	for choice: Dictionary in game.player.available_appearances():
		var card := VBoxContainer.new()
		card.custom_minimum_size.x = 164
		row.add_child(card)
		var portrait := TextureRect.new()
		portrait.texture = choice.portrait
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		portrait.custom_minimum_size = Vector2(128, 128)
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		card.add_child(portrait)
		var button := Button.new()
		button.name = "Look_" + str(choice.id)
		button.text = str(choice.name).replace(" ", "\n")
		button.custom_minimum_size = Vector2(164, 62)
		button.add_theme_font_size_override("font_size", 17)
		button.pressed.connect(_select.bind(str(choice.id)))
		card.add_child(button)
		buttons[choice.id] = button
	status = Label.new()
	status.add_theme_font_size_override("font_size", 16)
	stack.add_child(status)
	close_button = Button.new()
	close_button.text = "ВЕРНУТЬСЯ В ИГРУ · C / Esc"
	close_button.custom_minimum_size.y = 38
	close_button.pressed.connect(close)
	stack.add_child(close_button)
	hide()

func refresh() -> void:
	game._sync_royal_access()
	for choice: Dictionary in game.player.available_appearances():
		var button: Button = buttons[choice.id]
		button.disabled = choice.locked
		button.tooltip_text = str(choice.unlock_hint)
		button.text = ("✓ " if choice.id == game.player.appearance_id else ("× " if choice.locked else "")) + str(choice.name).replace(" ", "\n")
	status.text = "Королевский облик открыт: Сердце леса возвращено." if game.player.royal_unlocked else "Королевский облик: победи Древнего стража и забери Сердце леса."

func open() -> void:
	if get_tree().paused:
		return
	refresh()
	show()
	get_tree().paused = true
	game.music.set_paused(true)
	buttons[game.player.appearance_id].grab_focus()

func close() -> void:
	hide()
	get_tree().paused = false
	game.music.set_paused(false)
	game._save_game()

func _select(id: String) -> void:
	game._sync_royal_access()
	if game.player.set_appearance(id):
		refresh()
		game._save_game()

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE, KEY_C]:
		close()
		get_viewport().set_input_as_handled()

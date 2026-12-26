extends CanvasLayer
## First-launch and return menu. Gameplay remains paused until a choice is made.
var game

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color("#101d1bc8")
	root.add_child(backdrop)
	var wash := ColorRect.new()
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wash.color = Color("#182b24")
	wash.modulate.a = 0.24
	root.add_child(wash)
	var frame := PanelContainer.new()
	frame.anchor_left = 0.5
	frame.anchor_right = 0.5
	frame.anchor_top = 0.5
	frame.anchor_bottom = 0.5
	frame.offset_left = -220
	frame.offset_right = 220
	frame.offset_top = -205
	frame.offset_bottom = 205
	frame.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(frame)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 13)
	frame.add_child(stack)
	var eyebrow := Label.new()
	eyebrow.text = "A WILDWOOD ADVENTURE"
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.add_theme_font_size_override("font_size", 12)
	eyebrow.add_theme_color_override("font_color", Color("#a9c5a5"))
	stack.add_child(eyebrow)
	var title := Label.new()
	title.text = "CAT KINGDOM"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color("#f1d59a"))
	stack.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "ЛЕС ПОМНИТ ТВОИ ШАГИ"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.add_theme_color_override("font_color", Color("#bfd0b6"))
	stack.add_child(subtitle)
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 12
	stack.add_child(spacer)
	_add_button(stack, "ПРОДОЛЖИТЬ", _continue, _has_save())
	_add_button(stack, "НОВАЯ ИГРА", _new_game)
	_add_button(stack, "НАСТРОЙКИ", _open_settings)
	var exit_button := _make_button("ВЫХОД")
	exit_button.pressed.connect(_exit_game)
	stack.add_child(exit_button)
	var footer := Label.new()
	footer.text = "WASD — движение  ·  ЛКМ — атака  ·  ПКМ — сбор  ·  E — взаимодействие"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_theme_font_size_override("font_size", 10)
	footer.add_theme_color_override("font_color", Color("#91a99a"))
	stack.add_child(footer)

func _has_save() -> bool:
	return FileAccess.file_exists(game.save_path) or FileAccess.file_exists(game.save_path + ".bak")

func _add_button(parent: VBoxContainer, text: String, callback: Callable, enabled: bool = true) -> void:
	var button := _make_button(text)
	button.disabled = not enabled
	button.pressed.connect(callback)
	parent.add_child(button)

func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 42)
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", Color("#f1e4c5"))
	button.add_theme_stylebox_override("normal", _button_style(Color("#29483b")))
	button.add_theme_stylebox_override("hover", _button_style(Color("#3d654d")))
	button.add_theme_stylebox_override("pressed", _button_style(Color("#795c3c")))
	button.add_theme_stylebox_override("disabled", _button_style(Color("#202f2b")))
	return button

func _exit_game() -> void:
	game._exit_game()

func _continue() -> void:
	game._continue_game()

func _new_game() -> void:
	game._start_new_game()

func _open_settings() -> void:
	game._open_settings()

func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#172a25f4")
	style.border_color = Color("#c8b17d")
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 20
	style.content_margin_bottom = 20
	return style

func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color("#cbb88c")
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	return style

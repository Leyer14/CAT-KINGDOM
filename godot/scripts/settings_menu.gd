extends Control
## Display settings are persisted independently from the campaign save.
const CONFIG_PATH := "user://cat_kingdom_settings.cfg"
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1366, 768),
	Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)
]
var resolution_select: OptionButton
var fullscreen_toggle: CheckButton
var vsync_toggle: CheckButton
var _config := ConfigFile.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build()
	_load_settings()

func _build() -> void:
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color("#07110fdd")
	add_child(shade)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -230
	panel.offset_right = 230
	panel.offset_top = -190
	panel.offset_bottom = 190
	panel.add_theme_stylebox_override("panel", _panel_style())
	add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 14)
	panel.add_child(stack)
	var title := Label.new()
	title.text = "НАСТРОЙКИ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 23)
	title.add_theme_color_override("font_color", Color("#f1d59a"))
	stack.add_child(title)
	_add_label(stack, "Разрешение экрана")
	resolution_select = OptionButton.new()
	resolution_select.custom_minimum_size.y = 34
	for resolution in RESOLUTIONS:
		resolution_select.add_item("%d × %d" % [resolution.x, resolution.y])
	resolution_select.item_selected.connect(_on_resolution)
	stack.add_child(resolution_select)
	fullscreen_toggle = CheckButton.new()
	fullscreen_toggle.text = "Полноэкранный режим"
	fullscreen_toggle.toggled.connect(_on_fullscreen)
	stack.add_child(fullscreen_toggle)
	vsync_toggle = CheckButton.new()
	vsync_toggle.text = "Вертикальная синхронизация"
	vsync_toggle.toggled.connect(_on_vsync)
	stack.add_child(vsync_toggle)
	_add_label(stack, "Рендер: Godot GL Compatibility · OpenGL")
	_add_label(stack, "Пиксельная графика: фильтр Nearest")
	var back := Button.new()
	back.text = "НАЗАД"
	back.custom_minimum_size.y = 38
	back.pressed.connect(close_menu)
	stack.add_child(back)

func _add_label(parent: VBoxContainer, value: String) -> void:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color("#c4d2c2"))
	parent.add_child(label)

func open_menu() -> void:
	_load_settings()
	visible = true

func close_menu() -> void:
	visible = false

func _load_settings() -> void:
	_config.load(CONFIG_PATH)
	var resolution: Vector2i = _config.get_value("display", "resolution", Vector2i(1280, 720))
	var index := RESOLUTIONS.find(resolution)
	resolution_select.select(index if index >= 0 else 1)
	fullscreen_toggle.button_pressed = bool(_config.get_value("display", "fullscreen", false))
	vsync_toggle.button_pressed = bool(_config.get_value("display", "vsync", true))
	_apply(false)

func _on_resolution(index: int) -> void:
	if index < 0 or index >= RESOLUTIONS.size():
		return
	_config.set_value("display", "resolution", RESOLUTIONS[index])
	_apply(true)

func _on_fullscreen(enabled: bool) -> void:
	_config.set_value("display", "fullscreen", enabled)
	_apply(true)

func _on_vsync(enabled: bool) -> void:
	_config.set_value("display", "vsync", enabled)
	_apply(true)

func _apply(save: bool) -> void:
	var fullscreen := bool(_config.get_value("display", "fullscreen", false))
	var resolution: Vector2i = _config.get_value("display", "resolution", Vector2i(1280, 720))
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(resolution)
		var screen_size := DisplayServer.screen_get_size()
		DisplayServer.window_set_position((screen_size - resolution) / 2)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(_config.get_value("display", "vsync", true)) else DisplayServer.VSYNC_DISABLED)
	if save:
		_config.save(CONFIG_PATH)

func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#172a25f5")
	style.border_color = Color("#c8b17d")
	style.set_border_width_all(2)
	style.set_corner_radius_all(7)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 20
	style.content_margin_bottom = 20
	return style

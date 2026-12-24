extends Control
class_name VirtualControls
var move_vector := Vector2.ZERO
var joystick_touch := -1
var joystick_origin := Vector2.ZERO
var joystick_position := Vector2.ZERO
var joystick_radius := 58.0
func _ready() -> void:
	add_to_group("virtual_controls")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not DisplayServer.is_touchscreen_available():
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false
		return
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_button("ATTACK", Vector2(1, 1), Vector2(-174, -142), "attack")
	_build_button("GATHER", Vector2(1, 1), Vector2(-88, -142), "gather")
	_build_button("CAMP", Vector2(1, 1), Vector2(-174, -70), "camp")
	_build_button("UPGRADE", Vector2(1, 1), Vector2(-88, -70), "upgrade")
	_build_button("DODGE", Vector2(1, 1), Vector2(-88, -214), "dodge")
func _build_button(label_text: String, anchor: Vector2, offset: Vector2, action: String) -> void:
	var button := Button.new()
	button.text = label_text
	button.custom_minimum_size = Vector2(76, 64)
	button.anchor_left = anchor.x
	button.anchor_right = anchor.x
	button.anchor_top = anchor.y
	button.anchor_bottom = anchor.y
	button.offset_left = offset.x
	button.offset_right = offset.x + 76
	button.offset_top = offset.y
	button.offset_bottom = offset.y + 64
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_color", Color("#fff0c8"))
	button.add_theme_stylebox_override("normal", _button_style(Color("#315e48")))
	button.add_theme_stylebox_override("pressed", _button_style(Color("#8d6840")))
	button.pressed.connect(_on_action.bind(action))
	add_child(button)
func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color("#e3c88e")
	style.set_border_width_all(2)
	style.set_corner_radius_all(7)
	return style
func get_move_vector() -> Vector2:
	return move_vector
func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and event.position.x < size.x * 0.48 and joystick_touch == -1:
			joystick_touch = event.index
			joystick_origin = event.position
			joystick_position = event.position
			accept_event()
		elif not event.pressed and event.index == joystick_touch:
			joystick_touch = -1
			move_vector = Vector2.ZERO
			queue_redraw()
			accept_event()
	elif event is InputEventScreenDrag and event.index == joystick_touch:
		joystick_position = event.position
		move_vector = (joystick_position - joystick_origin).limit_length(joystick_radius) / joystick_radius
		accept_event()
		queue_redraw()
func _on_action(action: String) -> void:
	var player := get_tree().get_first_node_in_group("player")
	var game := get_tree().get_first_node_in_group("game_root")
	if action == "attack" and player:
		player.do_attack()
	elif action == "gather" and player:
		player.gather()
	elif action == "camp" and game:
		game.build_campfire()
	elif action == "upgrade" and game:
		game.upgrade_weapon()
	elif action == "dodge" and player:
		player.do_dodge()
func _draw() -> void:
	if not DisplayServer.is_touchscreen_available():
		return
	var center := Vector2(94, size.y - 100)
	if joystick_touch >= 0:
		center = joystick_origin
	var knob := joystick_position if joystick_touch >= 0 else center
	draw_circle(center, joystick_radius, Color(0.04, 0.12, 0.08, 0.32))
	draw_arc(center, joystick_radius, 0, TAU, 48, Color("#dfc58b88"), 3.0)
	draw_circle(knob, 23, Color("#e9d6a5cc"))

extends SceneTree
## Regression for the desktop mouse path: no invisible full-window touch layer
## may eat clicks before main._unhandled_input receives them.
var game: Node
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, text: String) -> void:
	if not ok:
		failures += 1
		printerr("INPUT FAILED: " + text)
	else:
		print("INPUT OK: " + text)

func click(button: MouseButton, p: Vector2) -> void:
	# Canvas positions are logical; injected events use physical window coordinates.
	p = root.get_screen_transform() * p
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.global_position = p
	Input.parse_input_event(motion)
	await process_frame
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = p
	event.global_position = p
	event.pressed = true
	Input.parse_input_event(event)
	await create_timer(0.07).timeout
	event = InputEventMouseButton.new()
	event.button_index = button
	event.position = p
	event.global_position = p
	event.pressed = false
	Input.parse_input_event(event)
	await create_timer(0.07).timeout

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://input_test.save"
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path + suffix))
	root.add_child(game)
	await physics_frame
	game.player.camera.position_smoothing_enabled = false
	game.world.ruins.enter(game, 0, Vector2i(15, 12))
	game.player.camera.reset_smoothing()
	await create_timer(0.12).timeout
	check(game.get_node_or_null("HUD/VirtualControls") == null, "desktop HUD has no full-screen touch input interceptor")
	var target := {"uid": "mouse_fixture", "position": game.player.position + Vector2(48, 0), "kind": "wraith", "ruins": true, "room": 0, "hp": 28, "max_hp": 28, "alive": true, "respawn": 0.0}
	game.world.enemies.append(target)
	var screen: Vector2 = game.world.get_global_transform_with_canvas() * target.position
	await click(MOUSE_BUTTON_LEFT, screen)
	check(not target.alive and game.kills == 1, "real left-click event aims and attacks through desktop HUD")
	game.world.ruins.enter(game, 0, Vector2i(23, 6))
	await create_timer(0.12).timeout
	screen = game.world.get_global_transform_with_canvas() * game.player.position
	await click(MOUSE_BUTTON_RIGHT, screen)
	check("supply" in game.world.ruins.opened and game.berries == 4, "real right-click event interacts with nearby chest")
	game.player.health = 40
	var key := InputEventKey.new()
	key.physical_keycode = KEY_R
	key.keycode = KEY_R
	key.pressed = true
	Input.parse_input_event(key)
	await create_timer(0.07).timeout
	key = InputEventKey.new()
	key.physical_keycode = KEY_R
	key.keycode = KEY_R
	key.pressed = false
	Input.parse_input_event(key)
	check(game.player.health == 65 and game.berries == 3, "real R key consumes a healing berry")
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path + suffix))
	game.queue_free()
	await create_timer(0.3).timeout
	print("CAT KINGDOM INPUT: %d failed" % failures)
	quit(1 if failures else 0)

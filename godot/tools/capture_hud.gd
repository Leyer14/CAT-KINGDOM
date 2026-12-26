extends SceneTree
var game: Node
var output := "/tmp/hud/after"
func _initialize() -> void:
	call_deferred("run")
func shot(file: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(file + ".png"))
func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	Input.parse_input_event(event)
	await process_frame
func run() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		output = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(output)
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://hud_capture.save"
	root.add_child(game)
	await physics_frame
	game.player.camera.position_smoothing_enabled = false
	game.game_minutes = 720
	game._update_clock()
	await create_timer(0.3).timeout
	await shot("01-village")
	await key(KEY_J)
	await shot("02-journal")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	await shot("03-pause")
	await key(KEY_ESCAPE)
	game.world.ruins.enter(game, 4, Vector2i(18, 10))
	await create_timer(0.3).timeout
	await shot("04-ruins")
	for enemy in game.world.enemies:
		if enemy.kind == "boss" and enemy.get("room", -1) == 4:
			enemy.cooldown = 0
			game.world.ruins._tick_guardian(game, enemy, 0.001)
	game.desktop_hud.refresh_context()
	await shot("05-boss-cue")
	await key(KEY_I)
	await shot("06-inventory")
	await key(KEY_I)
	game.queue_free()
	await create_timer(0.4).timeout
	quit()

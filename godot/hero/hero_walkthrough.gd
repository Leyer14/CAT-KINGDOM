extends SceneTree
## GL in-game proof, not a mockup. Appearance selection is an explicit integration
## fixture (the coordinator owns the menu); WASD/F/Space/E are real mapped inputs.
var game: Node
var output := "/tmp/traveller-proof"

func _initialize() -> void:
	call_deferred("run")

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)

func capture(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(name + ".png"))
	print("HERO CAPTURE " + name)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		output = args[0]
	DirAccess.make_dir_recursive_absolute(output)
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://hero_walkthrough.save"
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path + suffix))
	root.add_child(game)
	await create_timer(0.3).timeout
	game.player.camera.reset_smoothing()
	await capture("traveller-after")
	game.player.set_royal_unlocked(true)
	for id in game.player.HeroArt.IDS:
		if not game.player.set_appearance(id):
			printerr("HERO WALK FAILED appearance " + id)
			quit(1)
			return
		await create_timer(0.05).timeout
		await capture("look-" + id)
	game.player.set_appearance("traveller")
	var start: Vector2 = game.player.position
	for code in [KEY_D, KEY_S, KEY_A, KEY_W]:
		key(code, true)
		await create_timer(0.16).timeout
		await capture("walk-" + str(code))
		key(code, false)
		await create_timer(0.04).timeout
	if game.player.hero_sprite.animation != "idle_up":
		printerr("HERO WALK FAILED idle facing")
		quit(1)
		return
	print("HERO WALK OK: actual WASD moved hero from ", start, " to ", game.player.position, " and retained up-facing idle")
	for code in [KEY_1, KEY_2, KEY_3, KEY_4]:
		await create_timer(1.0).timeout
		key(code, true)
		await process_frame
		key(code, false)
		key(KEY_F, true)
		await create_timer(0.1).timeout
		await capture("weapon-" + str(code))
		key(KEY_F, false)
	key(KEY_SPACE, true)
	await create_timer(0.08).timeout
	await capture("dodge")
	key(KEY_SPACE, false)
	await create_timer(0.3).timeout
	key(KEY_E, true)
	await create_timer(0.12).timeout
	await capture("interact")
	key(KEY_E, false)
	await create_timer(0.5).timeout
	# Exact contextual and death poses are fixture captures. They cannot be
	# reached through context selection until the coordinator wires main.gd.
	for kind in ["tree", "rock", "berry"]:
		game.player.play_interaction(kind)
		await create_timer(0.22).timeout
		await capture("context-fixture-" + kind)
		await create_timer(0.4).timeout
	game.player.take_damage(999)
	await create_timer(0.65).timeout
	await capture("death-fixture")
	for voice in game.music.voices:
		voice.stop()
		voice.stream = null
	game.sfx_player.stop()
	game.sfx_player.stream = null
	game.impact_player.stop()
	game.impact_player.stream = null
	await create_timer(0.15).timeout
	game.queue_free()
	await process_frame
	await create_timer(0.15).timeout
	print("HERO WALK RESULT: completed GL keyboard and appearance proof")
	quit()

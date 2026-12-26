extends SceneTree
## Real campaign + GL input evidence. Outfit selection and contextual tool
## targets are fixtures; locomotion, sprint release and attacks use real keys.
const Art = preload("res://hero/hero_visuals.gd")
const CODES := [[KEY_S], [KEY_A], [KEY_D], [KEY_W],
	[KEY_S, KEY_A], [KEY_S, KEY_D], [KEY_W, KEY_A], [KEY_W, KEY_D]]
var game: Node
var output := "/tmp/motion-proof/after"
var failed := false
var shift_down := false

func _initialize() -> void:
	call_deferred("run")

func key(code: Key, down: bool) -> void:
	if code == KEY_SHIFT:
		shift_down = down
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.shift_pressed = shift_down
	event.pressed = down
	Input.parse_input_event(event)

func check(ok: bool, message: String) -> void:
	if not ok:
		printerr("MOTION GL FAILED: " + message)
		failed = true
	else:
		print("MOTION GL OK: " + message)

func capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(label + ".png"))
	print("MOTION GL CAPTURE " + label)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		output = args[0]
	DirAccess.make_dir_recursive_absolute(output)
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://motion_walkthrough.save"
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path + suffix))
	root.add_child(game)
	await create_timer(0.3).timeout
	game.player.camera.position_smoothing_enabled = false
	game.player.camera.reset_smoothing()
	# Keep the production world, HUD, collision and weapon renderer running.
	# Position is reset between short runs only to avoid a cumulative route
	# into trees; this fixture is not evidence of map traversal or pathfinding.
	var origin: Vector2 = game.player.position
	game.player.set_royal_unlocked(true)
	await capture("motion-overview")
	for id in Art.IDS:
		game.player.set_appearance(id)
		key(KEY_SHIFT, true)
		await create_timer(0.04).timeout
		check(not game.player.is_sprinting, id + " Shift at rest")
		for d in range(8):
			game.player.position = origin
			game.player.camera.reset_smoothing()
			for code in CODES[d]:
				key(code, true)
			await create_timer(0.10).timeout
			check(game.player.hero_sprite.animation == "run_" + Art.DIRECTIONS[d] and game.player.is_sprinting, id + " real keys -> run_" + Art.DIRECTIONS[d])
			await capture("run-" + id + "-" + Art.DIRECTIONS[d])
			for code in CODES[d]:
				key(code, false)
			await create_timer(0.04).timeout
			check(game.player.hero_sprite.animation == "idle_" + Art.DIRECTIONS[d], id + " stops in " + Art.DIRECTIONS[d])
		# Observe every frame of a real running cycle. No set_frame(), paused
		# sprite, substitute background or atlas-only image is used.
		game.player.position = origin
		key(KEY_D, true)
		var seen: Dictionary = {}
		var elapsed := 0.0
		while seen.size() < 8 and elapsed < 2.0:
			await create_timer(0.01).timeout
			elapsed += 0.01
			if game.player.hero_sprite.animation != "run_right":
				continue
			var frame: int = game.player.hero_sprite.frame
			if not seen.has(frame):
				seen[frame] = true
				await capture("cycle-" + id + "-%d" % frame)
		check(seen.size() == 8, id + " all eight independent running poses played in campaign")
		key(KEY_D, false)
		await create_timer(0.04).timeout
		key(KEY_SHIFT, false)
	game.player.set_appearance("traveller")
	game.player.position = origin
	key(KEY_D, true)
	await create_timer(0.08).timeout
	check(game.player.hero_sprite.animation == "walk_right", "ordinary WASD still walks")
	await capture("walk-traveller-right")
	key(KEY_SHIFT, true)
	await create_timer(0.08).timeout
	check(game.player.hero_sprite.animation == "run_right", "press Shift while moving")
	await capture("shift-pressed")
	key(KEY_SHIFT, false)
	await create_timer(0.08).timeout
	check(game.player.hero_sprite.animation == "walk_right", "release Shift without releasing D")
	await capture("shift-released")
	key(KEY_D, false)
	await create_timer(0.06).timeout
	for code in [KEY_1, KEY_2, KEY_3, KEY_4]:
		await create_timer(0.8).timeout
		key(code, true)
		await process_frame
		key(code, false)
		key(KEY_F, true)
		await create_timer(0.10).timeout
		await capture("weapon-" + str(code))
		key(KEY_F, false)
	key(KEY_SPACE, true)
	await create_timer(0.08).timeout
	check(String(game.player.hero_sprite.animation).begins_with("dodge_"), "Space dodge after run and combat")
	await capture("dodge")
	key(KEY_SPACE, false)
	await create_timer(0.3).timeout
	for kind in ["tree", "rock", "berry"]:
		game.player.position = origin
		game.player.camera.reset_smoothing()
		game.player.facing = Vector2(1, -1).normalized()
		game.player.play_interaction(kind)
		await create_timer(0.18).timeout
		await capture("diagonal-tool-fixture-" + kind)
		await create_timer(0.4).timeout
	for voice in game.music.voices:
		voice.stop()
		voice.stream = null
	game.sfx_player.stop()
	game.sfx_player.stream = null
	game.impact_player.stop()
	game.impact_player.stream = null
	game.queue_free()
	await process_frame
	await create_timer(0.15).timeout
	print("MOTION GL RESULT: real WASD/Shift, five looks × eight directions, combat and tools; failed=", failed)
	quit(1 if failed else 0)

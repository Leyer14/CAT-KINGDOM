extends SceneTree
## In-engine end-to-end proof. The sole position fixture starts outside the forest
## portal. After that, only movement/action/key inputs drive the normal running game.
var game: Node
var actions := 0
var walked_frames := 0
var output_dir := "user://ruins_proof"
var held_keys: Dictionary = {}

func _initialize() -> void:
	call_deferred("run")

func ensure(ok: bool, message: String) -> bool:
	if not ok:
		printerr("WALK FAILED: " + message)
		quit(1)
		return false
	print("WALK OK: " + message)
	return true

func tap(action: String) -> void:
	var codes := {"interact": KEY_E, "attack": KEY_F, "dodge": KEY_SPACE}
	await key(codes[action])
	print("INPUT ", action, " room=", game.world.ruins.current_room, " stamina=", game.player.stamina, " hint=", game.world.ruins.hint)

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	actions += 1
	await create_timer(0.09).timeout
	event = InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = false
	Input.parse_input_event(event)
	await create_timer(0.09).timeout

func move_input(v: Vector2) -> void:
	# Use mapped keyboard events for movement too, not action-state shortcuts.
	var desired := {KEY_D: v.x > 0.2, KEY_A: v.x < -0.2, KEY_S: v.y > 0.2, KEY_W: v.y < -0.2}
	for code in desired:
		var down: bool = desired[code]
		if down == bool(held_keys.get(code, false)):
			continue
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		held_keys[code] = down

func walk(room: int, cell: Vector2i) -> bool:
	if not ensure(game.player.in_dungeon and game.world.ruins.current_room == room, "navigate room %d to %s" % [room, cell]):
		return false
	var ruins: KingdomRuins = game.world.ruins
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, 60, 40)
	grid.cell_size = Vector2(16, 16)
	grid.offset = ruins.ORIGINS[room]
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	for y in range(40):
		for x in range(60):
			grid.set_point_solid(Vector2i(x, y), not ruins.is_walkable(grid.get_point_position(Vector2i(x, y))))
	var start := Vector2i(((game.player.position-ruins.ORIGINS[room])/16).round())
	var end := cell*2 + Vector2i.ONE
	var path := grid.get_point_path(start, end)
	if not ensure(not path.is_empty(), "walkable input route exists"):
		return false
	for waypoint in path:
		var steps := 0
		while game.player.position.distance_to(waypoint) > 3.5:
			move_input((waypoint-game.player.position).normalized())
			await physics_frame
			walked_frames += 1
			steps += 1
			if game.player.health < 70 and game.berries > 0:
				await key(KEY_R)
			if steps > 90 or game.world.ruins.current_room != room:
				move_input(Vector2.ZERO)
				return ensure(false, "input route stalled at %s toward %s" % [game.player.position, waypoint])
	move_input(Vector2.ZERO)
	await physics_frame
	return true

func use(room: int, cell: Vector2i) -> bool:
	if not await walk(room, cell):
		return false
	await tap("interact")
	return true

func capture(title: String) -> void:
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_png(output_dir.path_join("play-" + title + ".png"))
	print("CAPTURE ", output_dir.path_join("play-" + title + ".png"), " music=", game.music.context)

func find_enemy(id: String) -> Dictionary:
	for enemy in game.world.enemies:
		if enemy.get("uid", "") == id:
			return enemy
	return {}

func fight(id: String) -> bool:
	var enemy := find_enemy(id)
	var frames := 0
	var recorded_windup := false
	while enemy.alive:
		frames += 1
		if frames > 240:
			move_input(Vector2.ZERO)
			return ensure(false, "fight stalled: " + id)
		if game.player.health < 80 and game.berries > 0:
			await key(KEY_R)
		var offset: Vector2 = enemy.position-game.player.position
		if enemy.get("mode", "") == "slam" and offset.length() < 130:
			if not recorded_windup:
				await capture("guardian-windup")
				recorded_windup = true
			move_input(-offset.normalized())
			await physics_frame
			await tap("dodge")
			await create_timer(0.2).timeout
			move_input(Vector2.ZERO)
			continue
		if offset.length() > 62:
			move_input(offset.normalized())
			await create_timer(0.08).timeout
		else:
			# One normal movement frame turns the hero toward the target.
			move_input(offset.normalized())
			await physics_frame
			move_input(Vector2.ZERO)
			await tap("attack")
			await create_timer(0.36).timeout
		if game.world.ruins.current_room != enemy.room:
			return ensure(false, "died during " + id)
	move_input(Vector2.ZERO)
	return ensure(true, "keyboard combat defeated " + id)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		output_dir = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://keyboard_walkthrough.save"
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path + suffix))
	root.add_child(game)
	await create_timer(0.15).timeout
	# Initial scenario fixture only. Everything below uses normal game inputs.
	game.player.position = game.world.FOREST_PORTAL
	game.player.camera.reset_smoothing()
	await physics_frame
	await tap("interact")
	if not ensure(game.player.in_dungeon, "E enters Ancient Ruins"):
		return
	if not await use(0, Vector2i(23, 6)):
		return
	await capture("vestibule")
	if not await use(0, Vector2i(14, 17)):
		return
	await tap("interact")
	if not await use(5, Vector2i(22, 10)):
		return
	if not await use(5, Vector2i(9, 13)):
		return
	if not await use(5, Vector2i(20, 6)):
		return
	await capture("secret")
	if not await use(5, Vector2i(2, 10)):
		return
	if not await use(0, Vector2i(27, 10)):
		return
	if not await walk(1, Vector2i(17, 10)):
		return
	if not await fight("hall_sentinel"):
		return
	await capture("gallery")
	if not await use(1, Vector2i(27, 10)):
		return
	if not await walk(2, Vector2i(15, 12)):
		return
	if not await fight("archive_sentinel"):
		return
	if not await use(2, Vector2i(14, 6)):
		return
	if not await use(2, Vector2i(10, 10)):
		return
	if not await use(2, Vector2i(15, 10)):
		return
	if not await use(2, Vector2i(20, 10)):
		return
	if not await use(2, Vector2i(15, 15)):
		return
	if not ensure("bronze" in game.world.ruins.keys, "keyboard rune solution grants bronze key"):
		return
	await capture("archive")
	await key(KEY_F5)
	var saved_position: Vector2 = game.player.position
	if not await walk(2, Vector2i(14, 13)):
		return
	await key(KEY_F9)
	if not ensure(game.player.position.distance_to(saved_position) < 8 and "bronze" in game.world.ruins.keys, "F5/F9 restores actual dungeon position and key"):
		return
	if not await use(2, Vector2i(2, 10)):
		return
	if not await use(1, Vector2i(15, 17)):
		return
	await tap("interact")
	if not await walk(3, Vector2i(15, 10)):
		return
	if not await fight("forge_left"):
		return
	if not await fight("forge_right"):
		return
	if not await use(3, Vector2i(4, 16)):
		return
	if not await use(3, Vector2i(24, 15)):
		return
	if not await use(3, Vector2i(15, 16)):
		return
	await capture("forge")
	if not await use(3, Vector2i(27, 10)):
		return
	if not await walk(4, Vector2i(16, 10)):
		return
	if not await fight("ancient_guardian"):
		return
	if not await use(4, Vector2i(15, 6)):
		return
	if not ensure(game.world.ruins.victory_claimed and game.boss_defeated, "normal keyboard play retrieves Heart of the Forest"):
		return
	if not ensure(game.player.royal_unlocked, "actual relic achievement unlocks royal appearance"):
		return
	await key(KEY_C)
	if not ensure(game.appearance_menu.visible and game.appearance_menu.buttons.royal.disabled == false, "C opens earned royal selection"):
		return
	game.appearance_menu.buttons.royal.grab_focus()
	await key(KEY_ENTER)
	await key(KEY_ESCAPE)
	if not ensure(game.player.appearance_id == "royal", "ordinary menu control equips royal reward"):
		return
	await capture("victory")
	if not await use(4, Vector2i(2, 10)):
		return
	if not await use(3, Vector2i(15, 3)):
		return
	if not await use(1, Vector2i(2, 10)):
		return
	if not await use(0, Vector2i(2, 10)):
		return
	if not ensure(not game.player.in_dungeon and game.player.position.x < 3200, "completed run returns safely to forest"):
		return
	var result := {"input_actions": actions, "movement_frames": walked_frames, "health": game.player.health, "coins": game.coins, "berries": game.berries, "music_context": game.music.context, "movement_input": "InputEventKey WASD", "dungeon": game.world.ruins.save_state()}
	var file := FileAccess.open(output_dir.path_join("keyboard-walkthrough.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(result, "\t"))
	file.close()
	print("KEYBOARD WALKTHROUGH PASSED: ", JSON.stringify(result))
	game.queue_free()
	await process_frame
	# Fixed-FPS evidence can advance simulation faster than the audio thread.
	# Drain the same asynchronous playback release as the world walkthrough.
	OS.delay_msec(350)
	await create_timer(0.3).timeout
	quit()

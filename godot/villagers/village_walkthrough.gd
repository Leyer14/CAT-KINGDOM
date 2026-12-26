extends SceneTree
## Real mapped WASD/E/J/Enter/Esc/F5/F9 events from a fresh normal spawn.
## No inventory, time, position, quest or NPC-state fixtures. Captures are real GL frames.
var game: Node2D
var output := "/tmp/village-proof"
var held: Dictionary = {}
var frames := 0
var actions := 0
var failures := 0

func check(value: bool, text: String) -> bool:
	print(("VILLAGE INPUT OK: " if value else "VILLAGE INPUT FAIL: ") + text)
	if not value:
		failures += 1
	return value

func _initialize() -> void:
	call_deferred("run")

func key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await create_timer(0.08, true, false, true).timeout
	actions += 1

func move(direction: Vector2) -> void:
	var desired := {KEY_D: direction.x > 0.2, KEY_A: direction.x < -0.2, KEY_S: direction.y > 0.2, KEY_W: direction.y < -0.2}
	for code in desired:
		if bool(held.get(code, false)) == bool(desired[code]):
			continue
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = desired[code]
		held[code] = desired[code]
		Input.parse_input_event(event)

func walk(point: Vector2) -> bool:
	var navigation: RefCounted = game.village.navigation
	var target: Vector2 = navigation.nearest(point)
	var route: PackedVector2Array = navigation.route(game.player.position, target)
	if not check(not route.is_empty(), "normal input route to %s" % target):
		return false
	for waypoint in route:
		var attempts := 0
		while game.player.position.distance_to(waypoint) > 3.0:
			move((waypoint - game.player.position).normalized())
			await physics_frame
			frames += 1
			attempts += 1
			if attempts > 100:
				move(Vector2.ZERO)
				return check(false, "WASD stalled %s toward %s" % [game.player.position, waypoint])
	move(Vector2.ZERO)
	await physics_frame
	return true

func capture(name: String) -> void:
	await create_timer(0.15, true, false, true).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(name + ".png"))
	print("VILLAGE FRAME: ", name)

func choose(command: String) -> bool:
	var panel: Control = game.village.panel
	if not check(panel.buttons.has(command) and not panel.buttons[command].disabled, "visible actionable control " + command):
		return false
	panel.buttons[command].grab_focus()
	await key(KEY_ENTER)
	return true

func talk(id: String) -> bool:
	var actor: Node2D = game.village.residents[id]
	if not await walk(actor.position + Vector2(0, 32)):
		return false
	await key(KEY_E)
	return check(paused and game.village.panel.visible and game.village.panel.selected == id, "E opens " + id + " through production input")

func gather(kind: String, desired: int) -> bool:
	var item := "wood" if kind == "tree" else "stone"
	var loops := 0
	while game.pack.count(item) < desired and loops < 8:
		loops += 1
		var target: Dictionary = {}
		var nearest := INF
		for resource in game.world.resources:
			if resource.kind != kind or not resource.alive:
				continue
			var distance: float = resource.position.distance_to(game.player.position)
			if distance < nearest and resource.position.x < 3200:
				target = resource
				nearest = distance
		if target.is_empty():
			return check(false, "live gatherable " + kind)
		var point: Vector2 = game.village.navigation.nearest(target.position + Vector2(0, 40))
		if not await walk(point):
			return false
		for attempt in range(int(target.amount)):
			await key(KEY_E)
			await create_timer(0.55).timeout
			if game.pack.count(item) >= desired:
				break
	return check(game.pack.count(item) >= desired, "actual E gathering supplies " + item)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		output = args[0]
	DirAccess.make_dir_recursive_absolute(output)
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://village-input-proof.save"
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path + suffix))
	root.add_child(game)
	await create_timer(0.2).timeout
	await key(KEY_J)
	check(paused and game.village.panel.visible and not game.village.panel.talking, "J opens journal without remote transactions")
	await capture("after-journal")
	await key(KEY_ESCAPE)
	check(not paused and not game.pause_panel.visible, "Esc closes journal without opening pause menu")
	if not await walk(Vector2(1088, 1424)):
		await finish()
		return
	await capture("after-smithy")
	await key(KEY_E)
	if not check(game.village.panel.visible and game.village.panel.selected == "borey", "smith at authored forge, E starts conversation"):
		await finish()
		return
	await capture("after-borey-dialogue")
	await choose("accept")
	await key(KEY_ESCAPE)
	if not await gather("tree", 3) or not await gather("rock", 4):
		await finish()
		return
	if not await talk("borey"):
		await finish()
		return
	var before_gold: int = game.coins
	var before_xp: int = game.xp
	await choose("claim")
	check(game.coins == before_gold + 32 and game.xp == before_xp + 18 and game.village.ledger.person("borey").stage == 1, "gathered materials complete real personal delivery")
	await capture("after-borey-reward")
	await key(KEY_ESCAPE)
	if not await gather("tree", 2) or not await gather("rock", 4):
		await finish()
		return
	if not await talk("borey"):
		await finish()
		return
	var ore: int = game.pack.count("ore")
	before_gold = game.coins
	await choose("service")
	check(game.pack.count("ore") == ore + 2 and game.coins == before_gold - 8, "normal smith service turns gathered materials into usable ore")
	check(game.village.panel.get_viewport_rect().encloses(game.village.panel.buttons.service.get_global_rect()), "keyboard-focused service remains visible on screen")
	await capture("after-smith-service")
	await key(KEY_ESCAPE)
	if not await talk("leya"):
		await finish()
		return
	await choose("accept")
	await choose("daily_accept")
	await capture("after-leya-dialogue")
	await key(KEY_ESCAPE)
	if not await talk("sova"):
		await finish()
		return
	await choose("accept")
	await choose("service")
	check(game.village.ledger.person("sova").rest_day == game.game_day and game.player.stamina == game.player.max_stamina, "tower keeper service restores stamina once per saved game day")
	await capture("after-sova-dialogue")
	await key(KEY_ESCAPE)
	# Let ordinary landmark discovery tick before comparing the saved snapshot.
	# Walking up to Sova also discovers the nearby northern lookout.
	await create_timer(0.6).timeout
	await key(KEY_F5)
	var ledger: Dictionary = game.village.ledger.snapshot()
	var inventory: Dictionary = game.pack.snapshot()
	var xp: int = game.xp
	await key(KEY_F9)
	check(game.village.ledger.snapshot() == ledger, "F5/F9 input preserves three arcs, daily, rest date and discovered lookout")
	check(game.pack.snapshot() == inventory, "F5/F9 input preserves authoritative inventory and service gold")
	check(game.xp == xp, "F5/F9 input never duplicates personal reward XP")
	await key(KEY_J)
	await capture("after-saved-journal")
	await key(KEY_ESCAPE)
	await finish()

func finish() -> void:
	move(Vector2.ZERO)
	game.queue_free()
	await create_timer(0.3, true, false, true).timeout
	print("VILLAGE INPUT: %d mapped actions, %d WASD physics frames, %d failures" % [actions, frames, failures])
	quit(1 if failures else 0)

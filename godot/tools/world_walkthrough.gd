extends SceneTree
## Input-driven navigation proof from the real starting spawn, with optional rendered frames.
## Enemies are paused to isolate navigation; smoke/AV/arsenal suites verify actual combat.
var game: Node
var held: Dictionary = {}
var frames := 0
var output := ""
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, text: String) -> bool:
	print(("WALK OK: " if ok else "WALK FAILED: ") + text)
	if not ok:
		failures += 1
	return ok

func input_direction(v: Vector2) -> void:
	var desired := {KEY_D: v.x > 0.2, KEY_A: v.x < -0.2, KEY_S: v.y > 0.2, KEY_W: v.y < -0.2}
	for code in desired:
		if bool(held.get(code, false)) == bool(desired[code]):
			continue
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = desired[code]
		Input.parse_input_event(event)
		held[code] = desired[code]

func tap(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await physics_frame
	event = InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = false
	Input.parse_input_event(event)
	await physics_frame

func navigate(destination: Vector2, title: String) -> bool:
	var world: KingdomWorld = game.world
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, 200, 200)
	grid.cell_size = Vector2(16, 16)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	for y in range(200):
		for x in range(200):
			var point := Vector2(x, y) * 16.0
			var blocked := not world.walk_grid.is_reachable(point)
			for resource in world.resources:
				if resource.alive and resource.kind in world.SOLID_RESOURCES and point.distance_to(resource.position + Vector2(0, 6)) < 24:
					blocked = true
			grid.set_point_solid(Vector2i(x, y), blocked)
	var start := Vector2i((game.player.position / 16.0).round())
	var finish := Vector2i((destination / 16.0).round())
	var path := grid.get_point_path(start, finish)
	if not check(not path.is_empty(), title + ": a connected route exists"):
		return false
	for point in path:
		var steps := 0
		while game.player.position.distance_to(point) > 3.5:
			input_direction((point - game.player.position).normalized())
			await physics_frame
			frames += 1
			steps += 1
			if steps > 60:
				input_direction(Vector2.ZERO)
				return check(false, "%s stalled at %s toward %s" % [title, game.player.position, point])
	input_direction(Vector2.ZERO)
	await physics_frame
	if not check(game.player.position.distance_to(destination) < 20, title + ": reached using WASD events without teleporting"):
		return false
	if not output.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output.path_join(title + ".png"))
	return true

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		output = args[0]
		DirAccess.make_dir_recursive_absolute(output)
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://world_walkthrough.save"
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path + suffix))
	root.add_child(game)
	await physics_frame
	await physics_frame
	# Only AI is disabled; the player still uses its normal input and physics callbacks.
	game.world.enemies.clear()
	game.player.camera.position_smoothing_enabled = false
	var world: KingdomWorld = game.world
	var stops := [
		["01-market", game.trader.position],
		["02-main-street", world.wildwood.points.smithy_door],
		["03-village-bridge", Vector2(54, 43) * 32],
		["04-frost-gate", world.biomes[0].points.west_gate],
		["05-frost-bridge", world.biomes[0].points.east_bank],
		["06-marsh-gate", world.biomes[1].points.west_gate],
		["07-marsh-shrine", world.biomes[1].points.cat_shrine],
		["08-hunters-camp", world.wildwood.points.hunters_camp],
		["09-guardian-tree", world.wildwood.points.guardian_tree],
		["10-stone-circle", world.wildwood.points.stone_circle],
		["11-south-gate", world.wildwood.points.south_gate],
		["12-lookout", world.wildwood.points.lookout],
		["13-market-return", game.trader.position],
		["14-ruins-portal", world.FOREST_PORTAL - Vector2(70, 0)],
	]
	for stop in stops:
		if not await navigate(stop[1], stop[0]):
			break
		if stop[0] == "01-market":
			await tap(KEY_E)
			check(game.story_stage == 1, "E starts the normal trader quest")
	if failures == 0:
		await tap(KEY_E)
		check(game.player.in_dungeon, "E enters the preserved Ancient Ruins")
		await tap(KEY_E)
		check(not game.player.in_dungeon, "E returns from the ruins to Wildwood")
	check(frames > 1000, "walkthrough used %d real physics frames of mapped keyboard movement" % frames)
	input_direction(Vector2.ZERO)
	game.queue_free()
	await process_frame
	# --fixed-fps runs frames faster than the separate streaming-audio thread.
	OS.delay_msec(350)
	await create_timer(0.3).timeout
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://world_walkthrough.save" + suffix))
	print("CAT KINGDOM: world walkthrough finished, %d failed" % failures)
	quit(1 if failures else 0)

extends SceneTree
## The real campaign, real field tile layers, real E/H and mouse events.
## Attaches at the documented seam so feature tests run without changing shared main.gd.
const Farm = preload("res://farm/farm_gameplay.gd")
const Rules = preload("res://farm/farm_rules.gd")
var game: Node2D
var farm: Node2D
var checks := 0
var failures := 0
var proof := ""

func check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FARM CAMPAIGN FAIL: " + description)
	else:
		print("FARM CAMPAIGN OK: " + description)

func key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
		await physics_frame

func click(button: Button) -> void:
	await process_frame
	await process_frame
	var point := root.get_final_transform() * button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	Input.parse_input_event(motion)
	await process_frame
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
		await physics_frame

func capture(file: String) -> void:
	if proof == "" or DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(proof.path_join(file + ".png"))

func _initialize() -> void:
	# Headless defaults to a 64x64 square; use the actual supported desktop aspect.
	root.size = Vector2i(1280, 720)
	if not OS.get_cmdline_user_args().is_empty():
		proof = OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(proof)
	call_deferred("run")

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://farm-campaign.save"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path + ".bak"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path + ".tmp"))
	root.add_child(game)
	await process_frame
	game.world.set_process(false)
	# Feature branch is intentionally free of shared main/world/player changes.
	game.player.position = Vector2(400, 1810)
	game.player.camera.reset_smoothing()
	await process_frame
	var details := game.world.get_node_or_null("Wildwood/Details") as TileMapLayer
	if details == null:
		check(false, "authored Wildwood is required")
		game.queue_free()
		await create_timer(0.3).timeout
		quit(1)
		return
	check(details != null, "proof uses actual authored Wildwood village, not legacy world")
	await capture("before-authored-field")
	var default_zoom: Vector2 = game.player.camera.zoom
	game.player.position = Vector2(560, 1960)
	game.player.camera.zoom = Vector2(1.7, 1.7)
	game.player.camera.offset = Vector2(0, -80)
	game.player.camera.reset_smoothing()
	await capture("before-growth-gallery-in-game")
	game.player.position = Vector2(400, 1810)
	game.player.camera.zoom = default_zoom
	game.player.camera.offset = Vector2.ZERO
	game.player.camera.reset_smoothing()
	farm = game.farm
	check(is_instance_valid(farm) and farm.name == "VillageFarm", "normal campaign owns exactly one connected farm")
	await process_frame
	await capture("after-authored-field")
	var clears := true
	if details != null:
		for cell in Rules.cells():
			clears = clears and details.get_cell_source_id(cell) == -1
	check(clears, "only decorative crops on all 44 ridges are replaced")
	check(farm._soil.size() == 44 and farm._plants.size() == 44, "farm sprites align one-to-one with authored ridges")
	var passable := true
	for cell in Rules.cells():
		passable = passable and game.world.is_walkable(Vector2(cell * 32) + Vector2(16, 16))
	check(passable, "all authored farming positions remain reachable walkable ground")
	await key(KEY_H)
	check(farm.panel.visible and paused, "H near fields opens farm ledger and pauses combat")
	# Buttons are real Controls: use mouse at their final screen positions.
	# The headless display is a fixed 64x64 dummy window. Exercise the same
	# focused button with Enter there; rendered GL proof exercises actual mouse.
	if DisplayServer.get_name() == "headless":
		farm.panel._kit.grab_focus()
		await key(KEY_ENTER)
	else:
		await click(farm.panel._kit)
	check(game.pack.snapshot().farm.kit_claimed and game.pack.count("seed_carrot") == 3, "mapped UI input claims a single starter kit into the campaign pack")
	await capture("after-farm-ledger")
	await key(KEY_ESCAPE)
	check(not farm.panel.visible and not paused and not game.pause_panel.visible, "Escape returns to the field without a second pause menu")
	game.player.position = farm.plot_position(0)
	game.player.camera.reset_smoothing()
	await key(KEY_E)
	check(game.pack.snapshot().farm.plots[0].crop == "carrot" and game.pack.count("seed_carrot") == 2, "real E plants exactly one campaign seed")
	await capture("after-seeded")
	await key(KEY_E)
	check(game.pack.snapshot().farm.plots[0].watered and game.pack.snapshot().farm.water == 7, "real E waters the planted ridge")
	# Deterministic time fixture: this is not represented as a natural wait.
	game.pack.execute("farm_tick", {"minutes": 31.0})
	await capture("after-growing")
	var before_growth: float = game.pack.snapshot().farm.plots[0].age
	farm._process(1.0)
	check(game.pack.snapshot().farm.plots[0].age >= before_growth + 2.0, "active campaign time really advances crop growth")
	await key(KEY_H)
	var pause_growth: float = game.pack.snapshot().farm.plots[0].age
	for i in range(3):
		await process_frame
	check(game.pack.snapshot().farm.plots[0].age == pause_growth, "crop growth freezes while farm ledger is paused")
	await key(KEY_H)
	game.pack.execute("farm_tick", {"minutes": 90.0})
	await capture("after-ripe")
	await key(KEY_E)
	check(game.pack.count("carrot") == 3 and game.pack.snapshot().farm.plots[0].crop == "", "real E harvests food directly into the authoritative inventory")
	await capture("after-harvest")
	var saved: Dictionary = game.pack.snapshot()
	check(game._save_game(), "campaign atomic save includes farming pack")
	game.pack.execute("farm_plant", {"plot": 0, "crop": "carrot"})
	game._load_game()
	check(game.pack.snapshot() == saved, "campaign F9 path restores crops and economy without replaying rewards")
	# All species/art stages in-game for visual review; economics were tested above.
	for item in ["wood", "stone", "ore"]:
		game.pack.execute("pickup", {"item": item, "count": 99})
	game.pack.execute("set_gold", {"count": 500})
	check(farm.perform("farm_upgrade").ok and farm.perform("farm_upgrade").ok, "both real farm upgrades consume pack resources")
	var index := 20
	for crop: String in Rules.CROPS:
		game.pack.execute("pickup", {"item": "seed_" + crop, "count": 4})
		game.pack.execute("farm_refill")
		for stage in range(4):
			game.pack.execute("farm_plant", {"plot": index, "crop": crop})
			game.pack.execute("farm_water", {"plot": index})
			index += 1
	# A validated visual fixture sets independent ages, without changing harvest logic.
	var show: Dictionary = game.pack.snapshot()
	for i in range(20, 40):
		var crop: String = show.farm.plots[i].crop
		show.farm.plots[i].age = Rules.duration(crop, 2) * float(i % 4) / 3.0 + 0.001
	game.pack.restore(show)
	game.player.position = Vector2(560, 1960)
	game.player.camera.offset = Vector2(0, -80)
	game.player.camera.zoom = Vector2(1.7, 1.7)
	game.player.camera.reset_smoothing()
	await capture("after-growth-gallery-in-game")
	await key(KEY_H)
	await capture("after-upgraded-ledger")
	await key(KEY_ESCAPE)
	game.player.position = Vector2(760, 850)
	await key(KEY_H)
	check(not farm.panel.visible and not paused and not farm.perform("farm_buy_seed", {"crop": "carrot"}).ok, "farm access is spatially restricted to actual fields")
	game.world.ruins.enter(game, 0, Vector2i(4, 10))
	check(not farm.interact() and not farm.accessible(), "dungeon interactions cannot accidentally plant or harvest village fields")
	game.queue_free()
	await create_timer(0.3).timeout
	print("FARM CAMPAIGN TEST: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)

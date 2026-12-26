extends SceneTree
## Requires the separately supplied production integration patch.
const Catalog = preload("res://villagers/catalog.gd")
var failures := 0
var checks := 0
var game: Node2D

func check(value: bool, message: String) -> bool:
	checks += 1
	if value:
		print("VILLAGE WORLD OK: " + message)
	else:
		failures += 1
		printerr("VILLAGE WORLD FAIL: " + message)
	return value

func _initialize() -> void:
	call_deferred("run")

func near(id: String) -> void:
	game.player.position = game.village.navigation.nearest(game.village.residents[id].position + Vector2(0, 32))
	game.player.camera.reset_smoothing()

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://village-world-test.save"
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path + suffix))
	root.add_child(game)
	await process_frame
	await physics_frame
	var village: Node2D = game.get_node_or_null("VillageLife")
	if not check(village != null, "production main scene installs village module"):
		game.queue_free()
		await process_frame
		quit(1)
		return
	game.set_process(false)
	game.player.set_physics_process(false)
	game.player.position = Vector2(64, 64)
	check(game.trader.sprite_frames.get_frame_texture("idle", 0).atlas.resource_path == "res://hero/mars.png" and game.story_stage == 0, "Mars art and original campaign remain unchanged")
	check(village.residents.size() == 3, "three distinct authored residents exist on the real map")
	for id in Catalog.IDS:
		var actor: CharacterBody2D = village.residents[id]
		check(actor.sprite.sprite_frames.get_animation_names().size() == 12, id + " has 4-view idle, walking and work animations")
		check(actor.sprite.sprite_frames.get_frame_texture("walk_down", 0).atlas.resource_path == "res://villagers/art/" + id + ".png", id + " uses its own original atlas")
		for hour in [7, 9, 13, 15, 19, 22]:
			var period := Catalog.schedule(id, hour * 60.0)
			var route: PackedVector2Array = village.navigation.route(actor.position, period.point)
			var safe := not route.is_empty()
			for i in range(route.size()):
				safe = safe and village.navigation.clear(route[i])
				if i > 0:
					safe = safe and route[i].distance_to(route[i - 1]) <= 16.1 and game.world.clear_terrain_between(route[i - 1], route[i])
			check(safe, "%s has obstacle-safe route to %02d:00 %s" % [id, hour, period.key])
	var smith: CharacterBody2D = village.residents.borey
	var route: PackedVector2Array = village.navigation.route(smith.position, Vector2(848, 1120))
	if route.size() > 5:
		var obstacle := {"position": route[route.size() / 2] - Vector2(0, 6), "alive": true, "kind": "rock", "amount": 1, "respawn": 0.0}
		game.world.resources.append(obstacle)
		var replanned: PackedVector2Array = village.navigation.route(smith.position, Vector2(848, 1120))
		var avoids := not replanned.is_empty()
		for point in replanned:
			avoids = avoids and point.distance_to(obstacle.position + Vector2(0, 6)) >= 24
		check(avoids, "A* replans around newly solid harvestable resources")
		game.world.resources.erase(obstacle)
	# Exercise full day transitions through the actual CharacterBody physics loop.
	Engine.time_scale = 6.0
	for hour in [13, 15, 19, 22, 7, 9]:
		game.game_minutes = hour * 60.0
		var safe := true
		var arrived := false
		for frame in range(1600):
			var previous: Dictionary = {}
			for id in Catalog.IDS:
				previous[id] = village.residents[id].position
			await physics_frame
			arrived = true
			for id in Catalog.IDS:
				var actor: CharacterBody2D = village.residents[id]
				safe = safe and village.navigation.clear(actor.position) and actor.position.distance_to(previous[id]) < 8.0
				arrived = arrived and actor.arrived
			if arrived:
				break
		check(safe, "physics respects terrain/resources, no teleports at %02d:00" % hour)
		check(arrived, "all residents walk to their %02d:00 destinations" % hour)
	Engine.time_scale = 1.0
	for item in ["wood", "stone", "herb", "berry", "ore", "crystal"]:
		game.pack.execute("pickup", {"item": item, "count": 20})
	game.coins = 100
	near("borey")
	check(village.interact() and paused and village.panel.visible, "E seam opens nearby resident dialogue and pauses game")
	await process_frame
	check(village.panel.get_viewport_rect().encloses(village.panel._window.get_global_rect()), "conversation window fits the logical canvas without clipped controls")
	check(village.panel.find_child("VillageScroll", true, false).follow_focus, "scrolling journal follows keyboard focus")
	var result: Dictionary = village.perform("borey", "accept")
	check(result.ok, "real dialogue accepts personal quest")
	var before_xp: int = game.xp
	var before_gold: int = game.coins
	result = village.perform("borey", "claim")
	check(result.ok and game.xp == before_xp + 18 and game.coins == before_gold + 32, "real dialogue pays exactly one authoritative reward")
	var before_ore: int = game.pack.count("ore")
	await village.panel._perform("service")
	await process_frame
	await process_frame
	check(game.pack.count("ore") == before_ore + 2 and village.panel.get_viewport_rect().encloses(village.panel.buttons.service.get_global_rect()), "rebuilt dialogue scrolls its focused service control into view")
	village.perform("borey", "daily_accept")
	village.perform("borey", "daily_claim")
	var expected: Dictionary = village.ledger.snapshot()
	var bag: Dictionary = game.pack.snapshot()
	var expected_xp: int = game.xp
	var positions: Dictionary = {}
	for id in Catalog.IDS:
		positions[id] = village.residents[id].position
	village.close()
	game._load_game()
	check(village.ledger.snapshot() == expected and game.pack.snapshot() == bag and game.xp == expected_xp, "production F5/F9 save seam restores quests, inventory and XP without duplicates")
	var same_positions := true
	for id in Catalog.IDS:
		same_positions = same_positions and village.residents[id].position.distance_to(positions[id]) < 1.0
	check(same_positions, "resident positions round-trip on valid ground")
	near("borey")
	village.interact()
	result = village.perform("borey", "daily_claim")
	check(not result.ok and game.coins == int(bag.gold) and game.xp == expected_xp, "reloading completed daily never pays again")
	village.close()
	# Deliberately unwritable save target: command and its applied effects roll back.
	game.save_path = "user://missing-directory/no-save.cfg"
	near("leya")
	village.interact()
	village.perform("leya", "accept")
	# Acceptance itself also fails to persist and must return to unaccepted.
	check(not village.ledger.person("leya").accepted, "save I/O failure rolls back accepted status")
	game.save_path = "user://village-world-test.save"
	village.perform("leya", "accept")
	game.save_path = "user://missing-directory/no-save.cfg"
	game.pack.execute("farm_kit")
	game.pack.execute("farm_plant", {"plot": 0, "crop": "carrot"})
	game.pack.execute("farm_water", {"plot": 0})
	game.farm._minutes = 7.0
	before_xp = game.xp
	bag = game.pack.snapshot()
	bag.farm.plots[0].age = 7.0
	result = village.perform("leya", "claim")
	check(not result.ok and game.pack.snapshot() == bag and game.xp == before_xp and village.ledger.person("leya").stage == 0, "save I/O failure rolls back reward, materials and XP")
	check(float(game.pack.snapshot().farm.plots[0].age) == 7.0 and game.farm._minutes == 0.0, "failed village exchange preserves unrelated pending crop growth")
	game.save_path = "user://village-world-test.save"
	village.close()
	# Old saves and malformed module data cannot corrupt campaign inventory.
	var cfg := ConfigFile.new()
	village.restore_from_config(cfg)
	check(village.ledger.person("borey").stage == 0 and village.last_restore_valid, "old save without villagers migrates to an empty journal")
	cfg.set_value("villagers", "ledger", {"version": 999})
	cfg.set_value("villagers", "positions", {"borey": Vector2(NAN, INF), "sova": "bad"})
	bag = game.pack.snapshot()
	village.restore_from_config(cfg)
	check(not village.last_restore_valid and game.pack.snapshot() == bag and village.navigation.clear(smith.position), "malformed module data repairs safely without touching inventory")
	game.player.in_dungeon = true
	check(not village.interact(), "cannot speak to overworld NPCs from dungeon")
	game.player.in_dungeon = false
	var stage: int = game.story_stage
	game.player.position = game.trader.position + Vector2(0, 30)
	game._on_gather_requested()
	check(game.story_stage == stage + 1 and not village.panel.visible, "Mars E interaction still runs independently")
	# A fixed-fps headless run can finish faster than the threaded Ogg mixer.
	# Stop voices while the scene still exists and let that mixer release playback.
	for voice in game.music.voices:
		voice.stop()
		voice.stream = null
	game.music.streams.clear()
	OS.delay_msec(100)
	game.queue_free()
	await create_timer(0.3).timeout
	print("VILLAGE WORLD: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

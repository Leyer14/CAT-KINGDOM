extends SceneTree
## Test the integrated starting world, not an isolated art demonstration.
const SAVE := "user://world_integration_test.save"
var failures := 0
var game: Node

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, text: String) -> void:
	if ok:
		print("WORLD INTEGRATION OK: " + text)
	else:
		failures += 1
		printerr("WORLD INTEGRATION FAILED: " + text)

func run() -> void:
	DirAccess.remove_absolute(SAVE)
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = SAVE
	root.add_child(game)
	await physics_frame
	await physics_frame
	game.set_process(false)
	var world: KingdomWorld = game.world
	check(world.map_loaded and world.wildwood != null, "main scene uses the original starting world")
	check(world.get_node_or_null("Kenney_Forest_Canopy") == null and world.get_node_or_null("Village_Crowns") == null, "legacy tile layers and their physics are not loaded")
	check(world.get_node_or_null("Wildwood/Overhead") != null, "tree crowns draw above the hero")
	check(world.get_spawn_point() == world.VILLAGE_SPAWN and game.trader.position == Vector2(920, 900), "hero and trader retain their gameplay coordinates")
	for place: String in world.wildwood.points:
		check(world.walk_grid.is_reachable(world.wildwood.points[place]), "village route reaches " + place)
	check(world.biomes.size() == 2 and world.ruins.rooms.size() == 6, "both biomes and all six ruins rooms remain")
	var safe := true
	for enemy in world.enemies:
		if not enemy.get("ruins", false):
			safe = safe and not world.is_village_safe(enemy.position)
	check(safe, "no generated overworld enemy spawns in the village")
	check(world.is_village_safe(game.trader.position) and world.is_village_safe(world.VILLAGE_SPAWN), "market and spawn are protected")
	check(not world.is_village_safe(world.FOREST_PORTAL) and not world.is_village_safe(world.biomes[0].points.west_gate), "combat zones stay outside the sanctuary")

	var old_enemy := {"position": world.VILLAGE_SPAWN, "kind": "wolf", "hp": 31, "max_hp": 65, "alive": true, "respawn": 0.0}
	world.enemies.append(old_enemy)
	world.settle_entities()
	check(not world.is_village_safe(old_enemy.position) and world.walk_grid.is_reachable(old_enemy.position) and old_enemy.hp == 31, "settling a pre-Wildwood enemy preserves HP and moves it outside the village")
	world.enemies.clear()
	world.resources.clear()
	world.refresh_resources()
	await physics_frame

	# Find a terrain-clear crossing of the eastern edge, then drive an enemy toward the village.
	var tested_border := false
	for y in range(512, 1984, 32):
		var start := Vector2(world.VILLAGE_SAFE.end.x + 32, y)
		if not world.is_walkable(start) or not world.clear_terrain_between(start, start - Vector2(96, 0)):
			continue
		var enemy := {"position": start, "kind": "wolf"}
		world.move_enemy(enemy, Vector2(-160, 0))
		check(enemy.position.x >= world.VILLAGE_SAFE.end.x and not world.is_village_safe(enemy.position), "a chasing enemy cannot cross into the sanctuary, even in one large step")
		tested_border = true
		break
	check(tested_border, "sanctuary movement fixture crosses real open terrain")

	var tested_resource := false
	for y in range(1376, 1632, 16):
		if tested_resource:
			break
		for x in range(2080, 2880, 16):
			var start := Vector2(x, y)
			if not world.is_walkable(start) or not world.is_walkable(start + Vector2(200, 0)) or not world.clear_terrain_between(start, start + Vector2(200, 0)):
				continue
			var tree := {"position": start + Vector2(64, -6), "kind": "tree", "amount": 1, "alive": true, "respawn": 0.0}
			world.resources.append(tree)
			var enemy := {"position": start, "kind": "wolf"}
			world.move_enemy(enemy, Vector2(200, 0))
			check(enemy.position.x < start.x + 64, "harvestable tree trunks stop enemies as well as the hero")
			tree.alive = false
			world.move_enemy(enemy, Vector2(144, 0))
			check(enemy.position.x > start.x + 160, "harvesting releases the resource collision for enemies")
			tested_resource = true
			break
	check(tested_resource, "resource movement fixture lies on open terrain")
	world.resources.clear()

	var image := world.wildwood.map_texture.get_image()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/biomes/wildwood.json"))
	var matches := image.get_size() == Vector2i(100, 100)
	for y in range(100):
		for x in range(100):
			matches = matches and image.get_pixel(x, y).is_equal_approx(world.wildwood.MAP_COLORS[data.map[y][x]])
	check(matches, "minimap terrain, water, bridges and buildings use the authored map data")
	image = null
	print("CAT KINGDOM: integrated world tests finished, %d failed" % failures)
	game.queue_free()
	await process_frame
	OS.delay_msec(350)
	await create_timer(0.3).timeout
	DirAccess.remove_absolute(SAVE)
	quit(1 if failures else 0)

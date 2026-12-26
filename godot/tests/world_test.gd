extends SceneTree
## Biome art, collision and walkability. Movement checks drive the real hero through real physics.
const SAVE_PATH := "user://world_test.save"
var failures := 0
var game: Node


func _check(condition: bool, message: String) -> void:
	if condition:
		print("TEST OK: " + message)
	else:
		failures += 1
		printerr("TEST FAILED: " + message)


func _initialize() -> void:
	call_deferred("_run_tests")


## Hold a direction for `frames` physics ticks and report where the hero ends up.
func _walk(from: Vector2, action: String, frames: int, dodge := false) -> Vector2:
	game.player.position = from
	game.player.stamina = 100.0
	await physics_frame
	Input.action_press(action)
	for i in range(frames):
		await physics_frame
		if dodge and i == 5:
			game.player.dodge_cooldown = 0.0
			game.player.do_dodge()
	Input.action_release(action)
	await physics_frame
	return game.player.position


func _run_tests() -> void:
	DirAccess.remove_absolute(SAVE_PATH)
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.save_path = SAVE_PATH
	root.add_child(game)
	await physics_frame
	await physics_frame
	var world: KingdomWorld = game.world
	_check_biomes(world)
	_check_entities(world)
	_check_grid_matches_physics(world)
	world.enemies.clear()
	world.resources.clear()
	world.refresh_resources()
	await _check_movement(world)
	_check_enemy_steps(world)
	await _check_old_save()
	DirAccess.remove_absolute(SAVE_PATH)
	print("CAT KINGDOM: world tests finished, %d failed" % failures)
	game.queue_free()
	# Let streaming Ogg voices leave the mixer after scene teardown.
	await create_timer(0.3).timeout
	quit(1 if failures > 0 else 0)


func _check_biomes(world: KingdomWorld) -> void:
	_check(world.biomes.size() == 2, "both biomes load")
	var textures := {}
	for biome in world.biomes:
		var props := biome.get_node("Props") as TileMapLayer
		var source := props.tile_set.get_source(0) as TileSetAtlasSource
		textures[source.texture.resource_path] = true
		_check((biome.get_node("Ground") as TileMapLayer).get_used_cells().size() > 900, biome.id + " has its own tiled ground")
		_check((biome.get_node("Liquid") as TileMapLayer).get_used_cells().size() > 60 and props.get_used_cells().size() > 60, biome.id + " has water and props")
		_check(source.get_tile_animation_frames_count(Vector2i(0, 10)) == 4, biome.id + " water is animated")
		for point_name: String in biome.points:
			_check(world.walk_grid.is_reachable(biome.points[point_name]), "%s: %s is reachable from the village" % [biome.id, point_name])
	_check(textures.size() == 2, "biomes do not share a tileset")
	_check(world.walk_grid.is_reachable(world.FOREST_PORTAL + Vector2(-70, 0)), "ruins portal is reachable from the village")
	_check(world.walk_grid.is_reachable(game.trader.position), "trader can be reached")


func _check_entities(world: KingdomWorld) -> void:
	var stuck := 0
	for enemy in world.enemies:
		if enemy.position.x < 3200.0 and not world.walk_grid.is_reachable(enemy.position):
			stuck += 1
	for node in world.resources:
		if not world.walk_grid.has_room(Vector2i((node.position / 16.0).round())):
			stuck += 1
	_check(stuck == 0, "every enemy and resource stands on open, reachable ground")
	_check(world.walk_grid.is_reachable(world.get_spawn_point()), "hero spawns on open ground")


## Wherever the grid says "walkable", the hero's body must fit without touching a tile shape.
func _check_grid_matches_physics(world: KingdomWorld) -> void:
	var space := world.get_world_2d().direct_space_state
	var query := PhysicsShapeQueryParameters2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = 9.5
	capsule.height = 21.0
	query.shape = capsule
	query.collision_mask = 1
	var excluded: Array[RID] = [game.player.get_rid()]
	for body in world.resource_bodies.get_children():
		excluded.append(body.get_rid())
	query.exclude = excluded
	var checked := 0
	var conflicts: Array[Vector2] = []
	for y in range(2, 199):
		for x in range(2, 199):
			var position := Vector2(x, y) * 16.0
			if not world.walk_grid.is_reachable(position):
				continue
			checked += 1
			query.transform = Transform2D(0.0, position)
			if not space.intersect_shape(query, 1).is_empty():
				conflicts.append(position)
	_check(checked > 10000 and conflicts.is_empty(), "walk grid agrees with physics at %d points %s" % [checked, conflicts.slice(0, 4)])


func _check_movement(world: KingdomWorld) -> void:
	var frost := world.biomes[0]
	var marsh := world.biomes[1]
	var end := await _walk(Vector2(77 * 32, 28 * 32), "move_right", 110)
	_check(end.x > 84 * 32, "hero crosses the Frost Grove bridge")
	end = await _walk(Vector2(83 * 32, 75 * 32), "move_right", 120)
	_check(end.x > 90 * 32, "hero crosses the Ember Marsh bridge")
	# Same rivers, away from the bridges.
	end = await _walk(frost.points.west_gate + Vector2(13 * 32, 1.5 * 32), "move_right", 150)
	_check(end.x < 82 * 32, "Frost Grove river stops the hero")
	end = await _walk(Vector2(82 * 32, 71.5 * 32), "move_right", 150)
	_check(end.x < 88 * 32, "Ember Marsh channel stops the hero")
	var start: Vector2 = world.walk_grid.nearest_reachable(Vector2(79 * 32, 24 * 32))
	end = await _walk(start, "move_right", 60, true)
	_check(end.x < 82 * 32, "dodging does not tunnel through water")
	end = await _walk(marsh.points.cat_shrine, "move_up", 60)
	_check(end.y > 60.5 * 32, "cat idol is solid")
	end = await _walk(Vector2(27 * 32, 41 * 32), "move_up", 60)
	_check(end.y > 39 * 32, "village house is solid where it is drawn")
	end = await _walk(Vector2(23.5 * 32, 31 * 32), "move_down", 60)
	_check(end.y > 36 * 32, "old misplaced invisible wall beside the house is gone")
	end = await _walk(Vector2(30 * 32, 26.5 * 32), "move_right", 90)
	_check(end.x < 34 * 32, "village lake is solid")


func _check_enemy_steps(world: KingdomWorld) -> void:
	var enemy := {"position": Vector2(77 * 32, 24 * 32), "kind": "wolf"}
	enemy.position = world.walk_grid.nearest_reachable(enemy.position)
	var clean := true
	for i in range(600):
		world.move_enemy(enemy, Vector2.RIGHT * 1.5)
		clean = clean and world.is_walkable(enemy.position)
	_check(clean and enemy.position.x < 82 * 32, "a chasing enemy stops at the river")


## A save from before this map must not leave anyone inside a wall or in water.
func _check_old_save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("player", "position", Vector2(83 * 32, 17 * 32))
	cfg.set_value("inventory", "wood", 7)
	cfg.set_value("world", "resources", [{"position": Vector2(83 * 32, 16 * 32), "kind": "crystal", "amount": 2, "alive": true, "respawn": 0.0}])
	cfg.set_value("world", "enemies", [{"position": Vector2(27 * 32, 36 * 32), "kind": "wolf", "hp": 65, "max_hp": 65, "alive": true, "respawn": 0.0}])
	cfg.save(SAVE_PATH)
	game.queue_free()
	await process_frame
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.save_path = SAVE_PATH
	root.add_child(game)
	await physics_frame
	var grid: KingdomWalkGrid = game.world.walk_grid
	_check(game.wood == 7 and grid.is_reachable(game.player.position), "old save keeps progress and frees the hero from the lake")
	_check(grid.is_reachable(game.world.resources[0].position) and grid.is_reachable(game.world.enemies[0].position), "old save entities move to open ground")

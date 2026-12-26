extends SceneTree
## Starting village and Wildwood map: assets, walkability, physics agreement and real hero movement.
## Builds the module next to both biomes on its own, so it passes before and after world.gd uses it.
const CELL := 32.0
var failures := 0
var wildwood: KingdomWildwood
var grid := KingdomWalkGrid.new()
var hero: KingdomPlayer
var stage: Node2D


func _check(condition: bool, message: String) -> void:
	if condition:
		print("TEST OK: " + message)
	else:
		failures += 1
		printerr("TEST FAILED: " + message)


func _initialize() -> void:
	call_deferred("_run_tests")


## Hold a direction for `frames` physics ticks from a cell position; returns the final cell position.
func _walk(from: Vector2, action: String, frames: int, dodge := false) -> Vector2:
	hero.position = from * CELL
	hero.stamina = 100.0
	await physics_frame
	Input.action_press(action)
	for i in range(frames):
		await physics_frame
		if dodge and i == 5:
			hero.dodge_cooldown = 0.0
			hero.do_dodge()
	Input.action_release(action)
	await physics_frame
	return hero.position / CELL


func _run_tests() -> void:
	stage = Node2D.new()
	root.add_child(stage)
	wildwood = KingdomWildwood.create()
	_check(wildwood != null, "wildwood assets load")
	if wildwood == null:
		quit(1)
		return
	stage.add_child(wildwood)
	wildwood.apply_to(grid)
	var biomes: Array[KingdomBiome] = []
	for biome_id in KingdomWorld.BIOME_IDS:
		var biome := KingdomBiome.create(biome_id)
		biomes.append(biome)
		stage.add_child(biome)
		for y in range(biome.origin.y * 2, (biome.origin.y + biome.size.y) * 2):
			for x in range(biome.origin.x * 2, (biome.origin.x + biome.size.x) * 2):
				if biome.is_solid(Vector2i(x, y)):
					grid.block(Vector2i(x, y))
	grid.flood_from(KingdomWorld.VILLAGE_SPAWN)
	hero = KingdomPlayer.new()
	stage.add_child(hero)
	await physics_frame
	await physics_frame
	_check_map(biomes)
	_check_routes(biomes)
	_check_grid_matches_physics()
	await _check_movement()
	_check_lights()
	print("CAT KINGDOM: wildwood tests finished, %d failed" % failures)
	stage.queue_free()
	await create_timer(0.2).timeout
	quit(1 if failures > 0 else 0)


func _check_map(biomes: Array[KingdomBiome]) -> void:
	var covered := {}
	for layer_name in ["Ground", "Meadow", "Floor", "Soil", "Path", "Plaza"]:
		for cell in (wildwood.get_node(layer_name) as TileMapLayer).get_used_cells():
			covered[cell] = true
	_check(covered.size() == 10000, "terrain covers all 100x100 cells")
	var props := wildwood.get_node("Props") as TileMapLayer
	_check(props.get_used_cells().size() > 900, "%d solid prop tiles are placed" % props.get_used_cells().size())
	var source := props.tile_set.get_source(0) as TileSetAtlasSource
	_check(source.texture.resource_path == "res://assets/biomes/wildwood.png", "village uses its own atlas")
	var animated := 0
	for i in range(source.get_tiles_count()):
		animated += int(source.get_tile_animation_frames_count(source.get_tile_id(i)) == 4)
	_check(animated > 100, "%d tiles are animated" % animated)
	var below := true
	for layer_name in ["Ground", "Path", "Plaza", "Liquid", "Cliff", "Bridge"]:
		below = below and (wildwood.get_node(layer_name) as TileMapLayer).z_index < KingdomBiome.LAYER_Z.Ground
	_check(below, "terrain lies under both biomes")
	var intruding := 0
	for cell in props.get_used_cells():
		for biome in biomes:
			intruding += int(biome.contains(Vector2(cell) * CELL + Vector2(16, 16)))
	_check(intruding == 0, "no village or forest prop stands inside another biome")


func _check_routes(biomes: Array[KingdomBiome]) -> void:
	_check(wildwood.points.hero_spawn == KingdomWorld.VILLAGE_SPAWN and grid.is_reachable(KingdomWorld.VILLAGE_SPAWN), "hero spawn is unchanged and open")
	_check(wildwood.points.trader == Vector2(920, 900) and grid.is_reachable(Vector2(920, 900)), "trader place is unchanged and open")
	_check(grid.is_reachable(KingdomWorld.FOREST_PORTAL + Vector2(-70, 0)), "ruins portal is reachable from the village")
	for point_name: String in wildwood.points:
		_check(grid.is_reachable(wildwood.points[point_name]), "%s is reachable" % point_name)
	for biome in biomes:
		for point_name: String in biome.points:
			_check(grid.is_reachable(biome.points[point_name]), "%s: %s is reachable" % [biome.id, point_name])


## Wherever the grid says "reachable", the hero's body must fit without touching a tile shape.
func _check_grid_matches_physics() -> void:
	var query := PhysicsShapeQueryParameters2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = 9.5
	capsule.height = 21.0
	query.shape = capsule
	query.collision_mask = 1
	query.exclude = [hero.get_rid()]
	var space := stage.get_world_2d().direct_space_state
	var checked := 0
	var roomy := 0
	var conflicts: Array[Vector2] = []
	var phantom: Array[Vector2] = []
	for y in range(2, 199):
		for x in range(2, 199):
			var position := Vector2(x, y) * 16.0
			if grid.is_reachable(position):
				checked += 1
				roomy += int(grid.has_room(Vector2i(x, y)))
				query.transform = Transform2D(0.0, position)
				if not space.intersect_shape(query, 1).is_empty():
					conflicts.append(position)
			# The reverse: a half tile marked solid must hold a real shape.
			if wildwood.is_solid(Vector2i(x, y)):
				var point := PhysicsPointQueryParameters2D.new()
				var found := false
				for offset: Vector2 in [Vector2(8, 8), Vector2(2, 2), Vector2(14, 2), Vector2(2, 14), Vector2(14, 14)]:
					point.position = position + offset
					found = found or not space.intersect_point(point, 1).is_empty()
				if not found:
					phantom.append(position)
	_check(checked > 15000 and conflicts.is_empty(), "walk grid agrees with physics at %d points %s" % [checked, conflicts.slice(0, 4)])
	_check(phantom.is_empty(), "no invisible walls on the walk grid %s" % str(phantom.slice(0, 4)))
	_check(roomy > 3000, "%d roomy points remain for resources" % roomy)


func _check_movement() -> void:
	var end := await _walk(Vector2(43.5, 43), "move_right", 110)
	_check(end.x > 51.5, "hero crosses the village bridge")
	end = await _walk(Vector2(39.5, 77), "move_right", 110)
	_check(end.x > 48.0, "hero crosses the forest bridge")
	end = await _walk(Vector2(44, 47.5), "move_right", 120)
	_check(end.x < 48.0, "river stops the hero away from bridges")
	end = await _walk(Vector2(44, 47.5), "move_right", 60, true)
	_check(end.x < 48.0, "dodging does not tunnel through the river")
	end = await _walk(Vector2(30, 26.5), "move_right", 90)
	_check(end.x < 34.0, "lake shore stops the hero")
	end = await _walk(Vector2(24.5, 12), "move_up", 90)
	_check(end.y < 6.5, "stairs lead up the northern ledge")
	end = await _walk(Vector2(29.5, 5), "move_down", 90)
	_check(end.y < 8.1, "the ledge cannot be walked off")
	end = await _walk(Vector2(15.5, 76), "move_up", 80)
	_check(end.y < 71.0, "stairs lead up to the stone circle")
	end = await _walk(Vector2(27, 41.5), "move_up", 60)
	_check(end.y > 39.0, "house wall is solid where it is drawn")
	end = await _walk(Vector2(23.5, 31), "move_down", 110)
	_check(end.y > 40.0, "the lane from the square to the main street is open")
	end = await _walk(Vector2(30.5, 52), "move_down", 60)
	_check(end.y > 56.0, "hero walks through the south gate")


func _check_lights() -> void:
	wildwood.set_night(0.0)
	var day: float = wildwood._glows[0].modulate.a
	wildwood.set_night(1.0)
	_check(wildwood._glows.size() > 30 and wildwood._glows[0].modulate.a > day * 3.0, "%d lamps and windows brighten at night" % wildwood._glows.size())
	_check(wildwood.map_texture.get_size() == Vector2(100, 100), "minimap picture matches the map")

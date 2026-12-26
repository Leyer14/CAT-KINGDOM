extends Node2D
class_name KingdomWorld
const WORLD_SIZE := Vector2(6400, 3200)
const FOREST_PORTAL := Vector2(3100, 500)
const DUNGEON_PORTAL := Vector2(3480, 500)
const ATLAS_COLUMNS := 57
const ATLAS_ROWS := 31
var resources: Array[Dictionary] = []
var enemies: Array[Dictionary] = []
var structures: Array[Dictionary] = []
var map_loaded := false
var dungeon_loaded := false
var atlas_tile_set: TileSet
var original_atlas: Texture2D
var animation_time := 0.0
const FOREST_SIZE := 3200.0
const DUNGEON_ROOM := Rect2(3450, 280, 620, 464)
const VILLAGE_SPAWN := Vector2(760, 850)
const BIOME_IDS: Array[String] = ["frost_grove", "ember_marsh"]
const RESOURCE_COLUMNS := {"tree": 0, "rock": 1, "berry": 2, "herb": 3, "crystal": 4}
const RESOURCE_SPRITE := Vector2(32, 48)
const SOLID_RESOURCES: Array[String] = ["tree", "rock", "crystal"]
var biomes: Array[KingdomBiome] = []
var walk_grid := KingdomWalkGrid.new()
var spawn_point := VILLAGE_SPAWN
var resource_atlas: Texture2D
var resource_bodies: Node2D
func _ready() -> void:
	original_atlas = load("res://assets/vendor/original/cat-kingdom-atlas.svg") as Texture2D
	resource_atlas = load("res://assets/biomes/resources.png") as Texture2D
	resource_bodies = Node2D.new()
	resource_bodies.name = "ResourceBodies"
	add_child(resource_bodies)
	_build_biomes()
	_build_kenney_map()
	_build_dungeon_map()
	walk_grid.flood_from(VILLAGE_SPAWN)
	spawn_point = walk_grid.nearest_reachable(VILLAGE_SPAWN)
	_generate_world_entities()
	settle_entities()
func _build_biomes() -> void:
	for biome_id in BIOME_IDS:
		var biome := KingdomBiome.create(biome_id)
		if biome == null:
			continue
		biomes.append(biome)
		add_child(biome)
		for y in range(biome.origin.y * 2, (biome.origin.y + biome.size.y) * 2):
			for x in range(biome.origin.x * 2, (biome.origin.x + biome.size.x) * 2):
				if biome.is_solid(Vector2i(x, y)):
					walk_grid.block(Vector2i(x, y))
				if biome.is_road(Vector2i(x, y)):
					walk_grid.mark_road(Vector2i(x, y))
func _make_kenney_tile_set(atlas_texture: Texture2D) -> TileSet:
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(16, 16)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = atlas_texture
	atlas.texture_region_size = Vector2i(16, 16)
	atlas.separation = Vector2i(1, 1)
	atlas.margins = Vector2i.ZERO
	for y in range(ATLAS_ROWS):
		for x in range(ATLAS_COLUMNS):
			atlas.create_tile(Vector2i(x, y))
	tile_set.add_source(atlas, 0)
	return tile_set
func _make_forest_layer(layer_name: String, tile_set: TileSet, layer_z: int) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = tile_set
	layer.scale = Vector2(2, 2)
	layer.z_index = layer_z
	add_child(layer)
	return layer
## Give a placed village or forest tile its collision shape and block it on the walk grid.
func _block_tile(tile_set: TileSet, cell: Vector2i, coords: Vector2i) -> void:
	var tile := (tile_set.get_source(0) as TileSetAtlasSource).get_tile_data(coords, 0)
	if tile.get_collision_polygons_count(0) == 0:
		tile.add_collision_polygon(0)
		tile.set_collision_polygon_points(0, 0, KenneyCollision.polygon(coords))
	walk_grid.block_cell(cell)
func _build_kenney_map() -> void:
	var atlas_texture := load("res://assets/vendor/kenney/roguelikeSheet_transparent.png") as Texture2D
	var map_file := FileAccess.open("res://assets/vendor/kenney/sample_map.json", FileAccess.READ)
	if atlas_texture == null or map_file == null:
		push_warning("Kenney atlas/map not found; using fallback world renderer.")
		return
	var parsed: Variant = JSON.parse_string(map_file.get_as_text())
	if not parsed is Dictionary:
		push_error("Kenney sample map JSON is invalid.")
		return
	atlas_tile_set = _make_kenney_tile_set(atlas_texture)
	var forest_tile_set := _make_kenney_tile_set(atlas_texture)
	forest_tile_set.add_physics_layer()
	forest_tile_set.set_physics_layer_collision_layer(0, 1)
	forest_tile_set.set_physics_layer_collision_mask(0, 0)
	var village_crowns := _make_forest_layer("Village_Crowns", forest_tile_set, 3)
	var map_width: int = int(parsed.width)
	var layers: Array = parsed.layers
	for layer_index in range(layers.size()):
		var layer_info: Dictionary = layers[layer_index]
		# Terrain lies under the biome layers, which start at z -9.
		var map_layer := _make_forest_layer(String(layer_info.name).replace("/", "_"), forest_tile_set, -14 + layer_index)
		var cells: Array = layer_info.data
		for i in range(cells.size()):
			var gid := int(cells[i])
			if gid <= 0:
				continue
			var atlas_index := gid - 1
			var atlas_coords := Vector2i(atlas_index % ATLAS_COLUMNS, int(atlas_index / ATLAS_COLUMNS))
			var cell := Vector2i(i % map_width, int(i / map_width))
			if atlas_coords in KenneyCollision.CROWNS:
				village_crowns.set_cell(cell, 0, atlas_coords)
				continue
			map_layer.set_cell(cell, 0, atlas_coords)
			if KenneyCollision.is_solid(layer_index, atlas_coords):
				_block_tile(forest_tile_set, cell, atlas_coords)
	map_loaded = true
	_populate_forest(forest_tile_set)
func _populate_forest(forest_tile_set: TileSet) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 270126
	var forest := _make_forest_layer("Kenney_Forest_Canopy", forest_tile_set, -5)
	var crowns := _make_forest_layer("Kenney_Forest_Crowns", forest_tile_set, 3)
	var occupied: Array[Vector2i] = []
	for i in range(420):
		var cell := Vector2i(rng.randi_range(2, 98), rng.randi_range(2, 98))
		if Rect2i(0, 0, 62, 62).has_point(cell) or _biome_near(cell, 2):
			continue
		var too_close := false
		for other in occupied:
			if other.distance_to(cell) < 3.0:
				too_close = true
				break
		if too_close:
			continue
		occupied.append(cell)
		var tree_column: int = [13, 16][rng.randi_range(0, 1)]
		crowns.set_cell(cell + Vector2i(0, -1), 0, Vector2i(tree_column, 10))
		forest.set_cell(cell, 0, Vector2i(tree_column, 11))
		_block_tile(forest_tile_set, cell, Vector2i(tree_column, 11))
	for i in range(260):
		var cell := Vector2i(rng.randi_range(2, 97), rng.randi_range(2, 97))
		if Rect2i(0, 0, 62, 62).has_point(cell) or _biome_near(cell, 1) or occupied.has(cell):
			continue
		forest.set_cell(cell, 0, [Vector2i(28, 9), Vector2i(29, 9), Vector2i(22, 10)][rng.randi_range(0, 2)])
func _biome_near(cell: Vector2i, margin: int) -> bool:
	for biome in biomes:
		if biome.is_near(cell, margin):
			return true
	return false
func _build_dungeon_map() -> void:
	if atlas_tile_set == null:
		return
	var map_file := FileAccess.open("res://assets/vendor/kenney/sample_indoor.json", FileAccess.READ)
	if map_file == null:
		push_warning("Kenney indoor map not found.")
		return
	var parsed: Variant = JSON.parse_string(map_file.get_as_text())
	if not parsed is Dictionary:
		push_error("Kenney indoor map JSON is invalid.")
		return
	var backdrop := Polygon2D.new()
	backdrop.name = "Dungeon_Backdrop"
	backdrop.position = Vector2(3200, 0)
	backdrop.polygon = PackedVector2Array([Vector2.ZERO, Vector2(3200, 0), Vector2(3200, 3200), Vector2(0, 3200)])
	backdrop.color = Color("#202b2d")
	backdrop.z_index = -20
	add_child(backdrop)
	var map_width: int = int(parsed.width)
	var layers: Array = parsed.layers
	for layer_index in range(layers.size()):
		var layer_info: Dictionary = layers[layer_index]
		var map_layer := TileMapLayer.new()
		map_layer.name = "Dungeon_" + String(layer_info.name).replace("/", "_")
		map_layer.tile_set = atlas_tile_set
		map_layer.position = Vector2(3200, 0)
		map_layer.scale = Vector2(2, 2)
		map_layer.z_index = -10 + layer_index
		add_child(map_layer)
		var cells: Array = layer_info.data
		for i in range(cells.size()):
			var gid := int(cells[i])
			if gid <= 0:
				continue
			var atlas_index := gid - 1
			var atlas_coords := Vector2i(atlas_index % ATLAS_COLUMNS, int(atlas_index / ATLAS_COLUMNS))
			map_layer.set_cell(Vector2i(i % map_width, int(i / map_width)), 0, atlas_coords)
	dungeon_loaded = true
	_add_dungeon_walls()
func _add_rect_obstacle(obstacle_name: String, position: Vector2, dimensions: Vector2) -> void:
	var body := StaticBody2D.new()
	body.name = obstacle_name
	body.collision_layer = 1
	body.collision_mask = 0
	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = dimensions
	collision.shape = rectangle
	collision.position = position + dimensions * 0.5
	body.add_child(collision)
	add_child(body)
func _add_dungeon_walls() -> void:
	_add_rect_obstacle("DungeonWallNorth", Vector2(3424, 256), Vector2(672, 20))
	_add_rect_obstacle("DungeonWallSouth", Vector2(3424, 748), Vector2(672, 20))
	_add_rect_obstacle("DungeonWallWest", Vector2(3424, 256), Vector2(20, 512))
	_add_rect_obstacle("DungeonWallEast", Vector2(4076, 256), Vector2(20, 512))
func _generate_world_entities() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 140126
	for i in range(36):
		var p := Vector2(rng.randf_range(250, 3000), rng.randf_range(250, 3000))
		if _inside_clearing(p):
			continue
		var kind: String = ["tree", "rock", "berry"][rng.randi_range(0, 2)]
		resources.append({"position": p, "kind": kind, "amount": 3 if kind == "tree" else 2, "alive": true, "respawn": 0.0})
	for i in range(12):
		var p := Vector2(rng.randf_range(1000, 3000), rng.randf_range(500, 3000))
		if _inside_clearing(p):
			p += Vector2(900, 700)
		var kind: String = ["slime", "boar", "wolf", "wraith"][i % 4]
		var hp := 42 if kind == "slime" else 65
		enemies.append({"position": p, "kind": kind, "hp": hp, "max_hp": hp, "alive": true, "respawn": 0.0})
	# New resource pockets and guarded landmarks in the frost grove and ember marsh.
	for i in range(8):
		var frost_pos := Vector2(rng.randf_range(2180, 2920), rng.randf_range(380, 1120))
		var frost_kind: String = "crystal" if i % 3 == 0 else ("rock" if i % 3 == 1 else "herb")
		resources.append({"position": frost_pos, "kind": frost_kind, "amount": 2, "alive": true, "respawn": 0.0})
		var marsh_pos := Vector2(rng.randf_range(2150, 2920), rng.randf_range(2050, 2860))
		var marsh_kind: String = "herb" if i % 2 == 0 else "berry"
		resources.append({"position": marsh_pos, "kind": marsh_kind, "amount": 2, "alive": true, "respawn": 0.0})
	for i in range(6):
		var frost_enemy_pos := Vector2(rng.randf_range(2200, 2960), rng.randf_range(420, 1080))
		var frost_hp := 82 if i % 2 == 0 else 65
		enemies.append({"position": frost_enemy_pos, "kind": "wraith" if i % 2 == 0 else "wolf", "hp": frost_hp, "max_hp": frost_hp, "alive": true, "respawn": 0.0})
		var marsh_enemy_pos := Vector2(rng.randf_range(2200, 2960), rng.randf_range(2100, 2880))
		enemies.append({"position": marsh_enemy_pos, "kind": "boar" if i % 2 == 0 else "slime", "hp": 72 if i % 2 == 0 else 52, "max_hp": 72 if i % 2 == 0 else 52, "alive": true, "respawn": 0.0})
	enemies.append({"position": Vector2(4000, 500), "kind": "boss", "hp": 180, "max_hp": 180, "alive": true, "respawn": 0.0})

func biome_at(world_position: Vector2) -> KingdomBiome:
	for biome in biomes:
		if biome.contains(world_position):
			return biome
	return null
func is_walkable(world_position: Vector2) -> bool:
	if world_position.x >= FOREST_SIZE:
		return DUNGEON_ROOM.has_point(world_position)
	return walk_grid.is_walkable(world_position)
## Step an enemy, sliding along obstacles instead of passing through them.
func move_enemy(enemy: Dictionary, motion: Vector2) -> void:
	for step: Vector2 in [motion, Vector2(motion.x, 0), Vector2(0, motion.y)]:
		if step != Vector2.ZERO and is_walkable(enemy.position + step):
			enemy.position += step
			return
## Move entities off obstacles. Runs after generation and after loading a save made on an older map.
func settle_entities() -> void:
	for enemy in enemies:
		if enemy.position.x < FOREST_SIZE:
			enemy.position = walk_grid.nearest_reachable(enemy.position)
	var taken: Array[Vector2] = [FOREST_PORTAL]
	for node in resources:
		if node.position.x < FOREST_SIZE:
			node.position = walk_grid.nearest_room(node.position, taken)
			taken.append(node.position)
	refresh_resources()
func safe_position(world_position: Vector2) -> Vector2:
	return world_position if world_position.x >= FOREST_SIZE else walk_grid.nearest_reachable(world_position)
func refresh_resources() -> void:
	for body in resource_bodies.get_children():
		body.queue_free()
	for node in resources:
		if not node.alive or not node.kind in SOLID_RESOURCES:
			continue
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = node.position + Vector2(0, 6)
		var collision := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 9.0
		collision.shape = circle
		body.add_child(collision)
		resource_bodies.add_child(body)
	queue_redraw()
func _inside_clearing(p: Vector2) -> bool:
	return Rect2(250, 180, 850, 850).has_point(p)
func _process(delta: float) -> void:
	var changed := false
	var resources_changed := false
	for node in resources:
		if not node.alive:
			node.respawn = maxf(0.0, float(node.get("respawn", 0.0)) - delta)
			if node.respawn <= 0.0:
				node.alive = true
				node.amount = 3 if node.kind == "tree" else 2
				resources_changed = true
	for enemy in enemies:
		if not enemy.alive:
			enemy.respawn -= delta
			if enemy.respawn <= 0.0:
				enemy.alive = true
				enemy.hp = enemy.max_hp
				changed = true
	if resources_changed:
		refresh_resources()
	elif changed:
		queue_redraw()

func _draw() -> void:
	_draw_portal(FOREST_PORTAL)
	_draw_portal(DUNGEON_PORTAL)
	for structure in structures:
		_draw_structure(structure)
	for node in resources:
		if node.alive:
			_draw_resource(node)
	for enemy in enemies:
		if enemy.alive:
			_draw_enemy(enemy)
func _draw_portal(p: Vector2) -> void:
	draw_circle(p, 38, Color(0.42, 0.22, 0.78, 0.18))
	draw_arc(p, 30, 0.0, TAU, 48, Color("#a88be8"), 4.0)
	if original_atlas != null:
		draw_texture_rect_region(original_atlas, Rect2(p - Vector2(24, 30), Vector2(48, 48)), Rect2(64, 192, 64, 64))
func _draw_structure(structure: Dictionary) -> void:
	if structure.kind != "campfire":
		return
	var p: Vector2 = structure.position
	if original_atlas != null:
		draw_circle(p, 28, Color(1.0, 0.48, 0.16, 0.16))
		draw_texture_rect_region(original_atlas, Rect2(p - Vector2(32, 38), Vector2(64, 64)), Rect2(448, 256, 64, 64))
	else:
		draw_circle(p, 26, Color(1.0, 0.48, 0.16, 0.13))
		draw_rect(Rect2(p.x - 15, p.y - 3, 30, 7), Color("#70472f"))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-7, 0), p + Vector2(-5, -17), p + Vector2(0, -8), p + Vector2(5, -22), p + Vector2(8, 0)]), Color("#ed8a43"))
func _draw_resource(node: Dictionary) -> void:
	if resource_atlas == null or not RESOURCE_COLUMNS.has(node.kind):
		return
	var row := 0
	for biome in biomes:
		if biome.is_near(Vector2i((node.position / 32.0).floor()), 1):
			row = BIOME_IDS.find(biome.id) + 1
	var region := Rect2(Vector2(RESOURCE_COLUMNS[node.kind], row) * RESOURCE_SPRITE, RESOURCE_SPRITE)
	draw_texture_rect_region(resource_atlas, Rect2(node.position - Vector2(32, 82), RESOURCE_SPRITE * 2.0), region)
func _draw_enemy(enemy: Dictionary) -> void:
	var p: Vector2 = enemy.position
	p.y += sin(animation_time * 3.2 + p.x * 0.01) * (3.0 if enemy.kind == "boss" else 1.8)
	draw_circle(p + Vector2(0, 12), 22 if enemy.kind == "boss" else 16, Color("#1b2b2588"))
	var regions := {"slime": Vector2(0, 128), "wolf": Vector2(64, 128), "boar": Vector2(128, 128), "wraith": Vector2(192, 128), "boss": Vector2(256, 128)}
	if original_atlas != null and regions.has(enemy.kind):
		var sprite_size := Vector2(76, 76) if enemy.kind == "boss" else Vector2(64, 64)
		var tint := Color("#ffb2a1") if float(enemy.get("hit_flash", 0.0)) > 0.0 else Color.WHITE
		draw_texture_rect_region(original_atlas, Rect2(p - Vector2(sprite_size.x * 0.5, sprite_size.y * 0.72), sprite_size), Rect2(regions[enemy.kind], Vector2(64, 64)), tint)
	else:
		var c := Color("#8bd66d") if enemy.kind == "slime" else (Color("#9a6948") if enemy.kind == "boar" else Color("#8796a8"))
		draw_circle(p + Vector2(0, 5), 15, Color("#263b2b88"))
		draw_circle(p, 14, c)
		draw_rect(Rect2(p.x - 8, p.y - 4, 4, 4), Color("#22252a"))
		draw_rect(Rect2(p.x + 4, p.y - 4, 4, 4), Color("#22252a"))
	if enemy.hp < enemy.max_hp:
		draw_rect(Rect2(p.x - 15, p.y - 23, 30, 4), Color("#2a302b"))
		draw_rect(Rect2(p.x - 15, p.y - 23, 30.0 * float(enemy.hp) / float(enemy.max_hp), 4), Color("#e45d5d"))
func get_spawn_point() -> Vector2:
	return spawn_point

extends Node2D
class_name KingdomWorld
const WORLD_SIZE := Vector2(6400, 3200)
const FOREST_PORTAL := Vector2(3100, 500)
const DUNGEON_PORTAL := Vector2(3480, 500)
const MINE_FLOOR_2_ENTRANCE := Vector2(4040, 500)
const MINE_FLOOR_1_RETURN := Vector2(4272, 500)
const MINE_FLOOR_2_ORIGIN := Vector2(4000, 0)
const MINE_TREASURE_CHEST := Vector2(4570, 610)
var loot_chest_opened := false
const ATLAS_COLUMNS := 57
const ATLAS_ROWS := 31
const GROUND_COLUMNS := 8
const GROUND_ROWS := 4
var ground_layer: TileMapLayer
var resources: Array[Dictionary] = []
var enemies: Array[Dictionary] = []
var structures: Array[Dictionary] = []
var map_loaded := false
var dungeon_loaded := false
var atlas_tile_set: TileSet
var original_atlas: Texture2D
var village_facade_atlas: Texture2D
var animation_time := 0.0
var biome_regions: Array[Dictionary] = []
var show_collision_debug := false
var highlighted_resource_index := -1
var buildings: Array[Dictionary] = []
var exterior_doors: Array[Dictionary] = []
var built_collision_bodies: Array[StaticBody2D] = []
var built_collision_rects: Array[Rect2] = []
var debug_collision_rects: Array[Rect2] = []
var debug_collision_polygons: Array[PackedVector2Array] = []
func _ready() -> void:
	original_atlas = load("res://assets/vendor/original/cat-kingdom-atlas.svg") as Texture2D
	village_facade_atlas = load("res://assets/village/exterior_facades.svg") as Texture2D
	_build_kenney_map()
	_build_dungeon_map()
	_generate_world_entities()
	_build_biome_regions()
	queue_redraw()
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
	atlas_tile_set = tile_set
	_build_custom_ground()
	var map_width: int = int(parsed.width)
	var layers: Array = parsed.layers
	for layer_index in range(layers.size()):
		var layer_info: Dictionary = layers[layer_index]
		if layer_index == 0:
			continue
		var map_layer := TileMapLayer.new()
		map_layer.name = String(layer_info.name).replace("/", "_")
		map_layer.tile_set = tile_set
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
	map_loaded = true
	_populate_forest()
	_add_forest_obstacles()
func _build_custom_ground() -> void:
	var texture := load("res://assets/catkingdom_ground.svg") as Texture2D
	if texture == null:
		push_warning("Custom CAT KINGDOM ground atlas is missing.")
		return
	var ground_set := TileSet.new()
	ground_set.tile_size = Vector2i(16, 16)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = texture
	atlas.texture_region_size = Vector2i(16, 16)
	atlas.separation = Vector2i.ZERO
	for y in range(GROUND_ROWS):
		for x in range(GROUND_COLUMNS):
			atlas.create_tile(Vector2i(x, y))
	ground_set.add_source(atlas, 0)
	ground_layer = TileMapLayer.new()
	ground_layer.name = "CAT_KINGDOM_Ground"
	ground_layer.tile_set = ground_set
	ground_layer.scale = Vector2(2, 2)
	ground_layer.z_index = -10
	add_child(ground_layer)

	var rng := RandomNumberGenerator.new()
	rng.seed = 241226
	for y in range(100):
		for x in range(100):
			var pick := rng.randf()
			var grass_tile := Vector2i(0, 0) if pick < 0.30 else (Vector2i(1, 0) if pick < 0.75 else Vector2i(2, 0))
			ground_layer.set_cell(Vector2i(x, y), 0, grass_tile)

	# Small, irregular flower and clover patches break up the grass without
	# filling the walkable paths with visual noise.
	for y in range(4, 96):
		for x in range(4, 96):
			if rng.randf() < 0.018 and not _near_main_path(Vector2i(x, y)):
				var flower: Vector2i = [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)][rng.randi_range(0, 2)]
				ground_layer.set_cell(Vector2i(x, y), 0, flower)

	# The lake tile field is placed under the matching lake collision polygon.
	for y in range(12, 23):
		for x in range(32, 45):
			var dx := (float(x) - 38.5) / 5.2
			var dy := (float(y) - 17.0) / 3.2
			if dx * dx + dy * dy <= 1.0:
				ground_layer.set_cell(Vector2i(x, y), 0, Vector2i(6, 0))

	# Cozy village square, farm yard and connected footpaths.
	for y in range(25, 32):
		for x in range(25, 33):
			ground_layer.set_cell(Vector2i(x, y), 0, Vector2i(5, 0))
	for y in range(39, 45):
		for x in range(37, 44):
			ground_layer.set_cell(Vector2i(x, y), 0, Vector2i(3, 0))
	_paint_path(Vector2i(23, 26), Vector2i(29, 28), 1)
	_paint_path(Vector2i(29, 28), Vector2i(40, 42), 1)
	_paint_path(Vector2i(29, 28), Vector2i(34, 32), 1)
	_paint_path(Vector2i(34, 32), Vector2i(50, 36), 1)
	_paint_path(Vector2i(50, 36), Vector2i(68, 29), 1)
	_paint_path(Vector2i(68, 29), Vector2i(84, 18), 1)
	_paint_path(Vector2i(84, 18), Vector2i(97, 16), 1)
	_paint_path(Vector2i(40, 42), Vector2i(55, 53), 1)
	_paint_path(Vector2i(55, 53), Vector2i(72, 67), 1)
	_paint_path(Vector2i(72, 67), Vector2i(82, 76), 1)
	_paint_path(Vector2i(55, 53), Vector2i(58, 38), 1)

	# The market square connects the new market hall with two resident homes.
	_paint_path(Vector2i(40, 36), Vector2i(44, 45), 1)
	_paint_path(Vector2i(40, 36), Vector2i(20, 41), 1)

func _near_main_path(cell: Vector2i) -> bool:
	var protected_zones := [
		Rect2i(20, 23, 14, 12),
		Rect2i(34, 38, 12, 10),
		Rect2i(32, 12, 14, 11)
	]
	for zone in protected_zones:
		if zone.has_point(cell):
			return true
	return false

func _paint_path(from_cell: Vector2i, to_cell: Vector2i, radius: int) -> void:
	if ground_layer == null:
		return
	var steps := maxi(abs(to_cell.x - from_cell.x), abs(to_cell.y - from_cell.y)) * 3
	steps = maxi(steps, 1)
	for step in range(steps + 1):
		var center := Vector2(from_cell).lerp(Vector2(to_cell), float(step) / float(steps))
		var cell := Vector2i(roundi(center.x), roundi(center.y))
		for y in range(-radius, radius + 1):
			for x in range(-radius, radius + 1):
				if x * x + y * y <= radius * radius + 1:
					var pick := (cell.x * 17 + cell.y * 31 + x * 7 + y * 11) % 4
					var tile := Vector2i(3, 0) if pick < 2 else Vector2i(4, 0)
					ground_layer.set_cell(cell + Vector2i(x, y), 0, tile)

func _populate_forest() -> void:
	if atlas_tile_set == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 270126
	var forest := TileMapLayer.new()
	forest.name = "Kenney_Forest_Canopy"
	forest.tile_set = atlas_tile_set
	forest.scale = Vector2(2, 2)
	forest.z_index = -5
	add_child(forest)
	var occupied: Array[Vector2i] = []
	for i in range(150):
		var cell := Vector2i(rng.randi_range(5, 98), rng.randi_range(5, 98))
		if Rect2i(0, 0, 62, 62).has_point(cell):
			continue
		var too_close := false
		for other in occupied:
			if other.distance_to(cell) < 4.0:
				too_close = true
				break
		if too_close:
			continue
		occupied.append(cell)
		var tree_column: int = [13, 14, 15][rng.randi_range(0, 2)]
		forest.set_cell(cell + Vector2i(0, -1), 0, Vector2i(tree_column, 9))
		forest.set_cell(cell, 0, Vector2i(tree_column, 10))
	for i in range(180):
		var cell := Vector2i(rng.randi_range(4, 97), rng.randi_range(4, 97))
		if Rect2i(0, 0, 62, 62).has_point(cell):
			continue
		var flower_row: int = [9, 10, 11][rng.randi_range(0, 2)]
		forest.set_cell(cell, 0, Vector2i(0, flower_row))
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

	# The second mine floor reuses the same tile geometry but receives a cooler,
	# deeper palette tint. Its authored frame and encounters are unique.
	for layer_index in range(layers.size()):
		var layer_info: Dictionary = layers[layer_index]
		var second_layer := TileMapLayer.new()
		second_layer.name = "MineFloor2_" + String(layer_info.name).replace("/", "_")
		second_layer.tile_set = atlas_tile_set
		second_layer.position = MINE_FLOOR_2_ORIGIN
		second_layer.scale = Vector2(2, 2)
		second_layer.z_index = -10 + layer_index
		second_layer.modulate = Color("#bac8ca")
		add_child(second_layer)
		var second_cells: Array = layer_info.data
		for i in range(second_cells.size()):
			var gid := int(second_cells[i])
			if gid <= 0:
				continue
			var atlas_index := gid - 1
			var atlas_coords := Vector2i(atlas_index % ATLAS_COLUMNS, int(atlas_index / ATLAS_COLUMNS))
			second_layer.set_cell(Vector2i(i % map_width, int(i / map_width)), 0, atlas_coords)
	dungeon_loaded = true
	_add_dungeon_walls()
func _add_rect_obstacle(obstacle_name: String, position: Vector2, dimensions: Vector2) -> StaticBody2D:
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
	debug_collision_rects.append(Rect2(position, dimensions))
	return body

func clear_built_structure_collisions() -> void:
	for body in built_collision_bodies:
		if is_instance_valid(body):
			body.queue_free()
	for rect in built_collision_rects:
		debug_collision_rects.erase(rect)
	built_collision_bodies.clear()
	built_collision_rects.clear()

func rebuild_structure_collisions() -> void:
	clear_built_structure_collisions()
	for structure in structures:
		var kind := String(structure.get("kind", ""))
		var p: Vector2 = structure.get("position", Vector2.ZERO)
		var offset := Vector2.ZERO
		var dimensions := Vector2.ZERO
		match kind:
			"fence", "gate":
				offset = p + Vector2(-14, -5)
				dimensions = Vector2(28, 10)
			"bench":
				offset = p + Vector2(-12, -5)
				dimensions = Vector2(24, 10)
			"chest":
				offset = p + Vector2(-9, -8)
				dimensions = Vector2(18, 16)
			"barrel":
				offset = p + Vector2(-8, -9)
				dimensions = Vector2(16, 18)
			"stone_statue":
				offset = p + Vector2(-8, -10)
				dimensions = Vector2(16, 20)
		if dimensions != Vector2.ZERO:
			var body := _add_rect_obstacle("Built_" + kind, offset, dimensions)
			built_collision_bodies.append(body)
			built_collision_rects.append(Rect2(offset, dimensions))

func can_place_structure(position: Vector2) -> bool:
	if position.x < 64.0 or position.y < 64.0 or position.x > 3120.0 or position.y > 3120.0:
		return false
	var lake_delta := Vector2((position.x - 1216.0) / 170.0, (position.y - 544.0) / 112.0)
	if lake_delta.length_squared() < 1.15:
		return false
	for rect in debug_collision_rects:
		if rect.grow(12.0).has_point(position):
			return false
	for resource in resources:
		if bool(resource.get("alive", false)) and position.distance_to(resource.position) < 34.0:
			return false
	for structure in structures:
		if position.distance_to(structure.get("position", Vector2.ZERO)) < 36.0:
			return false
	return true

func add_built_structure(kind: String, position: Vector2) -> void:
	structures.append({"kind": kind, "position": position})
	rebuild_structure_collisions()
	queue_redraw()

func _add_forest_obstacles() -> void:
	# The old hand-placed lake and fence colliders were offset from the Tiled
	# artwork and created large invisible walls across the village paths.
	# This pond collider now follows the visible water basin in sample_map.json.
	var lake_polygon := PackedVector2Array([
		Vector2(1088, 448), Vector2(1216, 448), Vector2(1312, 448),
		Vector2(1376, 480), Vector2(1376, 544), Vector2(1344, 592),
		Vector2(1312, 640), Vector2(1184, 640), Vector2(1120, 608),
		Vector2(1088, 560), Vector2(1056, 512)
	])
	var lake := StaticBody2D.new()
	lake.name = "LakeCollision"
	lake.collision_layer = 1
	lake.collision_mask = 0
	var water_shape := CollisionPolygon2D.new()
	water_shape.polygon = lake_polygon
	lake.add_child(water_shape)
	add_child(lake)
	debug_collision_polygons.append(lake_polygon)
	# House bases are segmented around visible door openings. The floor inside
	# each footprint remains accessible; door triggers are handled by main.gd.
	# Player home, west porch.
	_add_rect_obstacle("PlayerHomeNorthWall", Vector2(800, 1088), Vector2(128, 12))
	_add_rect_obstacle("PlayerHomeWestWall", Vector2(800, 1100), Vector2(12, 40))
	_add_rect_obstacle("PlayerHomeEastWall", Vector2(916, 1100), Vector2(12, 40))
	_add_rect_obstacle("PlayerHomeSouthWallLeft", Vector2(800, 1140), Vector2(40, 12))
	_add_rect_obstacle("PlayerHomeSouthWallRight", Vector2(888, 1140), Vector2(40, 12))
	# Village tavern.
	_add_rect_obstacle("TavernNorthWall", Vector2(1056, 1120), Vector2(96, 12))
	_add_rect_obstacle("TavernWestWall", Vector2(1056, 1132), Vector2(12, 40))
	_add_rect_obstacle("TavernEastWall", Vector2(1140, 1132), Vector2(12, 40))
	_add_rect_obstacle("TavernSouthWallLeft", Vector2(1056, 1172), Vector2(28, 12))
	_add_rect_obstacle("TavernSouthWallRight", Vector2(1124, 1172), Vector2(28, 12))
	# Bruno's forge.
	_add_rect_obstacle("SmithyNorthWall", Vector2(1632, 896), Vector2(96, 12))
	_add_rect_obstacle("SmithyWestWall", Vector2(1632, 908), Vector2(12, 40))
	_add_rect_obstacle("SmithyEastWall", Vector2(1716, 908), Vector2(12, 40))
	_add_rect_obstacle("SmithySouthWallLeft", Vector2(1632, 948), Vector2(28, 12))
	_add_rect_obstacle("SmithySouthWallRight", Vector2(1700, 948), Vector2(28, 12))
	# Mira's herbalist shop: the south wall is split around the front door.
	_add_rect_obstacle("HerbalistNorthWall", Vector2(1408, 1260), Vector2(104, 12))
	_add_rect_obstacle("HerbalistWestWall", Vector2(1408, 1272), Vector2(12, 28))
	_add_rect_obstacle("HerbalistEastWall", Vector2(1500, 1272), Vector2(12, 28))
	_add_rect_obstacle("HerbalistSouthWallLeft", Vector2(1408, 1300), Vector2(28, 12))
	_add_rect_obstacle("HerbalistSouthWallRight", Vector2(1484, 1300), Vector2(28, 12))
	# Ellie's bakery, with its own open south entrance.
	_add_rect_obstacle("BakeryNorthWall", Vector2(1040, 1260), Vector2(96, 12))
	_add_rect_obstacle("BakeryWestWall", Vector2(1040, 1272), Vector2(12, 28))
	_add_rect_obstacle("BakeryEastWall", Vector2(1124, 1272), Vector2(12, 28))
	_add_rect_obstacle("BakerySouthWallLeft", Vector2(1040, 1300), Vector2(24, 12))
	_add_rect_obstacle("BakerySouthWallRight", Vector2(1112, 1300), Vector2(24, 12))
	# Central market hall; the front wall is split around the south doorway.
	_add_rect_obstacle("MarketNorthWall", Vector2(1216, 1036), Vector2(160, 12))
	_add_rect_obstacle("MarketWestWall", Vector2(1216, 1048), Vector2(12, 84))
	_add_rect_obstacle("MarketEastWall", Vector2(1364, 1048), Vector2(12, 84))
	_add_rect_obstacle("MarketSouthWallLeft", Vector2(1216, 1132), Vector2(40, 12))
	_add_rect_obstacle("MarketSouthWallRight", Vector2(1336, 1132), Vector2(40, 12))
	# Mira's cottage, one short path east of her herbalist shop.
	_add_rect_obstacle("MiraHomeNorthWall", Vector2(1352, 1344), Vector2(136, 12))
	_add_rect_obstacle("MiraHomeWestWall", Vector2(1352, 1356), Vector2(12, 84))
	_add_rect_obstacle("MiraHomeEastWall", Vector2(1476, 1356), Vector2(12, 84))
	_add_rect_obstacle("MiraHomeSouthWallLeft", Vector2(1352, 1440), Vector2(48, 12))
	_add_rect_obstacle("MiraHomeSouthWallRight", Vector2(1440, 1440), Vector2(48, 12))
	# Bruno's cottage uses the same open-front collision rule as the shops.
	_add_rect_obstacle("BrunoHomeNorthWall", Vector2(584, 1216), Vector2(128, 12))
	_add_rect_obstacle("BrunoHomeWestWall", Vector2(584, 1228), Vector2(12, 84))
	_add_rect_obstacle("BrunoHomeEastWall", Vector2(700, 1228), Vector2(12, 84))
	_add_rect_obstacle("BrunoHomeSouthWallLeft", Vector2(584, 1312), Vector2(42, 12))
	_add_rect_obstacle("BrunoHomeSouthWallRight", Vector2(674, 1312), Vector2(38, 12))
func set_exterior_doors(doors: Array) -> void:
	exterior_doors.clear()
	for value in doors:
		if value is Dictionary and value.has("id") and value.has("position"):
			exterior_doors.append(value.duplicate(true))
	queue_redraw()

func set_exterior_enabled(enabled: bool) -> void:
	# Hiding a Node2D does not disable StaticBody2D collision. Disable the
	# complete exterior collision tree before moving the hero into a room.
	_set_collision_tree_enabled(self, enabled)
	visible = enabled

func _set_collision_tree_enabled(node: Node, enabled: bool) -> void:
	for child in node.get_children():
		if child is CollisionShape2D or child is CollisionPolygon2D:
			child.set_deferred("disabled", not enabled)
		_set_collision_tree_enabled(child, enabled)

func _add_dungeon_walls() -> void:
	# Floor 1: the east wall has an intentional central doorway into the mine passage.
	_add_rect_obstacle("DungeonWallNorth", Vector2(3424, 256), Vector2(672, 20))
	_add_rect_obstacle("DungeonWallSouth", Vector2(3424, 748), Vector2(672, 20))
	_add_rect_obstacle("DungeonWallWest", Vector2(3424, 256), Vector2(20, 512))
	_add_rect_obstacle("DungeonWallEastNorth", Vector2(4076, 256), Vector2(20, 216))
	_add_rect_obstacle("DungeonWallEastSouth", Vector2(4076, 548), Vector2(20, 220))
	# Short corridor between the two floors.
	_add_rect_obstacle("MinePassageNorth", Vector2(4096, 452), Vector2(128, 18))
	_add_rect_obstacle("MinePassageSouth", Vector2(4096, 548), Vector2(128, 18))
	# Floor 2: west wall leaves a door opening for the return passage.
	_add_rect_obstacle("MineFloor2WallNorth", Vector2(4224, 256), Vector2(672, 20))
	_add_rect_obstacle("MineFloor2WallSouth", Vector2(4224, 748), Vector2(672, 20))
	_add_rect_obstacle("MineFloor2WallWestNorth", Vector2(4224, 256), Vector2(20, 216))
	_add_rect_obstacle("MineFloor2WallWestSouth", Vector2(4224, 548), Vector2(20, 220))
	_add_rect_obstacle("MineFloor2WallEast", Vector2(4876, 256), Vector2(20, 512))
func _generate_world_entities() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 140126
	for i in range(52):
		var p := Vector2(rng.randf_range(250, 3000), rng.randf_range(250, 3000))
		if not _is_resource_spot_valid(p):
			continue
		var kind: String = ["tree", "rock", "berry"][rng.randi_range(0, 2)]
		var amount := 3 if kind == "tree" else 2
		resources.append({"position": p, "kind": kind, "amount": amount, "max_amount": amount, "alive": true, "respawn": 0.0})
	ensure_starting_resources()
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
		resources.append({"position": frost_pos, "kind": frost_kind, "amount": 2, "max_amount": 2, "alive": true, "respawn": 0.0})
		var marsh_pos := Vector2(rng.randf_range(2150, 2920), rng.randf_range(2050, 2860))
		var marsh_kind: String = "herb" if i % 2 == 0 else "berry"
		resources.append({"position": marsh_pos, "kind": marsh_kind, "amount": 2, "max_amount": 2, "alive": true, "respawn": 0.0})
	for i in range(6):
		var frost_enemy_pos := Vector2(rng.randf_range(2200, 2960), rng.randf_range(420, 1080))
		var frost_hp := 82 if i % 2 == 0 else 65
		enemies.append({"position": frost_enemy_pos, "kind": "wraith" if i % 2 == 0 else "wolf", "hp": frost_hp, "max_hp": frost_hp, "alive": true, "respawn": 0.0})
		var marsh_enemy_pos := Vector2(rng.randf_range(2200, 2960), rng.randf_range(2100, 2880))
		enemies.append({"position": marsh_enemy_pos, "kind": "boar" if i % 2 == 0 else "slime", "hp": 72 if i % 2 == 0 else 52, "max_hp": 72 if i % 2 == 0 else 52, "alive": true, "respawn": 0.0})
	enemies.append({"position": Vector2(4000, 500), "kind": "boss", "hp": 180, "max_hp": 180, "alive": true, "respawn": 0.0})
	# Floor-two deposits, guardian and a single permanent reward chest.
	resources.append({"position": Vector2(4470, 390), "kind": "crystal", "amount": 3, "max_amount": 3, "alive": true, "respawn": 0.0})
	resources.append({"position": Vector2(4680, 650), "kind": "rock", "amount": 3, "max_amount": 3, "alive": true, "respawn": 0.0})
	resources.append({"position": Vector2(4530, 650), "kind": "crystal", "amount": 2, "max_amount": 2, "alive": true, "respawn": 0.0})
	enemies.append({"position": Vector2(4660, 500), "kind": "mine_guardian", "hp": 130, "max_hp": 130, "alive": true, "respawn": 60.0})

func _build_biome_regions() -> void:
	biome_regions = [
		{"name": "FROST GROVE", "polygon": PackedVector2Array([Vector2(2050, 300), Vector2(3050, 360), Vector2(3000, 1220), Vector2(2180, 1180), Vector2(1980, 760)]), "color": Color(0.52, 0.76, 0.88, 0.23), "accent": Color("#a8e7f2")},
		{"name": "EMBER MARSH", "polygon": PackedVector2Array([Vector2(2020, 1940), Vector2(3000, 1880), Vector2(3090, 2780), Vector2(2250, 2920), Vector2(1960, 2440)]), "color": Color(0.72, 0.35, 0.22, 0.22), "accent": Color("#f0a16c")}
	]
func _inside_clearing(p: Vector2) -> bool:
	return Rect2(250, 180, 850, 850).has_point(p)
func _is_resource_spot_valid(p: Vector2) -> bool:
	if _inside_clearing(p):
		return false
	# Do not create harvest nodes in the pond or inside visible house footprints.
	var lake_delta := Vector2((p.x - 1216.0) / 170.0, (p.y - 544.0) / 112.0)
	if lake_delta.length_squared() < 1.05:
		return false
	var building_footprints: Array[Rect2] = [
		Rect2(780, 1068, 170, 100),
		Rect2(1038, 1100, 132, 100),
		Rect2(1614, 876, 132, 104),
		Rect2(1396, 1248, 128, 88),
		Rect2(1028, 1248, 120, 88),
		Rect2(1208, 1028, 176, 132),
		Rect2(1344, 1336, 152, 124),
		Rect2(576, 1208, 144, 124)
	]
	for footprint in building_footprints:
		if footprint.has_point(p):
			return false
	return true

func ensure_starting_resources() -> void:
	# Old save files replaced the generated world array. Recreate only missing
	# starter nodes so returning players are not stranded without nearby wood.
	var starters: Array[Dictionary] = [
		{"position": Vector2(660, 850), "kind": "berry", "amount": 3},
		{"position": Vector2(850, 790), "kind": "tree", "amount": 3},
		{"position": Vector2(760, 950), "kind": "rock", "amount": 3},
		{"position": Vector2(560, 960), "kind": "herb", "amount": 2},
		{"position": Vector2(1060, 730), "kind": "tree", "amount": 3},
		{"position": Vector2(1115, 1010), "kind": "rock", "amount": 3},
		{"position": Vector2(1460, 940), "kind": "berry", "amount": 3},
		{"position": Vector2(1700, 1270), "kind": "tree", "amount": 3}
	]
	for starter in starters:
		var exists := false
		for node in resources:
			if node.has("position"):
				var existing_position: Vector2 = node["position"]
				if existing_position.distance_to(starter["position"]) < 20.0:
					exists = true
					break
		if not exists:
			var amount := int(starter["amount"])
			resources.append({
				"position": starter["position"],
				"kind": starter["kind"],
				"amount": amount,
				"max_amount": amount,
				"alive": true,
				"respawn": 0.0
			})

func _process(delta: float) -> void:
	animation_time += delta
	var changed := false
	for node in resources:
		var hit_flash := float(node.get("hit_flash", 0.0))
		if hit_flash > 0.0:
			node.hit_flash = maxf(0.0, hit_flash - delta)
			changed = true
		if not node.alive:
			node.respawn = maxf(0.0, float(node.get("respawn", 0.0)) - delta)
			if node.respawn <= 0.0:
				node.alive = true
				node.amount = int(node.get("max_amount", 3 if node.kind == "tree" else 2))
				changed = true
	for enemy in enemies:
		if not enemy.alive:
			enemy.respawn -= delta
			if enemy.respawn <= 0.0:
				enemy.alive = true
				enemy.hp = enemy.max_hp
				changed = true
		elif float(enemy.get("hit_flash", 0.0)) > 0.0:
			enemy.hit_flash = maxf(0.0, float(enemy.hit_flash) - delta)
			changed = true
	# The world contains gentle idle motion, resource highlights and floating enemies.
	if changed or highlighted_resource_index >= 0 or not enemies.is_empty():
		queue_redraw()

func _draw() -> void:
	for biome in biome_regions:
		draw_colored_polygon(biome.polygon, biome.color)
		var center := Vector2.ZERO
		for point in biome.polygon:
			center += point
		center /= float(biome.polygon.size())
		draw_string(ThemeDB.fallback_font, center + Vector2(-72, 0), biome.name, HORIZONTAL_ALIGNMENT_CENTER, -1, 18, biome.accent)
	_draw_portal(FOREST_PORTAL)
	_draw_portal(DUNGEON_PORTAL)
	_draw_authored_exterior_facades()
	_draw_exterior_doors()
	for structure in structures:
		_draw_structure(structure)
	for building in buildings:
		_draw_building_door(building)
	for resource_index in range(resources.size()):
		var node: Dictionary = resources[resource_index]
		if node.alive:
			_draw_resource(node, resource_index)
	for enemy in enemies:
		if enemy.alive:
			_draw_enemy(enemy)
	if dungeon_loaded:
		_draw_dungeon_frame()
	if show_collision_debug:
		for rect in debug_collision_rects:
			draw_rect(rect, Color(1.0, 0.15, 0.12, 0.20), true)
			draw_rect(rect, Color("#ff5e55"), false, 3.0)
		for polygon in debug_collision_polygons:
			draw_colored_polygon(polygon, Color(1.0, 0.15, 0.12, 0.18))
			draw_polyline(polygon, Color("#ff5e55"), 3.0, true)

func _draw_dungeon_frame() -> void:
	var room := Rect2(3424, 256, 672, 512)
	draw_rect(room, Color("#adad8b"), false, 14.0)
	draw_rect(Rect2(3430, 262, 660, 500), Color("#4c5750"), false, 3.0)
	var second_room := Rect2(4224, 256, 672, 512)
	draw_rect(second_room, Color("#8d9d9c"), false, 14.0)
	draw_rect(Rect2(4230, 262, 660, 500), Color("#3d4d50"), false, 3.0)
	for x in range(3440, 4080, 64):
		draw_line(Vector2(x, 256), Vector2(x, 270), Color("#d0c29a"), 3.0)
		draw_line(Vector2(x, 754), Vector2(x, 768), Color("#d0c29a"), 3.0)
	for x in range(4240, 4880, 64):
		draw_line(Vector2(x, 256), Vector2(x, 270), Color("#a8baba"), 3.0)
		draw_line(Vector2(x, 754), Vector2(x, 768), Color("#a8baba"), 3.0)
	# A sealed reward chest waits behind the ore golem on the second floor.
	var chest_position := MINE_TREASURE_CHEST
	draw_circle(chest_position + Vector2(0, 9), 20, Color(0.08, 0.12, 0.15, 0.35))
	draw_rect(Rect2(chest_position.x - 13, chest_position.y - 7, 26, 19), Color("#26352F"))
	draw_rect(Rect2(chest_position.x - 11, chest_position.y - 5, 22, 15), Color("#8C603E"))
	if loot_chest_opened:
		draw_rect(Rect2(chest_position.x - 13, chest_position.y - 12, 26, 6), Color("#26352F"))
		draw_colored_polygon(PackedVector2Array([chest_position + Vector2(-11, -7), chest_position + Vector2(-9, -15), chest_position + Vector2(11, -18), chest_position + Vector2(13, -7)]), Color("#B68B5B"))
		draw_circle(chest_position + Vector2(0, -2), 8, Color(1.0, 0.82, 0.4, 0.24))
	else:
		draw_rect(Rect2(chest_position.x - 13, chest_position.y - 11, 26, 7), Color("#26352F"))
		draw_rect(Rect2(chest_position.x - 11, chest_position.y - 10, 22, 5), Color("#C49A68"))
		draw_rect(Rect2(chest_position.x - 2, chest_position.y - 3, 4, 7), Color("#F0D17D"))
	# Amber ore veins and lanterns distinguish the deeper mine floor.
	for ore_pos in [Vector2(4380, 360), Vector2(4780, 680), Vector2(4460, 680)]:
		draw_circle(ore_pos, 20, Color(0.46, 0.74, 0.72, 0.12))
		draw_colored_polygon(PackedVector2Array([ore_pos + Vector2(0, -12), ore_pos + Vector2(8, -2), ore_pos + Vector2(5, 10), ore_pos + Vector2(-5, 10), ore_pos + Vector2(-8, -2)]), Color("#87d3d0"))
	for lamp_pos in [Vector2(4340, 300), Vector2(4760, 300), Vector2(4340, 720), Vector2(4760, 720)]:
		draw_circle(lamp_pos, 22, Color(1.0, 0.74, 0.32, 0.09))
		draw_circle(lamp_pos, 5, Color("#f0d17d"))
	_draw_portal(MINE_FLOOR_2_ENTRANCE)
	_draw_portal(MINE_FLOOR_1_RETURN)


func _draw_authored_exterior_facades() -> void:
	if village_facade_atlas == null:
		return
	for door in exterior_doors:
		var id := String(door.get("id", ""))
		var source := Rect2()
		match id:
			"market":
				source = Rect2(0, 0, 160, 112)
			"mira_home":
				source = Rect2(160, 0, 160, 112)
			"bruno_home":
				source = Rect2(320, 0, 160, 112)
			_:
				continue
		var raw_position: Variant = door.get("position", [0, 0])
		if not raw_position is Array or raw_position.size() < 2:
			continue
		var p := Vector2(float(raw_position[0]), float(raw_position[1]))
		draw_texture_rect_region(village_facade_atlas, Rect2(p - Vector2(80, 112), Vector2(160, 112)), source)

func _draw_exterior_doors() -> void:
	for door in exterior_doors:
		var raw_position: Variant = door.get("position", [0, 0])
		if not raw_position is Array or raw_position.size() < 2:
			continue
		var p := Vector2(float(raw_position[0]), float(raw_position[1]))
		# A compact, warm timber doorway with a readable frame and threshold.
		draw_rect(Rect2(p + Vector2(-19, -36), Vector2(38, 38)), Color("#26352F"))
		draw_rect(Rect2(p + Vector2(-15, -33), Vector2(30, 34)), Color("#A8794F"))
		draw_rect(Rect2(p + Vector2(-11, -29), Vector2(22, 30)), Color("#704B35"))
		draw_rect(Rect2(p + Vector2(-8, -26), Vector2(16, 25)), Color("#B77C4E"))
		draw_rect(Rect2(p + Vector2(-8, -15), Vector2(16, 2)), Color("#815536"))
		draw_rect(Rect2(p + Vector2(-8, -4), Vector2(16, 2)), Color("#815536"))
		draw_rect(Rect2(p + Vector2(5, -18), Vector2(3, 3)), Color("#E3C88E"))
		draw_rect(Rect2(p + Vector2(-22, 1), Vector2(44, 5)), Color("#8F6D4B"))
		draw_rect(Rect2(p + Vector2(-18, 2), Vector2(36, 1)), Color("#D6B47A"))
		var label := String(door.get("label", door.get("id", ""))).to_upper()
		draw_string(ThemeDB.fallback_font, p + Vector2(-44, -42), label, HORIZONTAL_ALIGNMENT_CENTER, 88, 8, Color("#F3D69A"))

func _draw_portal(p: Vector2) -> void:
	draw_circle(p, 38, Color(0.42, 0.22, 0.78, 0.18))
	draw_arc(p, 30, 0.0, TAU, 48, Color("#a88be8"), 4.0)
	if original_atlas != null:
		draw_texture_rect_region(original_atlas, Rect2(p - Vector2(24, 30), Vector2(48, 48)), Rect2(64, 192, 64, 64))
func _draw_building_door(building: Dictionary) -> void:
	var p: Vector2 = building.get("position", Vector2.ZERO)
	var accent := Color(String(building.get("color", "#D7A45C")))
	var name := String(building.get("name", "ДОМ"))
	var abbreviation := name.substr(0, mini(2, name.length())).to_upper()
	draw_circle(p + Vector2(0, 10), 19, Color(0.08, 0.13, 0.11, 0.30))
	draw_rect(Rect2(p.x - 15, p.y - 29, 30, 42), Color("#26352F"))
	draw_rect(Rect2(p.x - 11, p.y - 25, 22, 38), Color("#A77C50"))
	draw_rect(Rect2(p.x - 8, p.y - 20, 16, 33), Color("#704F37"))
	draw_rect(Rect2(p.x - 5, p.y - 15, 10, 4), accent)
	draw_circle(p + Vector2(5, 0), 2, Color("#F0D17D"))
	draw_rect(Rect2(p.x - 18, p.y - 34, 36, 5), Color("#26352F"))
	draw_rect(Rect2(p.x - 16, p.y - 33, 32, 3), accent)
	draw_string(ThemeDB.fallback_font, p + Vector2(-6, -38), abbreviation, HORIZONTAL_ALIGNMENT_CENTER, 14, 8, Color("#F5E7C8"))

func _draw_structure(structure: Dictionary) -> void:
	var kind := String(structure.get("kind", ""))
	var p: Vector2 = structure.get("position", Vector2.ZERO)
	var outline := Color("#26352F")
	var wood := Color("#A77C50")
	var wood_light := Color("#C49A68")
	var wood_shadow := Color("#704F37")
	var stone := Color("#7D897A")
	var stone_light := Color("#AAB09A")
	match kind:
		"campfire":
			draw_circle(p, 28, Color(1.0, 0.48, 0.16, 0.16))
			if original_atlas != null:
				draw_texture_rect_region(original_atlas, Rect2(p - Vector2(32, 38), Vector2(64, 64)), Rect2(448, 256, 64, 64))
			else:
				draw_rect(Rect2(p.x - 15, p.y - 3, 30, 7), wood_shadow)
				draw_colored_polygon(PackedVector2Array([p + Vector2(-7, 0), p + Vector2(-5, -17), p + Vector2(0, -8), p + Vector2(5, -22), p + Vector2(8, 0)]), Color("#ed8a43"))
		"fence", "gate":
			draw_rect(Rect2(p.x - 16, p.y - 3, 32, 6), outline)
			draw_rect(Rect2(p.x - 15, p.y - 2, 30, 4), wood)
			for post_x in [-13.0, 0.0, 13.0]:
				draw_rect(Rect2(p.x + post_x - 3, p.y - 11, 6, 24), outline)
				draw_rect(Rect2(p.x + post_x - 2, p.y - 10, 4, 21), wood_light)
			draw_rect(Rect2(p.x - 16, p.y - 9, 32, 5), outline)
			draw_rect(Rect2(p.x - 15, p.y - 8, 30, 3), wood_light)
		"wood_path":
			draw_rect(Rect2(p.x - 16, p.y - 16, 32, 32), outline)
			draw_rect(Rect2(p.x - 15, p.y - 15, 30, 30), wood)
			for line_y in [-7.0, 1.0, 9.0]:
				draw_rect(Rect2(p.x - 14, p.y + line_y, 28, 2), wood_shadow)
			draw_rect(Rect2(p.x - 8, p.y - 12, 2, 4), wood_light)
			draw_rect(Rect2(p.x + 7, p.y + 4, 2, 4), wood_light)
		"stone_path":
			draw_rect(Rect2(p.x - 16, p.y - 16, 32, 32), outline)
			draw_rect(Rect2(p.x - 15, p.y - 15, 30, 30), stone)
			draw_rect(Rect2(p.x - 12, p.y - 11, 11, 9), stone_light)
			draw_rect(Rect2(p.x + 2, p.y - 10, 10, 8), Color("#929D90"))
			draw_rect(Rect2(p.x - 10, p.y + 2, 12, 10), Color("#69776B"))
			draw_rect(Rect2(p.x + 4, p.y + 2, 8, 11), stone_light)
		"bench":
			draw_circle(p + Vector2(0, 8), 18, Color(0.08, 0.15, 0.10, 0.28))
			draw_rect(Rect2(p.x - 12, p.y - 3, 24, 13), outline)
			draw_rect(Rect2(p.x - 11, p.y - 2, 22, 8), wood_light)
			draw_rect(Rect2(p.x - 9, p.y + 7, 4, 8), outline)
			draw_rect(Rect2(p.x + 5, p.y + 7, 4, 8), outline)
			draw_rect(Rect2(p.x - 12, p.y - 8, 24, 5), outline)
			draw_rect(Rect2(p.x - 11, p.y - 7, 22, 3), wood)
		"lantern":
			draw_circle(p + Vector2(0, -9), 18, Color(1.0, 0.78, 0.35, 0.16))
			draw_rect(Rect2(p.x - 2, p.y - 2, 4, 22), outline)
			draw_rect(Rect2(p.x - 1, p.y - 1, 2, 20), wood)
			draw_rect(Rect2(p.x - 7, p.y - 17, 14, 14), outline)
			draw_rect(Rect2(p.x - 5, p.y - 15, 10, 10), Color("#F0D17D"))
			draw_rect(Rect2(p.x - 3, p.y - 13, 6, 6), Color("#FFF0B7"))
			draw_rect(Rect2(p.x - 9, p.y - 19, 18, 3), wood_shadow)
			draw_rect(Rect2(p.x - 8, p.y - 20, 16, 2), wood_light)
		"chest", "loot_chest":
			draw_circle(p + Vector2(0, 8), 15, Color(0.08, 0.15, 0.10, 0.25))
			draw_rect(Rect2(p.x - 11, p.y - 7, 22, 17), outline)
			draw_rect(Rect2(p.x - 9, p.y - 5, 18, 13), wood)
			draw_rect(Rect2(p.x - 11, p.y - 8, 22, 6), outline)
			draw_rect(Rect2(p.x - 9, p.y - 7, 18, 4), wood_light)
			draw_rect(Rect2(p.x - 2, p.y - 2, 4, 6), Color("#E3C88E"))
		"planter":
			draw_rect(Rect2(p.x - 13, p.y - 5, 26, 15), outline)
			draw_rect(Rect2(p.x - 11, p.y - 3, 22, 11), wood)
			draw_rect(Rect2(p.x - 10, p.y - 2, 20, 4), Color("#654B35"))
			draw_line(p + Vector2(0, -1), p + Vector2(0, -13), Color("#4D8A49"), 2.0)
			draw_circle(p + Vector2(-5, -10), 4, Color("#91C66C"))
			draw_circle(p + Vector2(5, -12), 4, Color("#B6D77B"))
		"signpost":
			draw_rect(Rect2(p.x - 2, p.y - 3, 4, 22), outline)
			draw_rect(Rect2(p.x - 1, p.y - 2, 2, 20), wood)
			draw_rect(Rect2(p.x - 13, p.y - 18, 26, 12), outline)
			draw_rect(Rect2(p.x - 11, p.y - 16, 22, 8), wood_light)
			draw_rect(Rect2(p.x - 7, p.y - 13, 14, 2), wood_shadow)
		"birdhouse":
			draw_rect(Rect2(p.x - 2, p.y - 8, 4, 28), outline)
			draw_rect(Rect2(p.x - 1, p.y - 7, 2, 26), wood)
			draw_rect(Rect2(p.x - 8, p.y - 24, 16, 17), outline)
			draw_rect(Rect2(p.x - 6, p.y - 22, 12, 13), wood_light)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-10, -21), p + Vector2(0, -30), p + Vector2(10, -21)]), outline)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-7, -21), p + Vector2(0, -27), p + Vector2(7, -21)]), wood)
			draw_circle(p + Vector2(0, -16), 3, outline)
		"barrel":
			draw_rect(Rect2(p.x - 9, p.y - 13, 18, 26), outline)
			draw_rect(Rect2(p.x - 7, p.y - 11, 14, 22), wood)
			draw_rect(Rect2(p.x - 8, p.y - 9, 16, 3), wood_shadow)
			draw_rect(Rect2(p.x - 8, p.y + 6, 16, 3), wood_shadow)
			draw_rect(Rect2(p.x - 1, p.y - 11, 2, 22), wood_light)
		"stone_statue":
			draw_rect(Rect2(p.x - 9, p.y + 5, 18, 8), outline)
			draw_rect(Rect2(p.x - 7, p.y + 6, 14, 6), stone)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-8, 7), p + Vector2(-7, -13), p + Vector2(-3, -9), p + Vector2(0, -16), p + Vector2(4, -9), p + Vector2(8, -13), p + Vector2(8, 7)]), outline)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-6, 6), p + Vector2(-5, -10), p + Vector2(-2, -7), p + Vector2(0, -13), p + Vector2(3, -7), p + Vector2(6, -10), p + Vector2(6, 6)]), stone_light)
			draw_rect(Rect2(p.x - 3, p.y - 4, 2, 2), outline)
			draw_rect(Rect2(p.x + 2, p.y - 4, 2, 2), outline)

func _draw_resource(node: Dictionary, resource_index: int = -1) -> void:
	var p: Vector2 = node.position
	var is_tree: bool = String(node.get("kind", "")) == "tree"
	var hit_flash := float(node.get("hit_flash", 0.0))
	# Ground shadows make every harvestable object read clearly against the grass.
	draw_circle(p + Vector2(0, 13), 19.0 if is_tree else 13.0, Color(0.08, 0.15, 0.10, 0.30))
	match node.kind:
		"tree":
			if original_atlas != null:
				draw_texture_rect_region(original_atlas, Rect2(p - Vector2(32, 42), Vector2(64, 64)), Rect2(192, 192, 64, 64))
			else:
				draw_rect(Rect2(p.x - 5, p.y - 2, 10, 25), Color("#755039"))
				draw_circle(p + Vector2(0, -9), 20, Color("#31583b"))
		"rock":
			var rock_points := PackedVector2Array([p + Vector2(-17, 8), p + Vector2(-12, -9), p + Vector2(4, -17), p + Vector2(18, -4), p + Vector2(14, 10)])
			draw_colored_polygon(rock_points, Color("#929f99"))
			draw_polyline(rock_points, Color("#53635d"), 2.0, true)
			draw_line(p + Vector2(-7, -5), p + Vector2(2, -13), Color("#c6d1c4"), 2.0)
		"berry":
			if original_atlas != null:
				draw_texture_rect_region(original_atlas, Rect2(p - Vector2(32, 42), Vector2(64, 64)), Rect2(128, 192, 64, 64))
			else:
				draw_circle(p, 12, Color("#316b3c"))
				draw_circle(p + Vector2(-6, -7), 5, Color("#c85d78"))
				draw_circle(p + Vector2(5, -5), 5, Color("#d96c86"))
		"herb":
			draw_line(p + Vector2(-8, 11), p + Vector2(-3, -13), Color("#4c8b49"), 3.0)
			draw_line(p + Vector2(0, 11), p + Vector2(2, -17), Color("#6aa65a"), 3.0)
			draw_line(p + Vector2(7, 11), p + Vector2(6, -9), Color("#4b8e4a"), 3.0)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-17, -8), p + Vector2(-7, -13), p + Vector2(-3, -5), p + Vector2(-12, -2)]), Color("#a7d47b"))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-2, -15), p + Vector2(7, -19), p + Vector2(10, -10), p + Vector2(2, -7)]), Color("#8fc46b"))
			draw_colored_polygon(PackedVector2Array([p + Vector2(4, -5), p + Vector2(14, -9), p + Vector2(16, 0), p + Vector2(7, 2)]), Color("#b2db7e"))
		"crystal":
			draw_circle(p, 22, Color(0.38, 0.85, 0.94, 0.12 + 0.05 * sin(animation_time * 2.5)))
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -22), p + Vector2(13, -3), p + Vector2(7, 15), p + Vector2(-7, 15), p + Vector2(-13, -3)]), Color("#8fe6f2"))
			draw_line(p + Vector2(0, -17), p + Vector2(0, 9), Color("#e1fbff"), 2.0)
			draw_line(p + Vector2(1, -8), p + Vector2(7, -2), Color("#d5fcff"), 1.0)
	# Remaining-hit pips are a clear visual indication that a node is being harvested.
	var amount := int(node.get("amount", 1))
	var max_amount := maxi(1, int(node.get("max_amount", amount)))
	var pip_width := 7.0
	var pip_gap := 3.0
	var total_width := float(max_amount) * pip_width + float(max_amount - 1) * pip_gap
	var pip_y := p.y - (60.0 if is_tree else 34.0)
	for pip_index in range(max_amount):
		var pip_color := Color("#f0d17d") if pip_index < amount else Color("#45554a")
		draw_rect(Rect2(p.x - total_width * 0.5 + float(pip_index) * (pip_width + pip_gap), pip_y, pip_width, 4), pip_color)
	if resource_index == highlighted_resource_index:
		var pulse := 0.5 + 0.5 * sin(animation_time * 5.0)
		draw_arc(p + Vector2(0, 5), 24.0 + pulse * 2.5, 0.0, TAU, 32, Color(1.0, 0.87, 0.54, 0.9), 2.5)
		draw_circle(p + Vector2(0, -25), 3.5, Color("#ffe4a3"))
	if hit_flash > 0.0:
		draw_circle(p + Vector2(0, -8), 28.0, Color(1.0, 1.0, 0.9, hit_flash * 0.7))
func _draw_enemy(enemy: Dictionary) -> void:
	var p: Vector2 = enemy.position
	p.y += sin(animation_time * 3.2 + p.x * 0.01) * (3.0 if enemy.kind == "boss" else 1.8)
	draw_circle(p + Vector2(0, 12), 22 if enemy.kind == "boss" else 16, Color("#1b2b2588"))
	var regions := {"slime": Vector2(0, 128), "wolf": Vector2(64, 128), "boar": Vector2(128, 128), "wraith": Vector2(192, 128), "boss": Vector2(256, 128)}
	if enemy.kind == "mine_guardian":
		# Distinct bulky ore golem silhouette with readable orange eye slits.
		var rock_points := PackedVector2Array([
			p + Vector2(-25, 16), p + Vector2(-28, -10), p + Vector2(-15, -29),
			p + Vector2(-5, -24), p + Vector2(10, -31), p + Vector2(27, -12),
			p + Vector2(24, 16), p + Vector2(12, 27), p + Vector2(-14, 26)
		])
		draw_colored_polygon(rock_points, Color("#626f74"))
		draw_polyline(rock_points, Color("#34444a"), 4.0, true)
		draw_rect(Rect2(p.x - 15, p.y - 7, 9, 5), Color("#f0b65c"))
		draw_rect(Rect2(p.x + 6, p.y - 7, 9, 5), Color("#f0b65c"))
		draw_rect(Rect2(p.x - 7, p.y + 5, 14, 4), Color("#34444a"))
	elif original_atlas != null and regions.has(enemy.kind):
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
	return Vector2(760, 850)

func set_collision_debug(enabled: bool) -> void:
	show_collision_debug = enabled
	queue_redraw()

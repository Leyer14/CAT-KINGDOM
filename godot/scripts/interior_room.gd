extends Node2D
class_name KingdomInteriorRoom

const ROOM_WIDTH := 20
const ROOM_HEIGHT := 11
const ATLAS_COLUMNS := 8
const ATLAS_ROWS := 4

var room_id := ""
var room_title := ""
var spawn_position := Vector2(320, 276)
var exit_position := Vector2(320, 306)
var tile_layer: TileMapLayer
var blockers: Array[StaticBody2D] = []
var furniture_count := 0

func configure(room_data: Dictionary) -> void:
	room_id = String(room_data.get("id", "interior"))
	room_title = String(room_data.get("title", "CAT KINGDOM"))
	spawn_position = _read_position(room_data.get("spawn_position", [320, 276]), Vector2(320, 276))
	exit_position = _read_position(room_data.get("exit_position", [320, 306]), Vector2(320, 306))
	name = "Interior_" + room_id.capitalize()
	_build_tile_room(room_data)

func _read_position(value: Variant, fallback: Vector2) -> Vector2:
	if value is Array and value.size() >= 2:
		return Vector2(float(value[0]), float(value[1]))
	return fallback

func _build_tile_room(room_data: Dictionary) -> void:
	var texture := load("res://assets/village/interior_tiles.svg") as Texture2D
	if texture == null:
		push_error("CAT KINGDOM interior tile atlas is missing.")
		return
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(32, 32)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = texture
	atlas.texture_region_size = Vector2i(32, 32)
	atlas.separation = Vector2i.ZERO
	atlas.margins = Vector2i.ZERO
	for y in range(ATLAS_ROWS):
		for x in range(ATLAS_COLUMNS):
			atlas.create_tile(Vector2i(x, y))
	tile_set.add_source(atlas, 0)
	tile_layer = TileMapLayer.new()
	tile_layer.name = "InteriorTiles"
	tile_layer.tile_set = tile_set
	tile_layer.z_index = -8
	tile_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(tile_layer)

	var floor_cell: Vector2i = _read_cell(room_data.get("floor_tile", [0, 0]), Vector2i.ZERO)
	var wall_cell: Vector2i = _read_cell(room_data.get("wall_tile", [4, 0]), Vector2i(4, 0))
	for y in range(ROOM_HEIGHT):
		for x in range(ROOM_WIDTH):
			tile_layer.set_cell(Vector2i(x, y), 0, floor_cell)
	# The perimeter is authored as visible walls, with a single door opening.
	for x in range(ROOM_WIDTH):
		tile_layer.set_cell(Vector2i(x, 0), 0, wall_cell)
		tile_layer.set_cell(Vector2i(x, ROOM_HEIGHT - 1), 0, wall_cell)
	for y in range(1, ROOM_HEIGHT - 1):
		tile_layer.set_cell(Vector2i(0, y), 0, wall_cell)
		tile_layer.set_cell(Vector2i(ROOM_WIDTH - 1, y), 0, wall_cell)
	# Two door leaves sit in the south wall; the player's exit sensor is centered here.
	tile_layer.set_cell(Vector2i(9, ROOM_HEIGHT - 1), 0, Vector2i(7, 0))
	tile_layer.set_cell(Vector2i(10, ROOM_HEIGHT - 1), 0, Vector2i(7, 0))
	_add_wall_collisions()

	var furniture_value: Variant = room_data.get("furniture", [])
	if furniture_value is Array:
		for item in furniture_value:
			if not item is Dictionary:
				continue
			var cell := _read_cell(item.get("position", [1, 1]), Vector2i.ONE)
			var atlas_cell := _read_cell(item.get("tile", [0, 1]), Vector2i(0, 1))
			if cell.x < 1 or cell.x > ROOM_WIDTH - 2 or cell.y < 1 or cell.y > ROOM_HEIGHT - 2:
				continue
			tile_layer.set_cell(cell, 0, atlas_cell)
			furniture_count += 1
			if bool(item.get("solid", false)):
				var size := _read_position(item.get("size", [22, 18]), Vector2(22, 18))
				var center := Vector2(cell.x * 32 + 16, cell.y * 32 + 17)
				_add_blocker(center, size)

	# Rugs and doormats are non-blocking decals, so the doorway remains walkable.
	tile_layer.z_index = -8
	position = Vector2.ZERO
	queue_redraw()

func _read_cell(value: Variant, fallback: Vector2i) -> Vector2i:
	if value is Array and value.size() >= 2:
		return Vector2i(int(value[0]), int(value[1]))
	return fallback

func _add_wall_collisions() -> void:
	_add_blocker(Vector2(320, 8), Vector2(640, 16))
	_add_blocker(Vector2(8, 176), Vector2(16, 336))
	_add_blocker(Vector2(632, 176), Vector2(16, 336))
	_add_blocker(Vector2(152, 344), Vector2(304, 16))
	_add_blocker(Vector2(488, 344), Vector2(304, 16))

func _add_blocker(center: Vector2, dimensions: Vector2) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = dimensions
	shape.shape = rectangle
	body.add_child(shape)
	body.position = center
	add_child(body)
	blockers.append(body)

func _draw() -> void:
	# A restrained warm ceiling glow keeps the room distinct from the outdoor scene.
	draw_rect(Rect2(18, 18, 604, 324), Color(0.13, 0.10, 0.07, 0.08), false, 2.0)

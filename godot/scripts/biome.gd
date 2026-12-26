extends Node2D
class_name KingdomBiome
## One self-contained biome: tileset, hand-laid layers, collision, walkability and weather.
## Baked by tools/generate_biomes.py; edit the layout there, not in the JSON.
const TILE := 16
const CELL := 32
const HALF_CELL := 16
const ANIMATION_FPS := 4.0
## z_index per layer. The hero stands at 0..1, so crowns and arches draw over him.
const LAYER_Z := {
	"Ground": -9, "Path": -8, "Liquid": -7, "BridgeLiquid": -7, "Bridge": -6,
	"Details": -5, "Props": -4, "Overhead": 3, "OverheadTop": 4,
}
const WEATHER := {
	"frost_grove": {"colors": [Color("#ffffff"), Color("#cfe9f7")], "direction": Vector2(0.35, 1.0), "gravity": Vector2(6, 14), "speed": 26.0, "amount": 220},
	"ember_marsh": {"colors": [Color("#ff9a3d"), Color("#ffd27a")], "direction": Vector2(0.25, -1.0), "gravity": Vector2(4, -10), "speed": 16.0, "amount": 130},
}
var id := ""
var title := ""
var points: Dictionary = {}
var origin := Vector2i.ZERO
var size := Vector2i.ZERO
var map_texture: ImageTexture
var _solid: PackedStringArray
var _road: PackedStringArray
var _land: PackedStringArray


static func create(biome_id: String) -> KingdomBiome:
	var biome := KingdomBiome.new()
	biome.id = biome_id
	biome.name = biome_id.to_pascal_case()
	if not biome._load_data():
		biome.free()
		return null
	return biome


func _load_data() -> bool:
	var base := "res://assets/biomes/" + id
	var texture := load(base + ".png") as Texture2D
	var text := FileAccess.get_file_as_string(base + ".json")
	var data: Variant = JSON.parse_string(text) if not text.is_empty() else null
	if texture == null or not data is Dictionary:
		push_error("Biome assets are missing or invalid: " + base)
		return false
	title = data.title
	origin = Vector2i(int(data.origin[0]), int(data.origin[1]))
	size = Vector2i(int(data.size[0]), int(data.size[1]))
	for point_name: String in data.points:
		points[point_name] = Vector2(data.points[point_name][0], data.points[point_name][1])
	_solid = PackedStringArray(data.solid)
	_road = PackedStringArray(data.road)
	_land = PackedStringArray(data.land)
	var tile_set := _build_tile_set(texture, data)
	for layer_name: String in data.layers:
		_build_layer(layer_name, data.layers[layer_name], tile_set)
	_build_weather()
	_build_map_texture()
	return true


func _build_tile_set(texture: Texture2D, data: Dictionary) -> TileSet:
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(TILE, TILE)
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(0, 1)
	tile_set.set_physics_layer_collision_mask(0, 0)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = texture
	atlas.texture_region_size = Vector2i(TILE, TILE)
	tile_set.add_source(atlas, 0)
	var animated_rows: Array = data.animated_rows.map(func(row: float) -> int: return int(row))
	var frames := int(data.frames)
	for layer_name: String in data.layers:
		var cells: Array = data.layers[layer_name]
		for i in range(0, cells.size(), 4):
			var coords := Vector2i(int(cells[i + 2]), int(cells[i + 3]))
			if atlas.has_tile(coords):
				continue
			atlas.create_tile(coords)
			if coords.y in animated_rows:
				atlas.set_tile_animation_columns(coords, 1)
				atlas.set_tile_animation_frames_count(coords, frames)
				atlas.set_tile_animation_speed(coords, ANIMATION_FPS)
			_add_collision(atlas.get_tile_data(coords, 0), data.collision.get("%d,%d" % [coords.x, coords.y], []))
	return tile_set


func _add_collision(tile: TileData, polygons: Array) -> void:
	for flat: Array in polygons:
		var polygon := PackedVector2Array()
		for i in range(0, flat.size(), 2):
			polygon.append(Vector2(flat[i], flat[i + 1]) - Vector2.ONE * TILE * 0.5)
		var index := tile.get_collision_polygons_count(0)
		tile.add_collision_polygon(0)
		tile.set_collision_polygon_points(0, index, polygon)


func _build_layer(layer_name: String, cells: Array, tile_set: TileSet) -> void:
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = tile_set
	layer.scale = Vector2(2, 2)
	layer.z_index = LAYER_Z[layer_name]
	layer.collision_enabled = layer_name in ["Liquid", "Props"]
	for i in range(0, cells.size(), 4):
		layer.set_cell(Vector2i(int(cells[i]), int(cells[i + 1])), 0, Vector2i(int(cells[i + 2]), int(cells[i + 3])))
	add_child(layer)


func _build_weather() -> void:
	var style: Dictionary = WEATHER[id]
	var weather := CPUParticles2D.new()
	weather.name = "Weather"
	weather.z_index = 5
	weather.position = Vector2(origin * CELL) + Vector2(size * CELL) * 0.5
	weather.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	weather.emission_rect_extents = Vector2(size * CELL) * 0.42
	weather.amount = style.amount
	weather.lifetime = 5.0
	weather.preprocess = 5.0
	weather.direction = style.direction
	weather.spread = 25.0
	weather.gravity = style.gravity
	weather.initial_velocity_min = style.speed * 0.5
	weather.initial_velocity_max = style.speed
	weather.scale_amount_min = 2.0
	weather.scale_amount_max = 3.0
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
	var tint: Color = style.colors[0]
	var fade: Color = style.colors[1]
	ramp.colors = PackedColorArray([Color(tint, 0.0), Color(tint, 0.9), Color(fade, 0.8), Color(fade, 0.0)])
	weather.color_ramp = ramp
	add_child(weather)


func _build_map_texture() -> void:
	var land := Color("#dfeaf5") if id == "frost_grove" else Color("#74584b")
	var road := Color("#a3a9ba") if id == "frost_grove" else Color("#b8946a")
	var blocked := Color("#4b8fb8") if id == "frost_grove" else Color("#2a3b3c")
	var image := Image.create_empty(size.x * 2, size.y * 2, false, Image.FORMAT_RGBA8)
	for y in range(size.y * 2):
		for x in range(size.x * 2):
			if _solid[y][x] == "#":
				image.set_pixel(x, y, blocked)
			elif _road[y][x] == "#":
				image.set_pixel(x, y, road)
			elif _land[y][x] == "#":
				image.set_pixel(x, y, land)
	image.generate_mipmaps()
	map_texture = ImageTexture.create_from_image(image)


func bounds() -> Rect2:
	return Rect2(Vector2(origin * CELL), Vector2(size * CELL))


func _marked(grid: PackedStringArray, half_cell: Vector2i) -> bool:
	var local := half_cell - origin * 2
	if local.x < 0 or local.y < 0 or local.x >= size.x * 2 or local.y >= size.y * 2:
		return false
	return grid[local.y][local.x] == "#"


func is_solid(half_cell: Vector2i) -> bool:
	return _marked(_solid, half_cell)


func is_road(half_cell: Vector2i) -> bool:
	return _marked(_road, half_cell)


func contains(world_position: Vector2) -> bool:
	return _marked(_land, Vector2i((world_position / HALF_CELL).floor()))


func is_near(cell: Vector2i, margin: int) -> bool:
	for y in range(-margin, margin + 1):
		for x in range(-margin, margin + 1):
			if _marked(_land, (cell + Vector2i(x, y)) * 2):
				return true
	return false

extends Node2D
class_name KingdomWildwood
## The starting village and the forest around both biomes: terrain, buildings, plants, collision,
## walkability, lights and ambience. Baked by tools/generate_wildwood.py; edit the layout there.
##
## Wiring in world.gd, before the walk grid is flooded:
##   wildwood = KingdomWildwood.create()
##   add_child(wildwood)
##   wildwood.apply_to(walk_grid)
## Biome ground starts at z -9, so everything flat here lies below it.
const TILE := 16
const CELL := 32
const HALF_CELL := 16
const BASE := "res://assets/biomes/wildwood"
const LAYER_Z := {
	"Ground": -22, "Meadow": -21, "Floor": -20, "Soil": -19, "Path": -18, "Plaza": -17, "Liquid": -16, "BridgeLiquid": -16,
	"Cliff": -15, "Bridge": -14, "Details": -5, "Props": -4, "Overhead": 3, "OverheadTop": 4, "OverheadPeak": 5,
}
const SOLID_LAYERS: Array[String] = ["Liquid", "Cliff", "Props"]
const MAP_COLORS := {
	"g": Color("#6fae50"), "f": Color("#3d7240"), "r": Color("#c79b69"), "p": Color("#a69e8f"), "s": Color("#7f5643"),
	"w": Color("#3588a2"), "c": Color("#75695e"), "b": Color("#b85a3b"),
}
var title := ""
## Named places in world pixels (hero_spawn, trader, village_square, guardian_tree, ...).
var points: Dictionary = {}
var size := Vector2i.ZERO
var map_texture: ImageTexture
var _solid: PackedStringArray
var _road: PackedStringArray
var _glows: Array[Sprite2D] = []
var _fireflies: CPUParticles2D


static func create() -> KingdomWildwood:
	var wildwood := KingdomWildwood.new()
	wildwood.name = "Wildwood"
	wildwood.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not wildwood._load_data():
		wildwood.free()
		return null
	return wildwood


func _load_data() -> bool:
	var texture := load(BASE + ".png") as Texture2D
	var text := FileAccess.get_file_as_string(BASE + ".json")
	var data: Variant = JSON.parse_string(text) if not text.is_empty() else null
	if texture == null or not data is Dictionary:
		push_error("Wildwood assets are missing or invalid: " + BASE)
		return false
	title = data.title
	size = Vector2i(int(data.size[0]), int(data.size[1]))
	for point_name: String in data.points:
		points[point_name] = Vector2(data.points[point_name][0], data.points[point_name][1])
	_solid = PackedStringArray(data.solid)
	_road = PackedStringArray(data.road)
	var tile_set := _build_tile_set(texture, data)
	for layer_name: String in data.layers:
		_build_layer(layer_name, data.layers[layer_name], tile_set)
	_build_map_texture(PackedStringArray(data.map))
	_build_glows(data.lights)
	_build_ambience()
	set_night(0.0)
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
	for layer_name: String in data.layers:
		var cells: Array = data.layers[layer_name]
		for i in range(0, cells.size(), 4):
			var coords := Vector2i(int(cells[i + 2]), int(cells[i + 3]))
			if atlas.has_tile(coords):
				continue
			atlas.create_tile(coords)
			var key := "%d,%d" % [coords.x, coords.y]
			if data.animated.has(key):
				# [frames, tiles between frames, frames per second]: tall props animate as one piece.
				var animation: Array = data.animated[key]
				atlas.set_tile_animation_columns(coords, 1)
				atlas.set_tile_animation_separation(coords, Vector2i(0, int(animation[1])))
				atlas.set_tile_animation_frames_count(coords, int(animation[0]))
				atlas.set_tile_animation_speed(coords, float(animation[2]))
			_add_collision(atlas.get_tile_data(coords, 0), data.collision.get(key, []))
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
	layer.collision_enabled = layer_name in SOLID_LAYERS
	for i in range(0, cells.size(), 4):
		layer.set_cell(Vector2i(int(cells[i]), int(cells[i + 1])), 0, Vector2i(int(cells[i + 2]), int(cells[i + 3])))
	add_child(layer)


func _build_map_texture(rows: PackedStringArray) -> void:
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in range(size.y):
		for x in range(size.x):
			image.set_pixel(x, y, MAP_COLORS[rows[y][x]])
	image.generate_mipmaps()
	map_texture = ImageTexture.create_from_image(image)


func _build_glows(lights: Array) -> void:
	var falloff := Gradient.new()
	falloff.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	falloff.colors = PackedColorArray([Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.38), Color(1, 1, 1, 0.10), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = falloff
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for light: Array in lights:
		var glow := Sprite2D.new()
		glow.texture = texture
		glow.material = additive
		glow.position = Vector2(light[0], light[1])
		glow.scale = Vector2.ONE * float(light[2]) * 2.0 / texture.get_width()
		glow.z_index = 5
		add_child(glow)
		_glows.append(glow)


func _build_ambience() -> void:
	var petals := _drift("Petals", Rect2(4, 14, 44, 38), 70, [Color("#fddcdb"), Color("#f1b3bf")], Vector2(1.0, 0.45), 20.0)
	petals.gravity = Vector2(4, 9)
	_fireflies = _drift("Fireflies", Rect2(18, 74, 40, 18), 160, [Color("#f7ffa8"), Color("#9df5d8")], Vector2(0.2, -1.0), 9.0)
	_fireflies.gravity = Vector2.ZERO


func _drift(drift_name: String, cells: Rect2, amount: int, colors: Array[Color], direction: Vector2, speed: float) -> CPUParticles2D:
	var drift := CPUParticles2D.new()
	drift.name = drift_name
	drift.z_index = 5
	drift.position = cells.get_center() * CELL
	drift.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	drift.emission_rect_extents = cells.size * CELL * 0.5
	drift.amount = amount
	drift.lifetime = 6.0
	drift.preprocess = 6.0
	drift.direction = direction
	drift.spread = 30.0
	drift.initial_velocity_min = speed * 0.5
	drift.initial_velocity_max = speed
	drift.scale_amount_min = 2.0
	drift.scale_amount_max = 4.0
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
	ramp.colors = PackedColorArray([Color(colors[0], 0.0), Color(colors[0], 0.95), Color(colors[1], 0.85), Color(colors[1], 0.0)])
	drift.color_ramp = ramp
	add_child(drift)
	return drift


## 0 is noon, 1 is deep night: lamps and windows warm up, fireflies come out.
func set_night(amount: float) -> void:
	var strength := clampf(amount, 0.0, 1.0)
	for glow in _glows:
		glow.modulate = Color(1.0, 0.74, 0.40, 0.06 + 0.84 * strength)
	_fireflies.modulate.a = 0.25 + 0.75 * strength


## Copy walls and roads into the shared walk grid. Call before flooding it.
func apply_to(grid: KingdomWalkGrid) -> void:
	for y in range(size.y * 2):
		for x in range(size.x * 2):
			var half_cell := Vector2i(x, y)
			if is_solid(half_cell):
				grid.block(half_cell)
			if is_road(half_cell):
				grid.mark_road(half_cell)


func bounds() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(size * CELL))


func _marked(grid: PackedStringArray, half_cell: Vector2i) -> bool:
	if half_cell.x < 0 or half_cell.y < 0 or half_cell.x >= size.x * 2 or half_cell.y >= size.y * 2:
		return false
	return grid[half_cell.y][half_cell.x] == "#"


func is_solid(half_cell: Vector2i) -> bool:
	return _marked(_solid, half_cell)


func is_road(half_cell: Vector2i) -> bool:
	return _marked(_road, half_cell)

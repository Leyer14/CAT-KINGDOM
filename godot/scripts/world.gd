extends Node2D
class_name KingdomWorld
const WORLD_SIZE := Vector2(3200, 3200)
const ATLAS_COLUMNS := 57
const ATLAS_ROWS := 31
var resources: Array[Dictionary] = []
var enemies: Array[Dictionary] = []
var structures: Array[Dictionary] = []
var map_loaded := false
var atlas_tile_set: TileSet
func _ready() -> void:
	_build_kenney_map()
	_generate_world_entities()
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
	var map_width: int = int(parsed.width)
	var layers: Array = parsed.layers
	for layer_index in range(layers.size()):
		var layer_info: Dictionary = layers[layer_index]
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
func _generate_world_entities() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 140126
	for i in range(36):
		var p := Vector2(rng.randf_range(250, 3000), rng.randf_range(250, 3000))
		if _inside_clearing(p):
			continue
		var kind: String = ["tree", "rock", "berry"][rng.randi_range(0, 2)]
		resources.append({"position": p, "kind": kind, "amount": 3 if kind == "tree" else 2, "alive": true})
	for i in range(14):
		var p := Vector2(rng.randf_range(1000, 3000), rng.randf_range(500, 3000))
		if _inside_clearing(p):
			p += Vector2(900, 700)
		enemies.append({"position": p, "kind": ["slime", "boar", "wolf"][i % 3], "hp": 42 if i % 3 == 0 else 65, "max_hp": 42 if i % 3 == 0 else 65, "alive": true, "respawn": 0.0})
func _inside_clearing(p: Vector2) -> bool:
	return Rect2(250, 180, 850, 850).has_point(p)
func _process(delta: float) -> void:
	var changed := false
	for enemy in enemies:
		if not enemy.alive:
			enemy.respawn -= delta
			if enemy.respawn <= 0.0:
				enemy.alive = true
				enemy.hp = enemy.max_hp
				changed = true
	if changed:
		queue_redraw()
func _draw() -> void:
	for structure in structures:
		_draw_structure(structure)
	for node in resources:
		if node.alive:
			_draw_resource(node)
	for enemy in enemies:
		if enemy.alive:
			_draw_enemy(enemy)
func _draw_structure(structure: Dictionary) -> void:
	if structure.kind != "campfire":
		return
	var p: Vector2 = structure.position
	draw_circle(p, 26, Color(1.0, 0.48, 0.16, 0.13))
	draw_rect(Rect2(p.x - 15, p.y - 3, 30, 7), Color("#70472f"))
	draw_rect(Rect2(p.x - 12, p.y + 2, 24, 6), Color("#4b3428"))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-7, 0), p + Vector2(-5, -17), p + Vector2(0, -8), p + Vector2(5, -22), p + Vector2(8, 0)]), Color("#ed8a43"))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-3, 0), p + Vector2(0, -11), p + Vector2(4, 0)]), Color("#ffda79"))
func _draw_resource(node: Dictionary) -> void:
	var p: Vector2 = node.position
	match node.kind:
		"tree":
			draw_rect(Rect2(p.x - 5, p.y - 2, 10, 25), Color("#755039"))
			draw_circle(p + Vector2(0, -9), 20, Color("#31583b"))
			draw_circle(p + Vector2(-10, -5), 13, Color("#4c854c"))
		"rock":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-15, 8), p + Vector2(-10, -9), p + Vector2(4, -15), p + Vector2(17, -2), p + Vector2(12, 10)]), Color("#a0aaa0"))
		"berry":
			draw_circle(p, 12, Color("#316b3c"))
			draw_circle(p + Vector2(-6, -7), 5, Color("#c85d78"))
			draw_circle(p + Vector2(5, -5), 5, Color("#d96c86"))
func _draw_enemy(enemy: Dictionary) -> void:
	var p: Vector2 = enemy.position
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

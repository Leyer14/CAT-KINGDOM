extends RefCounted
## Shared cardinal A* on the same half-tile footprint used by terrain collision.
## Dynamic solid resources are refreshed before every plan; motion checks them again.
var world: Node2D
var grid := AStarGrid2D.new()
var _terrain := PackedByteArray()
var _dynamic: Array[Vector2i] = []
var _fixtures: Array[Vector2] = []
const SIDE := 200

func _init(source: Node2D, fixtures: Array[Vector2] = []) -> void:
	world = source
	_fixtures = fixtures.duplicate()
	grid.region = Rect2i(0, 0, SIDE, SIDE)
	grid.cell_size = Vector2(16, 16)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	_terrain.resize(SIDE * SIDE)
	for y in range(SIDE):
		for x in range(SIDE):
			var cell := Vector2i(x, y)
			var point := Vector2(cell * 16)
			var solid: bool = not world.walk_grid.is_reachable(point) or _fixture_blocked(point)
			_terrain[y * SIDE + x] = 1 if solid else 0
			grid.set_point_solid(cell, solid)
	refresh()

func clear(point: Vector2) -> bool:
	if not world.walk_grid.is_reachable(point) or _fixture_blocked(point):
		return false
	for resource in world.resources:
		if resource.alive and resource.kind in world.SOLID_RESOURCES and point.distance_to(resource.position + Vector2(0, 6)) < 24:
			return false
	return true

func _fixture_blocked(point: Vector2) -> bool:
	for fixture in _fixtures:
		if point.distance_to(fixture) < 24.0:
			return true
	return false

func refresh() -> void:
	for cell in _dynamic:
		grid.set_point_solid(cell, _terrain[cell.y * SIDE + cell.x] == 1)
	_dynamic.clear()
	for resource in world.resources:
		if not resource.alive or not resource.kind in world.SOLID_RESOURCES:
			continue
		var center := Vector2i((resource.position / 16.0).round())
		for y in range(center.y - 3, center.y + 4):
			for x in range(center.x - 3, center.x + 4):
				var cell := Vector2i(x, y)
				if grid.is_in_boundsv(cell) and Vector2(cell * 16).distance_to(resource.position + Vector2(0, 6)) < 24:
					grid.set_point_solid(cell, true)
					_dynamic.append(cell)

func nearest(point: Vector2) -> Vector2:
	var origin := Vector2i((point / 16.0).round())
	for radius in range(32):
		for y in range(-radius, radius + 1):
			for x in range(-radius, radius + 1):
				if maxi(absi(x), absi(y)) != radius:
					continue
				var cell := origin + Vector2i(x, y)
				if grid.is_in_boundsv(cell) and not grid.is_point_solid(cell):
					return Vector2(cell * 16)
	return world.get_spawn_point()

func route(start: Vector2, destination: Vector2) -> PackedVector2Array:
	refresh()
	var a := Vector2i((nearest(start) / 16.0).round())
	var b := Vector2i((nearest(destination) / 16.0).round())
	return grid.get_point_path(a, b)

extends RefCounted
class_name KingdomWalkGrid
## Half-tile walkability of the overworld. Spawning, enemies and save repair ask this grid;
## the hero uses the physics shapes built from the same tiles.
const HALF_CELL := 16
const SIDE := 200
## Slightly smaller than two half cells, so bodies fit any gap one full tile wide.
const FOOTPRINT := 10.0
const MAX_SEARCH := 60
var _solid := PackedByteArray()
var _road := PackedByteArray()
var _reachable := PackedByteArray()


func _init() -> void:
	_solid.resize(SIDE * SIDE)
	_road.resize(SIDE * SIDE)
	_reachable.resize(SIDE * SIDE)


static func _inside(half_cell: Vector2i) -> bool:
	return half_cell.x >= 0 and half_cell.y >= 0 and half_cell.x < SIDE and half_cell.y < SIDE


func block(half_cell: Vector2i) -> void:
	if _inside(half_cell):
		_solid[half_cell.y * SIDE + half_cell.x] = 1


func block_cell(cell: Vector2i) -> void:
	for offset: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		block(cell * 2 + offset)


func mark_road(half_cell: Vector2i) -> void:
	if _inside(half_cell):
		_road[half_cell.y * SIDE + half_cell.x] = 1


func is_blocked(half_cell: Vector2i) -> bool:
	return not _inside(half_cell) or _solid[half_cell.y * SIDE + half_cell.x] == 1


func is_walkable(position: Vector2) -> bool:
	for offset: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		if is_blocked(Vector2i(((position + offset * FOOTPRINT) / HALF_CELL).floor())):
			return false
	return true


func _node_open(node: Vector2i) -> bool:
	return is_walkable(Vector2(node * HALF_CELL))


## Flood from the hero's spawn: everything placed later must land on a reached node.
func flood_from(position: Vector2) -> void:
	_reachable.fill(0)
	var start := _search(Vector2i((position / HALF_CELL).round()), _node_open)
	var queue: Array[Vector2i] = [start]
	_reachable[start.y * SIDE + start.x] = 1
	var head := 0
	while head < queue.size():
		var node := queue[head]
		head += 1
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := node + step
			if _inside(next) and _reachable[next.y * SIDE + next.x] == 0 and _node_open(next):
				_reachable[next.y * SIDE + next.x] = 1
				queue.append(next)


func _node_reachable(node: Vector2i) -> bool:
	return _inside(node) and _reachable[node.y * SIDE + node.x] == 1


func is_reachable(position: Vector2) -> bool:
	return is_walkable(position) and _node_reachable(Vector2i((position / HALF_CELL).round()))


## Room for a solid resource: off the road, with a free lane on every side.
func has_room(node: Vector2i) -> bool:
	if not _node_reachable(node):
		return false
	for y in range(-2, 3):
		for x in range(-2, 3):
			var near := node + Vector2i(x, y)
			if not _node_reachable(near) or _road[near.y * SIDE + near.x] == 1:
				return false
	return true


## An optional placement rule keeps enemies outside sanctuaries and dynamic props.
func nearest_reachable(position: Vector2, accepts := Callable()) -> Vector2:
	var allowed := func(node: Vector2i) -> bool:
		return _node_reachable(node) and (not accepts.is_valid() or accepts.call(Vector2(node * HALF_CELL)))
	if is_reachable(position) and (not accepts.is_valid() or accepts.call(position)):
		return position
	return Vector2(_search(Vector2i((position / HALF_CELL).round()), allowed) * HALF_CELL)


## Nearest roomy spot at least `spacing` away from every point in `taken`.
func nearest_room(position: Vector2, taken: Array[Vector2] = [], spacing := 56.0) -> Vector2:
	var fits := func(node: Vector2i) -> bool:
		if not has_room(node):
			return false
		for other in taken:
			if other.distance_to(Vector2(node * HALF_CELL)) < spacing:
				return false
		return true
	return Vector2(_search(Vector2i((position / HALF_CELL).round()), fits) * HALF_CELL)


func _search(start: Vector2i, accepts: Callable) -> Vector2i:
	for radius in range(MAX_SEARCH):
		var best := start
		var best_distance := INF
		for y in range(-radius, radius + 1):
			var step := 1 if absi(y) == radius else maxi(1, radius * 2)
			for x in range(-radius, radius + 1, step):
				var node := start + Vector2i(x, y)
				var distance := Vector2(x, y).length_squared()
				if distance < best_distance and accepts.call(node):
					best = node
					best_distance = distance
		if best_distance < INF:
			return best
	push_error("No walkable ground near %s" % str(start * HALF_CELL))
	return start

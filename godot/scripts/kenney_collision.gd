extends RefCounted
class_name KenneyCollision
## Which Kenney village tiles block movement, by map layer (atlas coordinates).
const TRUNKS: Array[Vector2i] = [Vector2i(13, 11), Vector2i(14, 11), Vector2i(15, 11), Vector2i(16, 11), Vector2i(23, 11), Vector2i(27, 11)]
## Tree tops: drawn above the hero, never solid.
const CROWNS: Array[Vector2i] = [Vector2i(13, 10), Vector2i(14, 10), Vector2i(15, 10), Vector2i(16, 10), Vector2i(23, 10), Vector2i(27, 10)]
## Small objects: only the lower middle of the tile is solid.
const SMALL: Array[Vector2i] = [
	Vector2i(13, 9), Vector2i(23, 9), Vector2i(25, 9), Vector2i(27, 9), Vector2i(20, 0), Vector2i(21, 0), Vector2i(23, 0),
	Vector2i(14, 8), Vector2i(53, 16), Vector2i(53, 19), Vector2i(53, 21), Vector2i(26, 7), Vector2i(53, 9),
]
const FENCES: Array[Vector2i] = [
	Vector2i(48, 23), Vector2i(48, 24), Vector2i(51, 24), Vector2i(51, 12), Vector2i(52, 12), Vector2i(51, 14), Vector2i(52, 14),
]
const GRASS := [Vector2i(5, 0), Vector2i(5, 1)]
const PASSABLE_OBJECTS: Array[Vector2i] = [
	Vector2i(5, 7), Vector2i(6, 7), Vector2i(7, 7), Vector2i(9, 7), Vector2i(6, 8), Vector2i(9, 8), Vector2i(9, 11), Vector2i(5, 12),
	Vector2i(6, 18), Vector2i(9, 14), Vector2i(28, 9), Vector2i(29, 9), Vector2i(22, 10), Vector2i(22, 11), Vector2i(28, 10),
	Vector2i(25, 11), Vector2i(53, 14), Vector2i(53, 18),
]


static func is_solid(layer_index: int, coords: Vector2i) -> bool:
	match layer_index:
		0:
			return not coords in GRASS
		1, 4:
			return false
	return not coords in PASSABLE_OBJECTS and not coords in CROWNS


static func polygon(coords: Vector2i) -> PackedVector2Array:
	if coords in TRUNKS or coords in SMALL:
		return _box(-4, 0, 4, 7)
	if coords in FENCES:
		return _box(-8, -2, 8, 7)
	return _box(-8, -8, 8, 8)


static func _box(left: float, top: float, right: float, bottom: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(left, top), Vector2(right, top), Vector2(right, bottom), Vector2(left, bottom)])

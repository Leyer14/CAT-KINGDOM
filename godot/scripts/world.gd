extends Node2D
class_name KingdomWorld
const WORLD_SIZE := Vector2(3200, 2400)
const TILE := 32
var props: Array[Dictionary] = []
func _ready() -> void:
	_generate_world()
	queue_redraw()
func _generate_world() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 140126
	for i in range(520):
		var p := Vector2(rng.randf_range(24, WORLD_SIZE.x - 24), rng.randf_range(24, WORLD_SIZE.y - 24))
		if _inside_clearing(p):
			continue
		var kind := ["grass", "flower", "rock", "tree", "mushroom"][rng.randi_range(0, 4)]
		props.append({"position": p, "kind": kind, "scale": rng.randf_range(0.8, 1.25)})
func _inside_clearing(p: Vector2) -> bool:
	return Rect2(1260, 900, 680, 520).has_point(p) or Rect2(0, 1120, WORLD_SIZE.x, 120).has_point(p)
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color("#47794b"))
	for y in range(0, int(WORLD_SIZE.y), TILE):
		for x in range(0, int(WORLD_SIZE.x), TILE):
			var v := int((x / TILE * 17 + y / TILE * 31) % 7)
			if v == 0:
				draw_rect(Rect2(x + 5, y + 7, 3, 2), Color("#6a9654"))
			elif v == 3:
				draw_rect(Rect2(x + 20, y + 21, 2, 2), Color("#3d6c43"))
	var river := PackedVector2Array([Vector2(0, 1090), Vector2(520, 1115), Vector2(980, 1080), Vector2(1450, 1130), Vector2(1940, 1100), Vector2(2500, 1140), Vector2(3200, 1100)])
	draw_polyline(river, Color("#b5a16b"), 72.0, true)
	draw_polyline(river, Color("#4c9dba"), 58.0, true)
	draw_polyline(river, Color("#78c4d1"), 3.0, true)
	draw_rect(Rect2(1260, 900, 680, 520), Color("#679052"))
	draw_rect(Rect2(1460, 1010, 300, 300), Color("#9b8156"))
	draw_rect(Rect2(1470, 1020, 280, 280), Color("#b19768"))
	for prop in props:
		_draw_prop(prop)
	_draw_village()
func _draw_prop(prop: Dictionary) -> void:
	var p: Vector2 = prop.position
	var s: float = prop.scale
	match prop.kind:
		"tree":
			draw_circle(p + Vector2(0, 8), 18 * s, Color("#31583b"))
			draw_circle(p + Vector2(-7, 0), 16 * s, Color("#3d7044"))
			draw_circle(p + Vector2(8, -5), 14 * s, Color("#4e844b"))
			draw_rect(Rect2(p.x - 4 * s, p.y + 8 * s, 8 * s, 17 * s), Color("#755039"))
		"rock":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-9, 5), p + Vector2(-5, -5), p + Vector2(5, -8), p + Vector2(11, 3), p + Vector2(7, 8)]), Color("#89928a"))
		"flower":
			draw_circle(p, 3 * s, Color("#f3d48b"))
			draw_circle(p + Vector2(-4, -2), 2 * s, Color("#e8a4b0"))
			draw_circle(p + Vector2(4, -2), 2 * s, Color("#e8a4b0"))
		"mushroom":
			draw_rect(Rect2(p.x - 2, p.y, 4, 7), Color("#e9d8b8"))
			draw_circle(p + Vector2(0, -1), 6 * s, Color("#c96d55"))
func _draw_village() -> void:
	_draw_house(Vector2(1370, 1000), Color("#a65f45"))
	_draw_house(Vector2(1770, 1000), Color("#527b82"))
	_draw_house(Vector2(1370, 1290), Color("#b58a4c"))
	draw_rect(Rect2(1550, 1150, 42, 42), Color("#76503a"))
	draw_circle(Vector2(1571, 1169), 15, Color("#f4b65d"))
	draw_circle(Vector2(1571, 1169), 8, Color("#ffe39a"))
func _draw_house(p: Vector2, roof: Color) -> void:
	draw_rect(Rect2(p.x, p.y + 20, 118, 86), Color("#d4b77e"))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-12, 24), p + Vector2(58, -26), p + Vector2(130, 24)]), roof)
	draw_rect(Rect2(p.x + 48, p.y + 62, 24, 44), Color("#604431"))
	draw_rect(Rect2(p.x + 12, p.y + 48, 22, 22), Color("#9bd0ce"))
func get_spawn_point() -> Vector2:
	return Vector2(1600, 1190)

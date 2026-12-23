extends Node2D
class_name KingdomWorld
const WORLD_SIZE := Vector2(3200, 2400)
const TILE := 32
var props: Array[Dictionary] = []
var resources: Array[Dictionary] = []
var enemies: Array[Dictionary] = []
func _ready() -> void:
	_generate_world()
	queue_redraw()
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
func _generate_world() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 140126
	for i in range(520):
		var p := Vector2(rng.randf_range(24, WORLD_SIZE.x - 24), rng.randf_range(24, WORLD_SIZE.y - 24))
		if _inside_clearing(p):
			continue
		var kind: String = ["grass", "flower", "rock", "tree", "mushroom"][rng.randi_range(0, 4)]
		props.append({"position": p, "kind": kind, "scale": rng.randf_range(0.8, 1.25)})
	for i in range(28):
		var angle := TAU * float(i) / 28.0
		var p := Vector2(1600, 1190) + Vector2(cos(angle) * rng.randf_range(240, 900), sin(angle) * rng.randf_range(210, 760))
		if _inside_clearing(p):
			continue
		var kind: String = ["tree", "rock", "berry"][rng.randi_range(0, 2)]
		resources.append({"position": p, "kind": kind, "amount": 3 if kind == "tree" else 2, "alive": true})
	for i in range(12):
		var p := Vector2(rng.randf_range(500, 2800), rng.randf_range(300, 2100))
		if _inside_clearing(p):
			p += Vector2(360, 260)
		enemies.append({"position": p, "kind": ["slime", "boar", "wolf"][i % 3], "hp": 42 if i % 3 == 0 else 65, "max_hp": 42 if i % 3 == 0 else 65, "alive": true, "respawn": 0.0})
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
	for node in resources:
		if node.alive:
			_draw_resource(node)
	for enemy in enemies:
		if enemy.alive:
			_draw_enemy(enemy)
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

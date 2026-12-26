extends Node2D
class_name KingdomWorld
const WORLD_SIZE := Vector2(6400, 3200)
const FOREST_PORTAL := Vector2(3100, 500)
const DUNGEON_PORTAL := Vector2(3408, 528)
## Homes, market and fields are a sanctuary, not a random enemy spawning area.
const VILLAGE_SAFE := Rect2(64, 448, 1920, 1600)
var resources: Array[Dictionary] = []
var enemies: Array[Dictionary] = []
var structures: Array[Dictionary] = []
var map_loaded := false
var dungeon_loaded := false
var original_atlas: Texture2D
var creatures := preload("res://scripts/creature_art.gd").new()
const FOREST_SIZE := 3200.0
const VILLAGE_SPAWN := Vector2(760, 850)
const BIOME_IDS: Array[String] = ["frost_grove", "ember_marsh"]
const RESOURCE_COLUMNS := {"tree": 0, "rock": 1, "berry": 2, "herb": 3, "crystal": 4}
const RESOURCE_SPRITE := Vector2(32, 48)
const SOLID_RESOURCES: Array[String] = ["tree", "rock", "crystal"]
var biomes: Array[KingdomBiome] = []
var wildwood: KingdomWildwood
var bog: KingdomBogShrine
var ruins: KingdomRuins
var walk_grid := KingdomWalkGrid.new()
var spawn_point := VILLAGE_SPAWN
var resource_atlas: Texture2D
var resource_bodies: Node2D
func _ready() -> void:
	original_atlas = load("res://assets/vendor/original/cat-kingdom-atlas.svg") as Texture2D
	resource_atlas = load("res://assets/biomes/resources.png") as Texture2D
	resource_bodies = Node2D.new()
	resource_bodies.name = "ResourceBodies"
	add_child(resource_bodies)
	_build_biomes()
	_build_wildwood()
	_build_dungeon_map()
	walk_grid.flood_from(VILLAGE_SPAWN)
	spawn_point = walk_grid.nearest_reachable(VILLAGE_SPAWN)
	_generate_world_entities()
	settle_entities()
	var tells := Node2D.new()
	tells.set_script(preload("res://scripts/creature_tells.gd"))
	tells.name = "CreatureTells"
	tells.z_index = 4
	add_child(tells)
func _build_wildwood() -> void:
	wildwood = KingdomWildwood.create()
	if wildwood == null:
		# A missing exported resource must be visible, never a silent legacy-map fallback.
		push_error("The starting world could not be loaded.")
		return
	add_child(wildwood)
	wildwood.apply_to(walk_grid)
	map_loaded = true

func _build_biomes() -> void:
	for biome_id in BIOME_IDS:
		var biome := KingdomBiome.create(biome_id)
		if biome == null:
			continue
		biomes.append(biome)
		add_child(biome)
		for y in range(biome.origin.y * 2, (biome.origin.y + biome.size.y) * 2):
			for x in range(biome.origin.x * 2, (biome.origin.x + biome.size.x) * 2):
				if biome.is_solid(Vector2i(x, y)):
					walk_grid.block(Vector2i(x, y))
				if biome.is_road(Vector2i(x, y)):
					walk_grid.mark_road(Vector2i(x, y))
func _build_dungeon_map() -> void:
	ruins = KingdomRuins.new()
	add_child(ruins)
	dungeon_loaded = ruins.rooms.size() == 6
	bog = KingdomBogShrine.new()
	add_child(bog)
func _generate_world_entities() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 140126
	for i in range(36):
		var p := Vector2(rng.randf_range(250, 3000), rng.randf_range(250, 3000))
		if Rect2(640, 720, 400, 320).has_point(p):
			continue
		var kind: String = ["tree", "rock", "berry"][rng.randi_range(0, 2)]
		resources.append({"position": p, "kind": kind, "amount": 3 if kind == "tree" else 2, "alive": true, "respawn": 0.0})
	for i in range(12):
		var p := Vector2(rng.randf_range(1000, 3000), rng.randf_range(500, 3000))
		if is_village_safe(p):
			p.y = VILLAGE_SAFE.end.y + rng.randf_range(96, 800)
		var kind: String = ["slime", "boar", "wolf", "wraith"][i % 4]
		var hp := 42 if kind == "slime" else 65
		enemies.append({"position": p, "kind": kind, "hp": hp, "max_hp": hp, "alive": true, "respawn": 0.0})
	# New resource pockets and guarded landmarks in the frost grove and ember marsh.
	for i in range(8):
		var frost_pos := Vector2(rng.randf_range(2180, 2920), rng.randf_range(380, 1120))
		var frost_kind: String = "crystal" if i % 3 == 0 else ("rock" if i % 3 == 1 else "herb")
		resources.append({"position": frost_pos, "kind": frost_kind, "amount": 2, "alive": true, "respawn": 0.0})
		var marsh_pos := Vector2(rng.randf_range(2150, 2920), rng.randf_range(2050, 2860))
		var marsh_kind: String = "herb" if i % 2 == 0 else "berry"
		resources.append({"position": marsh_pos, "kind": marsh_kind, "amount": 2, "alive": true, "respawn": 0.0})
	for i in range(6):
		var frost_enemy_pos := Vector2(rng.randf_range(2200, 2960), rng.randf_range(420, 1080))
		var frost_hp := 82 if i % 2 == 0 else 65
		enemies.append({"position": frost_enemy_pos, "kind": "wraith" if i % 2 == 0 else "wolf", "hp": frost_hp, "max_hp": frost_hp, "alive": true, "respawn": 0.0})
		var marsh_enemy_pos := Vector2(rng.randf_range(2200, 2960), rng.randf_range(2100, 2880))
		enemies.append({"position": marsh_enemy_pos, "kind": "boar" if i % 2 == 0 else "slime", "hp": 72 if i % 2 == 0 else 52, "max_hp": 72 if i % 2 == 0 else 52, "alive": true, "respawn": 0.0})
	ruins.ensure_enemies(self)
	bog.ensure_enemies(self)

func biome_at(world_position: Vector2) -> KingdomBiome:
	for biome in biomes:
		if biome.contains(world_position):
			return biome
	return null
func is_walkable(world_position: Vector2) -> bool:
	if bog != null and bog.contains(world_position):
		return bog.is_walkable(world_position)
	if world_position.x >= FOREST_SIZE:
		return ruins.is_walkable(world_position)
	return walk_grid.is_walkable(world_position)
## Terrain-only melee visibility, sampled more finely than a half tile.
func clear_terrain_between(a: Vector2, b: Vector2) -> bool:
	var steps := maxi(1, ceili(a.distance_to(b) / 8.0))
	for i in range(1, steps):
		if not is_walkable(a.lerp(b, float(i)/steps)):
			return false
	return true
## Step an enemy, sliding along obstacles instead of passing through them.
func move_enemy(enemy: Dictionary, motion: Vector2) -> void:
	var count := maxi(1, ceili(motion.length() / 8.0))
	var part := motion / count
	for i in range(count):
		for step: Vector2 in [part, Vector2(part.x, 0), Vector2(0, part.y)]:
			if step != Vector2.ZERO and _enemy_ground(enemy.position + step):
				enemy.position += step
				break

func is_village_safe(world_position: Vector2) -> bool:
	return VILLAGE_SAFE.has_point(world_position)

func _enemy_ground(world_position: Vector2) -> bool:
	if not is_walkable(world_position) or is_village_safe(world_position):
		return false
	for node in resources:
		if node.alive and node.kind in SOLID_RESOURCES and world_position.distance_to(node.position + Vector2(0, 6)) < 20.0:
			return false
	return true

## Move entities off obstacles. Runs after generation and after loading a save made on an older map.
func settle_entities() -> void:
	var taken: Array[Vector2] = [FOREST_PORTAL]
	for node in resources:
		if node.position.x < FOREST_SIZE:
			node.position = walk_grid.nearest_room(node.position, taken)
			taken.append(node.position)
	for enemy in enemies:
		if enemy.position.x < FOREST_SIZE:
			enemy.position = walk_grid.nearest_reachable(enemy.position, _enemy_ground)
	refresh_resources()
func safe_position(world_position: Vector2) -> Vector2:
	if bog != null and bog.contains(world_position):
		return bog.safe_position(world_position)
	return ruins.safe_position(world_position) if world_position.x >= FOREST_SIZE else walk_grid.nearest_reachable(world_position)
func refresh_resources() -> void:
	for body in resource_bodies.get_children():
		body.queue_free()
	for node in resources:
		if not node.alive or not node.kind in SOLID_RESOURCES:
			continue
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = node.position + Vector2(0, 6)
		var collision := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 9.0
		collision.shape = circle
		body.add_child(collision)
		resource_bodies.add_child(body)
	queue_redraw()
func _process(delta: float) -> void:
	var resources_changed := false
	for node in resources:
		if not node.alive:
			node.respawn = maxf(0.0, float(node.get("respawn", 0.0)) - delta)
			if node.respawn <= 0.0:
				node.alive = true
				node.amount = 3 if node.kind == "tree" else 2
				resources_changed = true
	for enemy in enemies:
		creatures.tick(enemy, delta)
		if not enemy.alive and not enemy.get("ruins", false):
			enemy.respawn -= delta
			if enemy.respawn <= 0.0:
				enemy.alive = true
				enemy.hp = enemy.max_hp
				creatures.reset(enemy)
	if resources_changed:
		refresh_resources()
	# Authored animation frames advance even when no entity is moving.
	queue_redraw()

func _draw() -> void:
	_draw_portal(FOREST_PORTAL)
	for structure in structures:
		_draw_structure(structure)
	for node in resources:
		if node.alive:
			_draw_resource(node)
	for enemy in enemies:
		_draw_enemy(enemy)
func _draw_portal(p: Vector2) -> void:
	draw_circle(p, 38, Color(0.42, 0.22, 0.78, 0.18))
	draw_arc(p, 30, 0.0, TAU, 48, Color("#a88be8"), 4.0)
	if original_atlas != null:
		draw_texture_rect_region(original_atlas, Rect2(p - Vector2(24, 30), Vector2(48, 48)), Rect2(64, 192, 64, 64))
func _draw_structure(structure: Dictionary) -> void:
	if structure.kind != "campfire":
		return
	var p: Vector2 = structure.position
	if original_atlas != null:
		draw_circle(p, 28, Color(1.0, 0.48, 0.16, 0.16))
		draw_texture_rect_region(original_atlas, Rect2(p - Vector2(32, 38), Vector2(64, 64)), Rect2(448, 256, 64, 64))
	else:
		draw_circle(p, 26, Color(1.0, 0.48, 0.16, 0.13))
		draw_rect(Rect2(p.x - 15, p.y - 3, 30, 7), Color("#70472f"))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-7, 0), p + Vector2(-5, -17), p + Vector2(0, -8), p + Vector2(5, -22), p + Vector2(8, 0)]), Color("#ed8a43"))
func _draw_resource(node: Dictionary) -> void:
	if resource_atlas == null or not RESOURCE_COLUMNS.has(node.kind):
		return
	var row := 0
	for biome in biomes:
		if biome.is_near(Vector2i((node.position / 32.0).floor()), 1):
			row = BIOME_IDS.find(biome.id) + 1
	var region := Rect2(Vector2(RESOURCE_COLUMNS[node.kind], row) * RESOURCE_SPRITE, RESOURCE_SPRITE)
	draw_texture_rect_region(resource_atlas, Rect2(node.position - Vector2(32, 82), RESOURCE_SPRITE * 2.0), region)
func _draw_enemy(enemy: Dictionary) -> void:
	if enemy.get("bog", false):
		return
	creatures.draw(self, enemy)
func get_spawn_point() -> Vector2:
	return spawn_point

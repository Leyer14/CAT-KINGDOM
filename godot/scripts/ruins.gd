extends Node2D
class_name KingdomRuins
## Ancient Ruins is a self-contained, authored dungeon. The same solid cells build
## TileMap physics, enemy movement and save-position repair. Progress uses stable IDs.
const CELL := 32
const SIZE := Vector2i(30, 20)
const ROOM_SIZE := Vector2(960, 640)
const START := Vector2i(4, 10)
const TITLES := ["Заросший вестибюль", "Галерея шипов", "Лунный архив", "Затопленная кузня", "Святилище стража", "Тайник корней"]
const ORIGINS := [Vector2(3328, 192), Vector2(4384, 192), Vector2(5440, 192), Vector2(3328, 1280), Vector2(4384, 1280), Vector2(5440, 1280)]
const RUNE_ORDER: Array[int] = [0, 1, 2]
const ENEMY_SPAWNS := [
	{"id": "hall_sentinel", "room": 1, "cell": Vector2i(20, 9), "kind": "wraith", "hp": 56},
	{"id": "archive_sentinel", "room": 2, "cell": Vector2i(20, 13), "kind": "wraith", "hp": 56},
	{"id": "forge_left", "room": 3, "cell": Vector2i(11, 10), "kind": "wolf", "hp": 70},
	{"id": "forge_right", "room": 3, "cell": Vector2i(21, 10), "kind": "wraith", "hp": 70},
	{"id": "ancient_guardian", "room": 4, "cell": Vector2i(20, 10), "kind": "boss", "hp": 252},
]
var current_room := 0
var visited: Array[int] = [0]
var opened: Array[String] = []
var defeated: Array[String] = []
var keys: Array[String] = []
var rune_step := 0
var puzzle_solved := false
var secret_open := false
var bronze_open := false
var forge_open := false
var victory_claimed := false
var clock := 0.0
var hazard_cooldown := 0.0
var rooms: Array[Dictionary] = []
var tiles: TileSet
var prop_atlas: Texture2D
var torch_glow: Texture2D
var layers: Array[TileMapLayer] = []
var hint := ""

func _ready() -> void:
	name = "AncientRuins"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	prop_atlas = load("res://assets/ruins/ancient_props.png")
	torch_glow = load("res://assets/ruins/torch_glow.png")
	_build_tile_set()
	for room_id in range(TITLES.size()):
		_build_room(room_id)

func point(room_id: int, cell: Vector2i) -> Vector2:
	return ORIGINS[room_id] + Vector2(cell) * CELL + Vector2.ONE * 16

func bounds(room_id: int) -> Rect2:
	return Rect2(ORIGINS[room_id], ROOM_SIZE)

func _build_tile_set() -> void:
	tiles = TileSet.new()
	tiles.tile_size = Vector2i(16, 16)
	tiles.add_physics_layer()
	tiles.set_physics_layer_collision_layer(0, 1)
	tiles.set_physics_layer_collision_mask(0, 0)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = load("res://assets/ruins/ancient_tiles.png")
	atlas.texture_region_size = Vector2i(16, 16)
	tiles.add_source(atlas, 0)
	for y in range(6):
		for x in range(16):
			if x in [7, 8, 9]:
				continue
			var tile := Vector2i(x, y)
			atlas.create_tile(tile)
			if x in [6, 10, 11, 12, 13]:
				var data := atlas.get_tile_data(tile, 0)
				data.add_collision_polygon(0)
				data.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)]))
			if x == 6:
				atlas.set_tile_animation_columns(tile, 4)
				atlas.set_tile_animation_frames_count(tile, 4)
				atlas.set_tile_animation_speed(tile, 3.0)

	var mosaic := TileSetAtlasSource.new()
	mosaic.texture = load("res://assets/ruins/ancient_mosaics.png")
	mosaic.texture_region_size = Vector2i(16, 16)
	tiles.add_source(mosaic, 1)
	for y in range(6):
		for x in range(36):
			mosaic.create_tile(Vector2i(x, y))

func _solid_rect(grid: Dictionary, area: Rect2i, tile: int) -> void:
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			grid[Vector2i(x, y)] = tile

func _build_room(id: int) -> void:
	var solid := {}
	for y in range(SIZE.y):
		for x in range(SIZE.x):
			if x == 0 or x == SIZE.x-1 or y <= 1 or y == SIZE.y-1:
				solid[Vector2i(x, y)] = 11 if y == 0 or y == SIZE.y-1 else 10
	var decoration: Array[Dictionary] = []
	var traps: Array[Vector2i] = []
	match id:
		0:
			for c: Vector2i in [Vector2i(9, 5), Vector2i(20, 5), Vector2i(9, 14), Vector2i(20, 14)]:
				solid[c] = 10
				decoration.append({"cell": c, "prop": 23})
			decoration.append({"cell": Vector2i(15, 5), "prop": 9})
			decoration.append({"cell": Vector2i(5, 4), "prop": 22})
			decoration.append({"cell": Vector2i(24, 4), "prop": 22})
			_solid_rect(solid, Rect2i(2, 2, 4, 2), 10)
			_solid_rect(solid, Rect2i(24, 15, 4, 3), 10)
		1:
			# Two staggered chasms, each with a wide, clearly visible stone bridge.
			_solid_rect(solid, Rect2i(10, 3, 2, 14), 13)
			_solid_rect(solid, Rect2i(19, 3, 2, 14), 13)
			for y in range(8, 12):
				for x in [10, 11, 19, 20]:
					solid.erase(Vector2i(x, y))
			for x in [7, 14, 23]:
				for y in [7, 8, 11, 12]:
					traps.append(Vector2i(x, y))
			traps.append(Vector2i(14, 9))
			traps.append(Vector2i(14, 10))
			for c: Vector2i in [Vector2i(5, 5), Vector2i(24, 5), Vector2i(5, 15), Vector2i(24, 15)]:
				decoration.append({"cell": c, "prop": 23})
				solid[c] = 10
		2:
			for x in [5, 9, 20, 24]:
				for y in [4, 16]:
					decoration.append({"cell": Vector2i(x, y), "prop": 14})
					solid[Vector2i(x, y)] = 10
			for c: Vector2i in [Vector2i(13, 4), Vector2i(16, 4)]:
				decoration.append({"cell": c, "prop": 22})
		3:
			_solid_rect(solid, Rect2i(7, 5, 17, 10), 6)
			for y in range(5, 15):
				for x in range(13, 17):
					solid.erase(Vector2i(x, y))
			for x in range(7, 24):
				for y in range(9, 12):
					solid.erase(Vector2i(x, y))
			for c: Vector2i in [Vector2i(5, 6), Vector2i(25, 6), Vector2i(5, 14), Vector2i(25, 14)]:
				decoration.append({"cell": c, "prop": 23})
				solid[c] = 10
		4:
			for c: Vector2i in [Vector2i(7, 5), Vector2i(22, 5), Vector2i(7, 15), Vector2i(22, 15)]:
				decoration.append({"cell": c, "prop": 23})
				solid[c] = 10
			for c: Vector2i in [Vector2i(11, 3), Vector2i(18, 3)]:
				decoration.append({"cell": c, "prop": 22})
			decoration.append({"cell": Vector2i(15, 4), "prop": 8})
		5:
			# A smaller, irregular annex, with a root-covered central spring.
			_solid_rect(solid, Rect2i(1, 2, 4, 4), 10)
			_solid_rect(solid, Rect2i(24, 2, 5, 6), 10)
			_solid_rect(solid, Rect2i(1, 15, 7, 4), 10)
			_solid_rect(solid, Rect2i(24, 14, 5, 5), 10)
			_solid_rect(solid, Rect2i(12, 7, 5, 6), 6)
			decoration.append({"cell": Vector2i(14, 5), "prop": 9})
	var layer := TileMapLayer.new()
	layer.name = "Ruins_" + str(id)
	layer.tile_set = tiles
	layer.scale = Vector2(2, 2)
	layer.position = ORIGINS[id]
	layer.z_index = -8
	add_child(layer)
	layers.append(layer)
	for y in range(SIZE.y):
		for x in range(SIZE.x):
			var cell := Vector2i(x, y)
			var tile: int = solid.get(cell, posmod(x*13+y*7+id, 4))
			if not solid.has(cell):
				if y in [9, 10] or (id in [0, 4] and x in [14, 15]):
					tile = 4
				elif (x*17+y*13) % 11 == 0:
					tile = 15 if id in [0, 5] else 5
			layer.set_cell(cell, 0, Vector2i(tile, id))
	if id in [0, 2, 4]:
		var inlay := TileMapLayer.new()
		inlay.name = "Ruins_Mosaic_" + str(id)
		inlay.tile_set = tiles
		inlay.scale = Vector2(2, 2)
		inlay.position = ORIGINS[id]
		inlay.z_index = -7
		add_child(inlay)
		for y in range(6):
			for x in range(6):
				inlay.set_cell(Vector2i(12+x, 7+y), 1, Vector2i(id*6+x, y))
	rooms.append({"id": id, "solid": solid, "decor": decoration, "traps": traps})

func is_walkable(p: Vector2) -> bool:
	for id in range(rooms.size()):
		if not bounds(id).has_point(p):
			continue
		for offset: Vector2 in [Vector2(-11, -11), Vector2(11, -11), Vector2(-11, 11), Vector2(11, 11)]:
			var c := Vector2i(((p + offset - ORIGINS[id]) / CELL).floor())
			if rooms[id].solid.has(c):
				return false
		return true
	return false

func safe_position(p: Vector2) -> Vector2:
	if bounds(current_room).has_point(p) and is_walkable(p):
		return p
	return point(current_room, START)

func ensure_enemies(world: KingdomWorld) -> void:
	# Stable IDs migrate old saves without duplicating or resurrecting dungeon foes.
	for spec in ENEMY_SPAWNS:
		var found := false
		for enemy in world.enemies:
			if enemy.get("uid", "") == spec.id:
				found = true
				if spec.id in defeated:
					enemy.alive = false
				break
		if not found:
			world.enemies.append({"uid": spec.id, "ruins": true, "room": spec.room, "position": point(spec.room, spec.cell), "kind": spec.kind, "hp": spec.hp, "max_hp": spec.hp, "alive": not spec.id in defeated, "respawn": 0.0})

func enter(game: Node, id: int, cell: Vector2i = START) -> void:
	current_room = clampi(id, 0, 5)
	if not current_room in visited:
		visited.append(current_room)
	game.player.in_dungeon = true
	game.player.position = point(current_room, cell)
	game.player.dungeon_bounds = bounds(current_room)
	game.player.sync_camera_bounds()
	game.player.camera.reset_smoothing()
	game._show_toast(TITLES[current_room])
	game._update_hud()
	queue_redraw()

func exits(id: int) -> Array[Dictionary]:
	match id:
		0: return [
			{"id": "forest", "cell": Vector2i(2, 10), "to": -1, "spawn": START, "label": "Вернуться в лес"},
			{"id": "hall", "cell": Vector2i(27, 10), "to": 1, "spawn": Vector2i(4, 10), "label": "Галерея шипов"},
			{"id": "secret", "cell": Vector2i(14, 17), "to": 5, "spawn": Vector2i(4, 10), "label": "Тайник корней" if secret_open else "Исследовать треснувшую кладку"}]
		1: return [
			{"id": "vestibule", "cell": Vector2i(2, 10), "to": 0, "spawn": Vector2i(25, 10), "label": "Вестибюль"},
			{"id": "archive", "cell": Vector2i(27, 10), "to": 2, "spawn": Vector2i(4, 10), "label": "Лунный архив"},
			{"id": "bronze", "cell": Vector2i(15, 17), "to": 3, "spawn": Vector2i(15, 4), "label": "Затопленная кузня" if bronze_open else "Бронзовая дверь · нужен ключ"}]
		2: return [{"id": "hall", "cell": Vector2i(2, 10), "to": 1, "spawn": Vector2i(25, 10), "label": "Галерея шипов"}]
		3: return [
			{"id": "hall", "cell": Vector2i(15, 3), "to": 1, "spawn": Vector2i(15, 15), "label": "Галерея шипов"},
			{"id": "guardian", "cell": Vector2i(27, 10), "to": 4, "spawn": Vector2i(4, 10), "label": "Святилище" if forge_open else "Печать кузни · найди рычаг"}]
		4: return [{"id": "forge", "cell": Vector2i(2, 10), "to": 3, "spawn": Vector2i(25, 10), "label": "Отступить в кузню"}]
		5: return [{"id": "vestibule", "cell": Vector2i(2, 10), "to": 0, "spawn": Vector2i(14, 15), "label": "Вестибюль"}]
	return []

func objects(id: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	match id:
		0:
			result.append({"id": "rest", "cell": Vector2i(6, 13), "prop": 6, "label": "Отдохнуть у огня · здоровье и силы"})
			result.append({"id": "entrance_text", "cell": Vector2i(14, 7), "prop": 10, "label": "Прочитать надпись"})
			result.append({"id": "supply", "cell": Vector2i(23, 6), "prop": 0, "label": "Сундук припасов"})
		1:
			result.append({"id": "trap_text", "cell": Vector2i(5, 7), "prop": 11, "label": "Осмотреть следы на камне"})
		2:
			result.append({"id": "clue", "cell": Vector2i(14, 6), "prop": 10, "label": "Прочитать лунную летопись"})
			for rune in range(3):
				result.append({"id": "rune_" + str(rune), "cell": Vector2i(10+rune*5, 10), "prop": 10+rune, "label": "Нажать: " + ["ЛУНА", "ЛИСТ", "СОЛНЦЕ"][rune]})
			result.append({"id": "key", "cell": Vector2i(15, 15), "prop": 2, "label": "Открыть лунный ларец"})
		3:
			result.append({"id": "forge", "cell": Vector2i(15, 16), "prop": 20, "label": "Снять печать святилища"})
			result.append({"id": "ore", "cell": Vector2i(24, 15), "prop": 16, "label": "Собрать древний кристалл"})
			result.append({"id": "forge_cache", "cell": Vector2i(4, 16), "prop": 0, "label": "Открыть сундук кузнеца"})
		4:
			result.append({"id": "relic", "cell": Vector2i(15, 6), "prop": 21, "label": "Сердце леса уже у тебя" if victory_claimed else "Забрать Сердце леса"})
		5:
			result.append({"id": "secret_cache", "cell": Vector2i(22, 10), "prop": 0, "label": "Открыть тайный сундук"})
			result.append({"id": "root_crystal", "cell": Vector2i(9, 13), "prop": 16, "label": "Собрать корневой кристалл"})
			result.append({"id": "root_herb", "cell": Vector2i(20, 6), "prop": 9, "label": "Собрать лунный мох"})
	return result

func nearest(p: Vector2) -> Dictionary:
	var best := 72.0
	var found := {}
	for object in exits(current_room) + objects(current_room):
		var distance := p.distance_to(point(current_room, object.cell))
		if distance < best:
			best = distance
			found = object
	return found

func interact(game: Node) -> bool:
	var obj := nearest(game.player.position)
	if obj.is_empty():
		game._show_toast("Ищи надписи, двери и сундуки · E рядом с предметом")
		return true
	var id: String = obj.id
	if obj.has("to"):
		if id == "secret" and not secret_open:
			secret_open = true
			game._show_toast("За кладкой открылся проход! Нажми E ещё раз")
		elif id == "bronze" and not bronze_open:
			if not "bronze" in keys:
				game._show_toast("Заперто. Лунный архив хранит бронзовый ключ")
			else:
				keys.erase("bronze")
				bronze_open = true
				game._show_toast("Бронзовый ключ повернулся в замке · E войти")
		elif id == "guardian" and not forge_open:
			game._show_toast("Дверь держит печать. Победи дозорных и опусти рычаг")
		elif obj.to == -1:
			game.player.in_dungeon = false
			game.player.position = game.world.FOREST_PORTAL + Vector2(-70, 0)
			game.player.sync_camera_bounds()
			game.player.camera.reset_smoothing()
			game._show_toast("Ты вернулся в Дикий лес")
			game._update_hud()
		else:
			enter(game, int(obj.to), obj.spawn)
	elif id in ["entrance_text", "clue", "trap_text"]:
		var text := {
			"entrance_text": "Летопись: ключ — в архиве за галереей. Треснувшие стены скрывают тайны.",
			"clue": "«Сперва ЛУНА, затем ЛИСТ проснётся, и лишь потом взойдёт СОЛНЦЕ».",
			"trap_text": "Шипы вспыхивают янтарём перед ударом. Жди или проскочи рывком [Space]."
		}
		game._show_toast(text[id])
	elif id.begins_with("rune_"):
		_press_rune(game, int(id.trim_prefix("rune_")))
	elif id == "rest":
		game.player.heal(100)
		game.player.stamina = 100.0
		game._show_toast("Огонь предков восстановил здоровье и выносливость")
	elif id == "forge":
		if _room_cleared(game.world, 3):
			forge_open = true
			game._show_toast("Печать снята. Дверь в святилище открыта!")
		else:
			game._show_toast("Рычаг скован чарами двух дозорных кузни")
	elif id == "key" and not puzzle_solved:
		game._show_toast("Ларец запечатан. Три знака ждут верного порядка")
	elif id == "relic" and not "ancient_guardian" in defeated:
		game._show_toast("Сердце леса под защитой древнего стража")
	elif id in opened:
		game._show_toast("Здесь уже ничего не осталось")
	else:
		opened.append(id)
		match id:
			"key":
				keys.append("bronze")
				game._show_toast("Найден БРОНЗОВЫЙ КЛЮЧ. Вернись к двери в галерее")
			"supply":
				game.berries += 4
				game.coins += 12
				game._show_toast("Припасы: 4 ягоды и 12 монет · R съесть ягоду")
			"forge_cache":
				game.berries += 3
				game.coins += 22
				game._show_toast("Сундук кузнеца: 3 ягоды и 22 монеты")
			"secret_cache":
				game.coins += 45
				game.berries += 3
				game.xp += 35
				game._show_toast("Тайник предков: 45 монет, 3 ягоды и 35 опыта")
			"ore", "root_crystal":
				game.crystals_gathered_total += 1
				game.coins += 12
				game.xp += 16
				game._show_toast("Древний кристалл: +12 монет и 16 опыта")
			"root_herb":
				game.herbs_gathered_total += 2
				game.berries += 2
				game._show_toast("Лунный мох: 2 целебные травы")
			"relic":
				victory_claimed = true
				game.boss_defeated = true
				game.coins += 80
				game.xp += 150
				game._show_toast("СЕРДЦЕ ЛЕСА ВОЗВРАЩЕНО! +80 монет · вернись к Марсу")
		game.spawn_chest_loot(id)
		game._play_sfx("handleCoins.ogg")
	var nearby := nearest(game.player.position)
	hint = "[E]  " + str(nearby.label) if not nearby.is_empty() else ""
	game._update_hud()
	game._save_game()
	queue_redraw()
	return true

func _press_rune(game: Node, rune: int) -> void:
	if puzzle_solved:
		game._show_toast("Три руны уже сияют. Ларец открыт")
		return
	if rune == RUNE_ORDER[rune_step]:
		rune_step += 1
		if rune_step == 3:
			puzzle_solved = true
			game._show_toast("ЛУНА · ЛИСТ · СОЛНЦЕ. Печать ларца рассеялась!")
		else:
			game._show_toast("Руна откликнулась: %d / 3" % rune_step)
	else:
		rune_step = 0
		game._show_toast("Руны погасли. Летопись подскажет порядок")

func _room_cleared(world: KingdomWorld, room_id: int) -> bool:
	for enemy in world.enemies:
		if enemy.get("room", -1) == room_id and enemy.alive:
			return false
	return true

func enemy_defeated(enemy: Dictionary) -> void:
	var id: String = enemy.get("uid", "")
	if not id.is_empty() and not id in defeated:
		defeated.append(id)

func trap_phase(cell: Vector2i) -> int:
	var phase := fmod(clock + float(posmod(cell.x+cell.y, 3)) * 0.6, 3.8)
	return 2 if phase > 2.8 and phase < 3.35 else (1 if phase > 2.0 and phase <= 2.8 else 0)

func tick(game: Node, delta: float) -> void:
	clock += delta
	hazard_cooldown = maxf(0.0, hazard_cooldown-delta)
	if not game.player.in_dungeon:
		return
	var obj := nearest(game.player.position)
	hint = "[E]  " + str(obj.label) if not obj.is_empty() else "WASD движение  ·  F / ЛКМ удар  ·  Space рывок  ·  R ягода"
	for cell: Vector2i in rooms[current_room].traps:
		if trap_phase(cell) == 2 and game.player.position.distance_to(point(current_room, cell)) < 25 and hazard_cooldown <= 0.0:
			if game.player.invulnerable_timer <= 0.0:
				hazard_cooldown = 0.9
				game._damage_player(14, "Шипы! Следи за янтарным предупреждением")
	for enemy in game.world.enemies:
		if not enemy.alive or not enemy.get("ruins", false) or enemy.kind != "boss" or enemy.room != current_room:
			continue
		_tick_guardian(game, enemy, delta)
	queue_redraw()

func _tick_guardian(game: Node, enemy: Dictionary, delta: float) -> void:
	var art = game.world.creatures
	art.prepare(enemy)
	var offset: Vector2 = game.player.position-enemy.position
	var distance := offset.length()
	if enemy.get("mode", "") == "slam":
		enemy.windup = float(enemy.windup)-delta
		var warning := float(enemy.get("windup_duration", 1.05))
		enemy.av_time = art.hit_time(enemy)*(1.0-clampf(float(enemy.windup)/warning, 0.0, 1.0))
		if enemy.windup <= 0.0:
			enemy.av_hit_done = true
			if distance < 116 and game.player.invulnerable_timer <= 0.0:
				game._damage_player(23, "Удар стража! Уходи из круга или используй рывок")
			enemy.mode = ""
			enemy.cooldown = 2.5 if enemy.hp > enemy.max_hp / 2 else 1.5
			game.world.queue_redraw()
	elif distance < 290:
		enemy.cooldown = float(enemy.get("cooldown", 1.0))-delta
		if enemy.cooldown <= 0.0:
			art.face(enemy, offset)
			enemy.mode = "slam"
			enemy.windup = 1.05 if enemy.hp > enemy.max_hp / 2 else 0.75
			enemy.windup_duration = enemy.windup
			art.pose(enemy, "attack", true)
		elif enemy.av_anim in ["attack", "hurt"] and not art.finished(enemy):
			pass
		elif distance > 62:
			art.face(enemy, offset)
			art.pose(enemy, "move")
			game.world.move_enemy(enemy, offset.normalized()*delta*(45 if enemy.hp > enemy.max_hp/2 else 65))
		else:
			art.pose(enemy, "idle")
		game.world.queue_redraw()
	elif enemy.get("mode", "") != "slam":
		art.pose(enemy, "idle")

func objective() -> String:
	if victory_claimed:
		return "Сердце леса у тебя. Вернись к Марсу в деревню"
	if "ancient_guardian" in defeated:
		return "Забери Сердце леса с пьедестала в святилище"
	if forge_open:
		return "Победи древнего стража. Избегай светящихся кругов"
	if bronze_open:
		return "Победи дозорных кузни и опусти рычаг"
	if "bronze" in keys:
		return "Открой бронзовую дверь в Галерее шипов"
	if puzzle_solved:
		return "Забери бронзовый ключ из ларца в архиве"
	return "Изучи летопись и пробуди три руны в верном порядке" if current_room == 2 else "Найди Лунный архив за Галереей шипов"

func save_state() -> Dictionary:
	return {"version": 1, "room": current_room, "visited": visited, "opened": opened, "defeated": defeated, "keys": keys, "rune_step": rune_step, "puzzle": puzzle_solved, "secret": secret_open, "bronze": bronze_open, "forge": forge_open, "victory": victory_claimed}

func restore(data: Dictionary) -> void:
	current_room = clampi(int(data.get("room", 0)), 0, 5)
	visited.assign(data.get("visited", [0]))
	opened.assign(data.get("opened", []))
	defeated.assign(data.get("defeated", []))
	keys.assign(data.get("keys", []))
	rune_step = clampi(int(data.get("rune_step", 0)), 0, 3)
	puzzle_solved = bool(data.get("puzzle", false)) or rune_step == 3
	secret_open = bool(data.get("secret", false))
	bronze_open = bool(data.get("bronze", false))
	forge_open = bool(data.get("forge", false))
	victory_claimed = bool(data.get("victory", false))
	queue_redraw()

func _prop(index: int, p: Vector2, tint: Color = Color.WHITE) -> void:
	if prop_atlas != null:
		var source := Rect2(Vector2(index % 8, index / 8) * Vector2(48, 64), Vector2(48, 64))
		draw_texture_rect_region(prop_atlas, Rect2(p-Vector2(48, 112), Vector2(96, 128)), source, tint)

func _draw() -> void:
	for id in range(rooms.size()):
		for cell: Vector2i in [Vector2i(3, 5), Vector2i(26, 5), Vector2i(3, 16), Vector2i(26, 16)]:
			var p := point(id, cell)
			if torch_glow != null:
				draw_texture_rect(torch_glow, Rect2(p-Vector2(120, 200), Vector2(240, 240)), false)
			_prop(6+int(clock*4.0+cell.x)%2, p)
		# Static decoration is tile-aligned; interactables retain readable silhouettes.
		for decor in rooms[id].decor:
			_prop(int(decor.prop), point(id, decor.cell))
		for cell: Vector2i in rooms[id].traps:
			_prop(17+trap_phase(cell), point(id, cell))
		for obj in exits(id):
			var sprite := 4
			if obj.id == "secret" and not secret_open:
				sprite = 15
			elif obj.id == "bronze" and not bronze_open:
				sprite = 3
			elif obj.id == "guardian" and not forge_open:
				sprite = 5
			_prop(sprite, point(id, obj.cell))
		for obj in objects(id):
			var sprite: int = obj.prop
			if obj.id in opened:
				if obj.id in ["ore", "root_crystal", "root_herb", "relic"]:
					continue
				sprite = 1
			if obj.id.begins_with("rune_") and (puzzle_solved or int(obj.id.trim_prefix("rune_")) < rune_step):
				_prop(sprite, point(id, obj.cell), Color("#acffe3"))
			else:
				if obj.id == "rest":
					sprite = 6 + int(clock * 4.0) % 2
				_prop(sprite, point(id, obj.cell))

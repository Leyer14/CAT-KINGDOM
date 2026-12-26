extends SceneTree
## Functional acceptance checks exercise the same interaction/combat entrypoints as
## keyboard and mouse. Positions are fixtures; actual movement is checked separately.
const SAVE := "user://ruins_test.save"
var game: Node
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		printerr("RUINS FAILED: " + text)
		quit(1)
		assert(ok, text)
	print("RUINS OK: " + text)

func use_at(room: int, cell: Vector2i) -> void:
	game.world.ruins.enter(game, room, cell)
	game.player.stamina = 100
	game.player.gather()

func enemy(id: String) -> Dictionary:
	for e in game.world.enemies:
		if e.get("uid", "") == id:
			return e
	return {}

func defeat(e: Dictionary) -> void:
	game.player.position = e.position + Vector2(0, 40)
	game.player.facing = Vector2.UP
	while e.alive:
		game.player.stamina = 100
		game.player.attack_timer = 0
		game.player.do_attack()

func reload_game() -> void:
	game.queue_free()
	await process_frame
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = SAVE
	root.add_child(game)
	await physics_frame
	game.set_process(false)

func _run() -> void:
	DirAccess.remove_absolute(SAVE)
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = SAVE
	root.add_child(game)
	await physics_frame
	game.set_process(false)
	var ruins: KingdomRuins = game.world.ruins
	check(ruins.rooms.size() == 6 and ruins.prop_atlas != null, "six authored rooms and original prop sheet load")
	check(ruins.tiles.get_source(0).texture.resource_path.ends_with("ancient_tiles.png"), "dungeon uses original pixel tiles, not indoor sample map")
	await physics_frame
	check_routes(ruins)
	check_physics(ruins)
	check(not game.world.clear_terrain_between(ruins.point(4, Vector2i(6, 5)), ruins.point(4, Vector2i(8, 5))), "melee visibility does not cross a solid pillar")
	check(game.world.clear_terrain_between(ruins.point(3, Vector2i(10, 10)), ruins.point(3, Vector2i(18, 10))), "melee visibility remains clear along forge bridge")
	await check_movement(ruins)
	game.player.in_dungeon = false
	game.player.position = game.world.FOREST_PORTAL
	game.player.stamina = 100
	game.player.gather()
	check(game.player.in_dungeon and ruins.current_room == 0, "forest portal enters vestibule through public interaction")
	use_at(0, Vector2i(23, 6))
	check(game.berries == 4 and game.coins == 12, "supply chest gives useful healing and coins")
	use_at(0, Vector2i(23, 6))
	check(game.berries == 4 and game.coins == 12, "opened chest cannot award loot twice")
	use_at(0, Vector2i(14, 17))
	check(ruins.secret_open and ruins.current_room == 0, "cracked masonry reveals an optional secret passage")
	use_at(0, Vector2i(14, 17))
	check(ruins.current_room == 5 and 5 in ruins.visited, "revealed secret passage enters root annex")
	use_at(5, Vector2i(22, 10))
	var secret_coins: int = game.coins
	use_at(5, Vector2i(22, 10))
	check(secret_coins == 57 and game.coins == secret_coins, "secret chest is valuable and one-time")
	use_at(5, Vector2i(9, 13))
	use_at(5, Vector2i(9, 13))
	check(game.crystals_gathered_total == 1, "rare root crystal is permanently collected once")
	use_at(5, Vector2i(20, 6))
	check(game.herbs_gathered_total == 2, "moon moss advances the existing rare collection quest")
	use_at(5, Vector2i(2, 10))
	check(ruins.current_room == 0, "secret exit returns to the correct room")
	use_at(0, Vector2i(27, 10))
	check(ruins.current_room == 1, "room exit leads to spike gallery")
	use_at(1, Vector2i(15, 17))
	check(not ruins.bronze_open and ruins.current_room == 1, "bronze door blocks progression without its key")
	use_at(1, Vector2i(27, 10))
	check(ruins.current_room == 2, "archive is reachable without the bronze key")
	use_at(2, Vector2i(15, 15))
	check(not "key" in ruins.opened, "key coffer stays sealed before rune solution")
	use_at(2, Vector2i(15, 10))
	check(ruins.rune_step == 0, "incorrect first rune resets puzzle without soft lock")
	use_at(2, Vector2i(14, 6))
	check("ЛУНА" in game.toast_label.text and "ЛИСТ" in game.toast_label.text, "inscription provides a complete Russian puzzle clue")
	use_at(2, Vector2i(10, 10))
	check(ruins.rune_step == 1, "first correct rune lights and saves")
	await reload_game()
	ruins = game.world.ruins
	check(ruins.rune_step == 1 and ruins.current_room == 2 and game.player.in_dungeon, "partial puzzle, room and dungeon membership survive process recreation")
	check(game.coins == secret_coins + 12 and ruins.secret_open and game.crystals_gathered_total == 1, "loot, secret passage and rare resource count survive reload")
	use_at(2, Vector2i(15, 10))
	use_at(2, Vector2i(20, 10))
	check(ruins.puzzle_solved and ruins.rune_step == 3, "moon leaf sun sequence opens the key coffer")
	use_at(2, Vector2i(15, 15))
	use_at(2, Vector2i(15, 15))
	check(ruins.keys.size() == 1 and "bronze" in ruins.keys, "bronze key can only be obtained once")
	use_at(2, Vector2i(2, 10))
	use_at(1, Vector2i(15, 17))
	check(ruins.bronze_open and ruins.keys.is_empty() and ruins.current_room == 1, "unlock consumes key exactly once and does not silently teleport")
	use_at(1, Vector2i(15, 17))
	check(ruins.current_room == 3, "unlocked bronze door enters flooded forge")
	use_at(3, Vector2i(27, 10))
	check(ruins.current_room == 3 and not ruins.forge_open, "guardian gate cannot bypass the forge encounter")
	use_at(3, Vector2i(15, 16))
	check(not ruins.forge_open, "lever remains sealed while forge sentinels live")
	defeat(enemy("forge_left"))
	defeat(enemy("forge_right"))
	check("forge_left" in ruins.defeated and "forge_right" in ruins.defeated, "normal player attacks permanently defeat forge guards")
	use_at(3, Vector2i(15, 16))
	check(ruins.forge_open, "cleared forge lever releases guardian gate")
	use_at(3, Vector2i(24, 15))
	check(game.crystals_gathered_total == 2, "forge holds its own rare ore deposit")
	use_at(3, Vector2i(27, 10))
	check(ruins.current_room == 4, "released gate reaches guardian sanctuary")
	use_at(4, Vector2i(15, 6))
	check(not ruins.victory_claimed and not "relic" in ruins.opened, "boss protects the campaign relic")
	var boss := enemy("ancient_guardian")
	game.player.position = boss.position + Vector2(60, 0)
	game.player.invulnerable_timer = 0
	game.player.health = 100
	boss.cooldown = 0.0
	ruins.tick(game, 0.01)
	check(boss.mode == "slam" and boss.windup > 0.9 and game.player.health == 100, "guardian telegraphs attack before dealing damage")
	game.player.position = boss.position + Vector2(160, 0)
	ruins.tick(game, 1.2)
	check(game.player.health == 100, "leaving telegraph radius avoids guardian slam")
	boss.cooldown = 0.0
	game.player.position = boss.position + Vector2(60, 0)
	ruins.tick(game, 0.01)
	ruins.tick(game, 1.2)
	check(game.player.health == 100 - maxi(1, 23 - game.player.armor), "remaining inside slam radius deals declared damage")
	boss.cooldown = 0.0
	ruins.tick(game, 0.01)
	game.player.invulnerable_timer = 1.0
	ruins.tick(game, 1.2)
	check(game.player.health == 100 - maxi(1, 23 - game.player.armor), "dodge invulnerability protects against guardian attack")
	game.player.invulnerable_timer = 0
	defeat(boss)
	check("ancient_guardian" in ruins.defeated and not game.boss_defeated, "guardian death is persistent; story waits for relic retrieval")
	use_at(4, Vector2i(15, 6))
	var victory_coins: int = game.coins
	use_at(4, Vector2i(15, 6))
	check(ruins.victory_claimed and game.boss_defeated and game.coins == victory_coins, "relic completes dungeon and grants its reward once")
	game.world._process(240.0)
	check(not boss.alive and not enemy("forge_left").alive, "dungeon bosses and sentinels do not respawn on forest timers")
	# Force a known active point in the trap cycle; collision damage respects dodge.
	ruins.enter(game, 1, Vector2i(7, 7))
	ruins.clock = 2.9 - float(posmod(7+7, 3))*0.6
	ruins.hazard_cooldown = 0
	game.player.health = 100
	ruins.tick(game, 0)
	check(game.player.health == 100 - maxi(1, 14 - game.player.armor), "active spike tile damages the player")
	ruins.hazard_cooldown = 0
	game.player.invulnerable_timer = 1
	ruins.tick(game, 0)
	check(game.player.health == 100 - maxi(1, 14 - game.player.armor), "dodge also protects against spikes")
	game.player.invulnerable_timer = 0
	game._damage_player(1000, "test death")
	check(game.player.in_dungeon and ruins.current_room == 0 and game.player.health == 60, "dungeon death respawns safely at vestibule checkpoint")
	check(ruins.victory_claimed and ruins.bronze_open and ruins.forge_open, "death preserves dungeon progression")
	await reload_game()
	ruins = game.world.ruins
	check(ruins.victory_claimed and ruins.bronze_open and ruins.puzzle_solved and ruins.forge_open, "all progression flags survive fresh scene load")
	check(not enemy("ancient_guardian").alive and enemy("ancient_guardian").hp <= 0, "fresh load does not resurrect defeated guardian")
	use_at(0, Vector2i(2, 10))
	check(not game.player.in_dungeon and game.player.position.x < 3200, "vestibule exit returns to overworld without trapping the camera")
	game.story_stage = 2
	game.player.position = game.trader.position
	game.player.stamina = 100
	game.player.gather()
	check(game.story_stage == 3, "dungeon relic integrates with trader story finale")
	# Migration: no dungeon section and an old single-room guardian.
	var cfg := ConfigFile.new()
	cfg.set_value("player", "position", Vector2(4000, 500))
	cfg.set_value("player", "in_dungeon", true)
	cfg.set_value("inventory", "wood", 17)
	cfg.set_value("progress", "boss_defeated", true)
	cfg.set_value("world", "enemies", [{"position": Vector2(4000, 500), "kind": "boss", "hp": 0, "max_hp": 180, "alive": false, "respawn": 1.0}])
	cfg.save(SAVE)
	await reload_game()
	ruins = game.world.ruins
	check(game.wood == 17 and game.boss_defeated and ruins.current_room == 0 and ruins.is_walkable(game.player.position), "legacy save retains inventory and story while repairing dungeon position")
	check(game.world.enemies.size() == 5 and enemy("ancient_guardian").alive, "legacy one-room guardian migrates to stable new encounters without duplication")
	print("CAT KINGDOM RUINS: %d checks passed" % checks)
	DirAccess.remove_absolute(SAVE)
	game.queue_free()
	await create_timer(0.3).timeout
	quit()

func check_routes(ruins: KingdomRuins) -> void:
	for id in range(6):
		var start := Vector2i(4, 10)
		if id == 3:
			start = Vector2i(15, 4)
		var reached := {start: true}
		var queue: Array[Vector2i] = [start]
		var head := 0
		while head < queue.size():
			var c := queue[head]
			head += 1
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var next := c+step
				if not reached.has(next) and ruins.is_walkable(ruins.point(id, next)):
					reached[next] = true
					queue.append(next)
		var accessible := true
		for object in ruins.exits(id) + ruins.objects(id):
			var near := false
			for cell in reached:
				if ruins.point(id, cell).distance_to(ruins.point(id, object.cell)) < 64:
					near = true
					break
			accessible = accessible and near
		check(reached.size() > 250 and accessible, "room %d: every exit, puzzle and loot point is reachable on collision grid" % (id+1))

func check_physics(ruins: KingdomRuins) -> void:
	var query := PhysicsShapeQueryParameters2D.new()
	var shape := CapsuleShape2D.new()
	shape.radius = 9.5
	shape.height = 21
	query.shape = shape
	query.collision_mask = 1
	query.exclude = [game.player.get_rid()]
	var space = game.world.get_world_2d().direct_space_state
	var conflicts := 0
	var checked := 0
	var barriers := 0
	for id in range(6):
		for y in range(20):
			for x in range(30):
				var pos := ruins.point(id, Vector2i(x, y))
				query.transform = Transform2D(0, pos)
				var hit: bool = not space.intersect_shape(query, 1).is_empty()
				if ruins.is_walkable(pos):
					checked += 1
					if hit:
						conflicts += 1
				elif hit:
					barriers += 1
	check(checked > 2200 and conflicts == 0 and barriers > 600, "physics agrees with %d open cells and %d solid wall/water/chasm cells" % [checked, barriers])

func check_movement(ruins: KingdomRuins) -> void:
	ruins.enter(game, 3, Vector2i(11, 10))
	Input.action_press("move_right")
	for _frame in range(110):
		await physics_frame
	Input.action_release("move_right")
	check(game.player.position.x > ruins.point(3, Vector2i(20, 10)).x, "real WASD movement crosses flooded forge stone bridge")
	ruins.enter(game, 3, Vector2i(6, 7))
	Input.action_press("move_right")
	for _frame in range(60):
		await physics_frame
	Input.action_release("move_right")
	check(game.player.position.x < ruins.point(3, Vector2i(7, 7)).x, "real movement cannot cross the forge water")
	ruins.enter(game, 1, Vector2i(9, 5))
	game.player.facing = Vector2.RIGHT
	game.player.stamina = 100
	game.player.do_dodge()
	for _frame in range(20):
		await physics_frame
	check(game.player.position.x < ruins.point(1, Vector2i(10, 5)).x, "dodge cannot tunnel across gallery chasm")

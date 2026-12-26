extends SceneTree
## Integration regressions: the sanctuary cancels committed impacts, while real
## combat outside it and dungeon boss priority remain fully enabled.
const SAVE := "user://trails_integration_test.save"
var game: Node
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, text: String) -> void:
	checks += 1
	if ok:
		print("TRAILS OK: " + text)
	else:
		failures += 1
		printerr("TRAILS FAILED: " + text)

func run() -> void:
	DirAccess.remove_absolute(SAVE)
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = SAVE
	root.add_child(game)
	await physics_frame
	await physics_frame
	game.set_process(false)
	game.world.set_process(false)
	game.player.set_physics_process(false)
	game.combat.set_process(false)
	game.world.enemies.clear()
	game.world.resources.clear()
	game.world.refresh_resources()
	await physics_frame
	var world: KingdomWorld = game.world
	var art: KingdomCreatureArt = world.creatures

	# Use a real terrain-clear sanctuary crossing, not coordinates inside a wall.
	var outside := Vector2.ZERO
	for y in range(512, 1984, 16):
		var candidate := Vector2(world.VILLAGE_SAFE.end.x + 16, y)
		if world.is_walkable(candidate) and world.clear_terrain_between(candidate, candidate - Vector2(48, 0)):
			outside = candidate
			break
	check(outside != Vector2.ZERO, "attack fixture crosses the sanctuary on open terrain")
	if outside == Vector2.ZERO:
		quit(1)
		return
	var inside := outside - Vector2(32, 0)
	var enemy := {"kind": "wolf", "position": outside, "hp": 100, "max_hp": 100, "alive": true, "respawn": 0.0}
	world.enemies.append(enemy)
	art.prepare(enemy)
	game.player.position = outside + Vector2(24, 0)
	game.player.health = 100
	game.player.invulnerable_timer = 0
	game.enemy_hit_cooldown = 0
	game._update_enemies(0)
	check(enemy.av_anim == "attack", "hostile begins its normal telegraph outside the sanctuary")
	game.player.position = inside
	enemy.av_aim = Vector2.LEFT
	art.tick(enemy, art.hit_time(enemy) + 0.001)
	game._update_enemies(0)
	check(game.player.health == 100 and enemy.av_anim == "idle", "crossing into safety cancels an already pending impact")
	var protected_position: Vector2 = enemy.position
	game._update_enemies(2)
	check(game.player.health == 100 and enemy.position == protected_position and enemy.av_anim == "idle", "waiting in the village cannot restart hostile attacks")
	game._damage_player(30, "sanctuary regression")
	check(game.player.health == 100, "central damage entry point also protects the sanctuary")

	game.player.position = outside + Vector2(24, 0)
	game._update_enemies(0)
	check(game.player.health == 100 and enemy.av_anim == "idle", "leaving safety never delivers a cancelled impact")
	game._update_enemies(1)
	check(enemy.av_anim == "attack", "enemy can begin a fresh attack after the protected cooldown")
	art.tick(enemy, art.hit_time(enemy) + 0.001)
	game._update_enemies(0)
	check(game.player.health == 100 - maxi(1, 7 - game.player.armor), "fresh telegraphed attacks still damage the hero outside")
	var hp: int = game.player.health
	game.enemy_hit_cooldown = 0
	game._update_enemies(0)
	check(game.player.health == hp, "one attack still cannot hit twice")

	# A boss near the sanctuary must not take over the peaceful village theme.
	enemy.kind = "boss"
	game.game_minutes = 720
	game.player.position = inside
	check(game.music_context() == "village", "the whole daytime sanctuary keeps village music despite a nearby boss")
	game.game_minutes = 1260
	check(game.music_context() == "night", "the sanctuary keeps its night theme despite a nearby boss")
	game.player.position = outside + Vector2(24, 0)
	check(game.music_context() == "boss", "an actual nearby overworld boss still overrides night outside safety")
	enemy.alive = false
	check(game.music_context() == "night", "defeating the boss restores outdoor night music")
	game.game_minutes = 720
	check(game.music_context() == "forest", "daytime combat terrain keeps its exploration theme")

	var wildwood: KingdomWildwood = world.wildwood
	check(not wildwood._glows.is_empty(), "integrated world contains authored village lamps")
	game.game_minutes = 720
	game._update_clock()
	check(is_equal_approx(wildwood._glows[0].modulate.a, 0.06) and world.modulate == Color.WHITE, "noon updates lamp intensity through the game clock")
	game.game_minutes = 1140
	game._update_clock()
	check(is_equal_approx(wildwood._glows[0].modulate.a, 0.522) and world.modulate == Color("#e9b18a"), "dusk warms lamps with the outdoor tint")
	game.game_minutes = 1260
	game._update_clock()
	check(is_equal_approx(wildwood._glows[0].modulate.a, 0.9) and world.modulate == Color("#8794c4"), "night lights are wired into the normal game loop")
	game.game_minutes = 240
	game._update_clock()
	check(is_equal_approx(wildwood._glows[0].modulate.a, 0.9), "pre-dawn hours retain the night lighting")
	game.game_minutes = 300
	game._update_clock()
	check(is_equal_approx(wildwood._glows[0].modulate.a, 0.06) and world.modulate == Color.WHITE, "dawn resets lamps and outdoor tint")

	world.enemies.clear()
	world.ruins.ensure_enemies(world)
	world.ruins.enter(game, 4, Vector2i(18, 10))
	check(game.music_context() == "boss", "the active Ancient Guardian still owns its encounter music")
	game._update_clock()
	check(world.modulate == Color.WHITE, "dungeon rooms never inherit the outdoor night tint")
	game.player.health = 100
	game.player.invulnerable_timer = 0
	game._damage_player(20, "dungeon regression")
	check(game.player.health == 100 - maxi(1, 20 - game.player.armor), "central damage guard never disables dungeon combat")
	print("CAT KINGDOM TRAILS: %d checks, %d failed" % [checks, failures])
	game.queue_free()
	await process_frame
	OS.delay_msec(350)
	await create_timer(0.3).timeout
	DirAccess.remove_absolute(SAVE)
	quit(1 if failures else 0)

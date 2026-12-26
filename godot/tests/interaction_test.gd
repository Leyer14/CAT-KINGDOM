extends SceneTree
## Deterministic regressions for cursor-directed gathering and forgiving melee contact.
var failures := 0
var game: Node

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if ok:
		print("INTERACTION OK: " + message)
	else:
		failures += 1
		printerr("INTERACTION FAILED: " + message)

func run() -> void:
	for suffix in ["", ".bak", ".tmp"]:
		var existing := ProjectSettings.globalize_path("user://interaction_test.save" + suffix)
		if FileAccess.file_exists(existing):
			DirAccess.remove_absolute(existing)
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://interaction_test.save"
	root.add_child(game)
	await physics_frame
	game.player.camera.position_smoothing_enabled = false
	game.world.resources.clear()
	game.world.enemies.clear()
	game.player.position = game.world.walk_grid.nearest_reachable(Vector2(2600, 1500))
	game.player.stamina = 100.0
	var rock := {"position": game.player.position + Vector2(76, 0), "kind": "rock", "amount": 2, "alive": true, "respawn": 0.0}
	game.world.resources.append(rock)
	game.world.refresh_resources()
	var old_stone: int = game.stone
	game.player.gather(rock.position)
	check(game.stone == old_stone + 1 and rock.amount == 1, "right-click target selection collects the rock in range")
	check(is_equal_approx(game.player.stamina, 92.0), "stamina is charged only after a successful collection")
	var old_stamina: float = game.player.stamina
	game.player.gather(Vector2(2900, 1800))
	check(is_equal_approx(game.player.stamina, old_stamina), "a missed click does not consume stamina")
	game.world.resources.clear()
	game.world.refresh_resources()
	var attack_origin: Vector2 = game.player.position
	var enemy_position := Vector2.ZERO
	var found_attack_lane := false
	for base: Vector2 in [Vector2(2600, 1500), Vector2(2400, 1400), Vector2(1000, 1100), Vector2(1500, 1500), Vector2(2800, 1600)]:
		var origin: Vector2 = game.world.walk_grid.nearest_reachable(base)
		for offset: Vector2 in [Vector2(-8, 72), Vector2(-16, 80), Vector2(0, 80), Vector2(-24, 80)]:
			var candidate: Vector2 = game.world.walk_grid.nearest_reachable(origin + offset)
			var delta_to_target: Vector2 = candidate - origin
			var angle := absf(delta_to_target.angle())
			if delta_to_target.length() < 40.0 or delta_to_target.length() > 100.0 or angle < 1.55 or angle > 2.0:
				continue
			var contact: Vector2 = candidate - delta_to_target.normalized() * 12.0
			if game.world.clear_terrain_between(origin, contact):
				attack_origin = origin
				enemy_position = candidate
				found_attack_lane = true
				break
		if found_attack_lane:
			break
	check(found_attack_lane, "test finds an open melee lane just outside the old narrow arc")
	if found_attack_lane:
		game.player.position = attack_origin
		var enemy := {"position": enemy_position, "kind": "slime", "hp": 90, "max_hp": 90, "alive": true, "respawn": 0.0}
		game.world.enemies.append(enemy)
		game.player.facing = Vector2.RIGHT
		game.combat.attack(game.weapon_profile())
		check(enemy.hp < 90, "melee connects against a target slightly beyond the old facing angle")
	for suffix in ["", ".bak", ".tmp"]:
		var path := ProjectSettings.globalize_path(game.save_path + suffix)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	game.queue_free()
	await create_timer(0.35).timeout
	print("CAT KINGDOM INTERACTION: %d failed" % failures)
	quit(1 if failures else 0)

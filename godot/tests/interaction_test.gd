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
	var enemy := {"position": game.player.position + Vector2(64, 34), "kind": "slime", "hp": 90, "max_hp": 90, "alive": true, "respawn": 0.0}
	game.world.enemies.append(enemy)
	game.player.facing = Vector2.RIGHT
	game.combat.attack(game.weapon_profile())
	check(enemy.hp < 90, "melee connects against a target slightly off the facing axis")
	for suffix in ["", ".bak", ".tmp"]:
		var path := ProjectSettings.globalize_path(game.save_path + suffix)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	game.queue_free()
	await create_timer(0.35).timeout
	print("CAT KINGDOM INTERACTION: %d failed" % failures)
	quit(1 if failures else 0)

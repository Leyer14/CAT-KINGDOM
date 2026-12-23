extends SceneTree

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	assert(packed != null, "Main scene must load")
	var game := packed.instantiate()
	root.add_child(game)
	await process_frame
	assert(game.world.map_loaded, "Kenney Tiled sample map must be loaded")
	assert(game.world.get_node_or_null("Kenney_Forest_Canopy") != null, "Procedural Kenney forest layer must exist")
	assert(game.player.hero_sprite != null, "Animated cat hero must load")
	assert(game.player.hero_sprite.sprite_frames.has_animation("walk_1"), "Cat walk animation must be registered")
	assert(game.player.hero_sprite.sprite_frames.has_animation("attack_5"), "Cat attack animation must be registered")
	var initial_stamina: float = game.player.stamina
	game.world.resources.append({"position": game.player.position + Vector2(24, 0), "kind": "tree", "amount": 1, "alive": true})
	game.player.gather()
	assert(game.wood == 1, "Gather action must award wood")
	assert(game.player.stamina < initial_stamina, "Gather action must spend stamina")
	game.player.facing = Vector2.DOWN
	game.world.enemies.append({"position": game.player.position + Vector2(0, 40), "kind": "slime", "hp": 28, "max_hp": 28, "alive": true, "respawn": 0.0})
	game.player.do_attack()
	assert(game.kills == 1, "Attack must defeat a nearby enemy")
	assert(game.coins >= 4, "Enemy defeat must award coins")
	game.wood = 17
	game._save_game()
	game.wood = 0
	game._load_game()
	assert(game.wood == 17, "Inventory must persist across save/load")
	print("CAT KINGDOM: map, forest, animated hero, gathering, combat and save/load OK")
	quit(0)

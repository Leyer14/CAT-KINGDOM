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
	assert(game.world.original_atlas != null, "Original enemy and prop atlas must load")
	assert(game.world.get_node_or_null("Kenney_Forest_Canopy") != null, "Procedural Kenney forest layer must exist")
	assert(load("res://assets/audio/kenney/chop.ogg") != null, "CC0 harvesting sound must load")
	assert(load("res://assets/audio/kenney/footstep_grass_000.ogg") != null, "CC0 grass footsteps must load")
	var boss_found := false
	for enemy in game.world.enemies:
		if enemy.kind == "boss":
			boss_found = true
	assert(boss_found, "Forest guardian boss must be present in the world")
	assert(game.player.hero_sprite != null, "Animated cat hero must load")
	assert(game.player.hero_sprite.sprite_frames.has_animation("walk_1"), "Cat walk animation must be registered")
	assert(game.player.hero_sprite.sprite_frames.has_animation("attack_5"), "Cat attack animation must be registered")
	assert(game.trader != null and game.trader.sprite_frames != null, "Village trader NPC must be present")
	game.berries = 2
	game.player.health = 50
	game.eat_berry()
	assert(game.player.health == 75 and game.berries == 1, "Berries must heal the player")
	var initial_stamina: float = game.player.stamina
	game.world.resources.append({"position": game.player.position + Vector2(24, 0), "kind": "tree", "amount": 1, "alive": true})
	game.player.gather()
	assert(game.wood == 1, "Gather action must award wood")
	assert(game.wood_gathered_total == 1, "Cumulative wood quest progress must increase")
	assert(game.player.stamina < initial_stamina, "Gather action must spend stamina")
	game.player.facing = Vector2.DOWN
	game.world.enemies.append({"position": game.player.position + Vector2(0, 40), "kind": "slime", "hp": 28, "max_hp": 28, "alive": true, "respawn": 0.0})
	game.player.do_attack()
	assert(game.kills == 1, "Attack must defeat a nearby enemy")
	assert(game.coins >= 4, "Enemy defeat must award coins")
	game.player.position = game.trader.position
	game.berries = 2
	var coins_before_trade: int = game.coins
	game.player.gather()
	assert(game.berries == 0 and game.coins == coins_before_trade + 8, "Trader must buy gathered berries")
	game.wood = 5
	game.stone = 3
	game.build_campfire()
	assert(game.world.structures.size() == 1, "Campfire crafting must create a world structure")
	game.player.health = 50
	game.player.position = game.world.structures[0].position
	game.player.gather()
	assert(game.player.health == 80, "Campfire interaction must heal the player")
	game.wood = 8
	game.stone = 6
	game.upgrade_weapon()
	assert(game.weapon_level == 2, "Weapon upgrade must increase its level")
	game.kills = 5
	game.wood_gathered_total = 10
	game._claim_quests()
	assert(game.hunt_claimed and game.gather_claimed, "Completed quests must be claimable")
	game.wood = 17
	game._save_game()
	game.wood = 0
	game.weapon_level = 1
	game.world.structures.clear()
	game.hunt_claimed = false
	game.gather_claimed = false
	game._load_game()
	assert(game.wood == 17, "Inventory must persist across save/load")
	assert(game.weapon_level == 2, "Weapon upgrades must persist across save/load")
	assert(game.world.structures.size() == 1, "Built campfires must persist across save/load")
	assert(game.hunt_claimed and game.gather_claimed, "Quest claims must persist across save/load")
	print("CAT KINGDOM: map, forest, animated cat, enemy atlas, audio, gathering, combat, crafting, quests and persistence OK")
	quit(0)

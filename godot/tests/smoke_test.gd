extends SceneTree

func _expect(condition: bool, message: String) -> bool:
	if not condition:
		printerr("TEST FAILED: " + message)
		quit(1)
		return false
	print("TEST OK: " + message)
	return true

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	if not _expect(packed != null, "main scene loads"):
		return
	var game := packed.instantiate()
	game.save_path = "user://smoke_test.save"
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path + suffix))
	root.add_child(game)
	await process_frame
	if not _expect(game.world.map_loaded and game.world.wildwood != null, "original Wildwood starting world loads"):
		return
	if not _expect(game.world.dungeon_loaded and game.world.ruins.rooms.size() == 6, "indoor dungeon map loads"):
		return
	if not _expect(game.world.biomes.size() == 2, "frost grove and ember marsh biomes are loaded"):
		return
	var rare_resources := 0
	for resource in game.world.resources:
		if resource.kind == "crystal" or resource.kind == "herb":
			rare_resources += 1
	if not _expect(rare_resources >= 8, "new biomes contain crystal and medicinal herb nodes"):
		return
	if not _expect(game.get_node_or_null("HUD/MiniMap") != null, "forest and dungeon minimap is attached to HUD"):
		return
	if not _expect(game.pause_panel != null, "pause menu is available"):
		return
	game._toggle_pause()
	if not _expect(paused and game.pause_panel.visible, "pause menu pauses the world"):
		return
	game._toggle_pause()
	if not _expect(not paused and not game.pause_panel.visible, "resume returns to gameplay"):
		return
	game.sound_enabled = true
	game._toggle_sound()
	if not _expect(not game.sound_enabled, "sound can be disabled"):
		return
	game._toggle_sound()
	if not _expect(game.sound_enabled, "sound can be re-enabled"):
		return
	if not _expect(game.world.original_atlas != null, "original enemy and prop atlas loads"):
		return
	if not _expect(not game.world.is_walkable(Vector2(1200, 800)) and not game.world.is_walkable(game.world.ruins.point(0, Vector2i(0, 10))), "water and dungeon collision barriers are built"):
		return
	if not _expect(game.world.get_node_or_null("Wildwood/Overhead") != null and game.world.get_node_or_null("Kenney_Forest_Canopy") == null, "original forest canopy replaces the legacy map"):
		return
	if not _expect(load("res://assets/audio/kenney/chop.ogg") != null, "harvesting audio loads"):
		return
	if not _expect(load("res://assets/audio/kenney/footstep_grass_000.ogg") != null, "grass footsteps load"):
		return
	var boss_found := false
	for enemy in game.world.enemies:
		if enemy.kind == "boss":
			boss_found = true
	if not _expect(boss_found, "forest guardian boss is present"):
		return
	if not _expect(game.player.hero_sprite != null, "animated cat hero loads"):
		return
	if not _expect(game.player.hero_sprite.sprite_frames.has_animation("walk_1"), "cat walk animation is registered"):
		return
	if not _expect(game.player.hero_sprite.sprite_frames.has_animation("attack_5"), "cat attack animation is registered"):
		return
	if not _expect(game.trader != null and game.trader.sprite_frames != null, "village trader NPC is present"):
		return
	game.berries = 2
	game.player.health = 50
	game.eat_berry()
	if not _expect(game.player.health == 75 and game.berries == 1, "berries heal the player"):
		return
	var initial_stamina: float = game.player.stamina
	game.world.resources.append({"position": game.player.position + Vector2(24, 0), "kind": "tree", "amount": 1, "alive": true})
	game.player.gather()
	if not _expect(game.wood == 1 and game.wood_gathered_total == 1, "gathering awards wood and quest progress"):
		return
	var depleted_node: Dictionary = game.world.resources.back()
	if not _expect(not depleted_node.alive, "depleted resource node disappears"):
		return
	depleted_node.respawn = 0.1
	game.world._process(0.2)
	if not _expect(depleted_node.alive and depleted_node.amount == 3, "forest resources regenerate over time"):
		return
	if not _expect(game.player.stamina < initial_stamina, "gathering spends stamina"):
		return
	# This must exercise dodge, not the sanctuary's independent protection.
	game.player.position = game.world.FOREST_PORTAL - Vector2(100, 0)
	var stamina_before_dodge: float = game.player.stamina
	var health_before_dodge: int = game.player.health
	game.player.do_dodge()
	if not _expect(game.player.stamina == stamina_before_dodge - 18.0 and game.player.invulnerable_timer > 0.0, "dodge spends stamina and grants brief invulnerability"):
		return
	var dodged_enemy := {"position": game.player.position + Vector2(0, 20), "kind": "slime", "hp": 42, "max_hp": 42, "alive": true, "respawn": 0.0}
	game.world.enemies.append(dodged_enemy)
	game.world.creatures.prepare(dodged_enemy)
	game.world.creatures.pose(dodged_enemy, "attack")
	dodged_enemy.av_aim = Vector2.UP
	dodged_enemy.av_time = game.world.creatures.hit_time(dodged_enemy)
	game._update_enemies(0.1)
	if not _expect(game.player.health == health_before_dodge and dodged_enemy.av_hit_done, "dodge prevents an actual impact outside the sanctuary"):
		return
	game.world.enemies.erase(dodged_enemy)
	game.player.dodge_timer = 0.0
	game.player.invulnerable_timer = 0.0
	game.player.dodge_cooldown = 0.0
	game.player.position = game.world.FOREST_PORTAL
	game.player.gather()
	if not _expect(game.player.in_dungeon and game.player.position.x > 3200, "forest portal enters the dungeon"):
		return
	game.player.gather()
	if not _expect(not game.player.in_dungeon and game.player.position.x < 3200, "dungeon portal returns to the forest"):
		return
	game.player.facing = Vector2.DOWN
	game.world.enemies.append({"position": game.player.position + Vector2(0, 40), "kind": "slime", "hp": 28, "max_hp": 28, "alive": true, "respawn": 0.0})
	game.player.do_attack()
	if not _expect(game.kills == 1 and game.coins >= 4, "combat defeats enemy and awards currency"):
		return
	game.player.position = game.trader.position
	game.berries = 2
	game.player.gather()
	if not _expect(game.story_stage == 1, "trader starts the story quest"):
		return
	game.wood_gathered_total = 10
	game.stone_gathered_total = 5
	game.player.gather()
	if not _expect(game.story_stage == 2, "gathering unlocks the forest guardian objective"):
		return
	game.player.facing = Vector2.DOWN
	game.player.attack_timer = 0.0
	# Combat fixture is on clear terrain; the trader stands beside masonry.
	game.player.position = game.world.FOREST_PORTAL + Vector2(-70, 0)
	game.world.enemies.append({"position": game.player.position + Vector2(0, 40), "kind": "boss", "hp": 28, "max_hp": 28, "alive": true, "respawn": 0.0})
	game.player.do_attack()
	if not _expect(game.boss_defeated, "forest guardian can be defeated"):
		return
	game.player.position = game.trader.position
	game.player.gather()
	if not _expect(game.story_stage == 2 and not game.player.royal_unlocked, "legacy boss flag alone cannot complete relic story or unlock royal"):
		return
	game.world.ruins.defeated.append("ancient_guardian")
	game.world.ruins.enter(game, 4, Vector2i(15, 6))
	game.world.ruins.interact(game)
	game.player.in_dungeon = false
	game.player.position = game.trader.position
	game.player.stamina = game.player.max_stamina
	game.player.gather()
	if not _expect(game.story_stage == 3, "returning with the actual relic completes the story"):
		return
	var coins_before_trade: int = game.coins
	game.player.gather()
	if not _expect(game.berries == 0 and game.coins == coins_before_trade + 8, "trader buys berries"):
		return
	game.wood = 5
	game.stone = 3
	game.build_campfire()
	if not _expect(game.world.structures.size() == 1, "campfire crafting creates a structure"):
		return
	game.player.health = 50
	game.player.stamina = 100
	game.player.position = game.world.structures[0].position
	game.player.gather()
	if not _expect(game.player.health == 80, "campfire restores health"):
		return
	game.wood = 8
	game.stone = 6
	game.upgrade_weapon()
	if not _expect(game.weapon_level == 2, "weapon upgrade increases level"):
		return
	game.kills = 5
	game.wood_gathered_total = 10
	game.crystals_gathered_total = 3
	game.herbs_gathered_total = 5
	game._claim_quests()
	if not _expect(game.hunt_claimed and game.gather_claimed and game.rare_quest_claimed, "hunt, gathering and rare collection quests can be claimed"):
		return
	game.wood = 17
	game.sound_enabled = false
	game._save_game()
	game.wood = 0
	game.weapon_level = 1
	game.world.structures.clear()
	game.hunt_claimed = false
	game.gather_claimed = false
	game.rare_quest_claimed = false
	game.sound_enabled = true
	game.story_stage = 0
	game.boss_defeated = false
	game._load_game()
	if not _expect(game.wood == 17, "inventory persists across save/load"):
		return
	if not _expect(game.weapon_level == 2, "weapon upgrade persists"):
		return
	if not _expect(game.world.structures.size() == 1, "built campfire persists"):
		return
	if not _expect(game.hunt_claimed and game.gather_claimed and game.rare_quest_claimed, "all quest claims persist"):
		return
	print("CAT KINGDOM: all gameplay smoke tests passed")
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path + suffix))
	game.queue_free()
	# Allow pending Ogg playbacks to leave the mixer before tearing down the engine.
	await create_timer(0.3).timeout
	quit(0)

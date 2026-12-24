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
	root.add_child(game)
	await process_frame
	if not _expect(game.appearance_options.get("coats", []).size() == 12, "character creator provides twelve coat colours"):
		return
	if not _expect(game.appearance_options.get("patterns", []).size() == 6, "character creator provides six coat patterns"):
		return
	if not _expect(game.appearance_options.get("features", []).size() == 4, "character creator provides four ear and tail presets"):
		return
	if not _expect(game.appearance_options.get("outfits", []).size() == 8, "character creator provides eight outfit sets"):
		return
	if not _expect(game.appearance_options.get("eyes", []).size() == 6, "character creator provides six eye colours"):
		return
	if not _expect(game.character_creator_panel != null and game.character_creator_panel.visible, "first launch opens the cat character creator"):
		return
	game._cycle_appearance("coat", 1)
	if not _expect(game.character_appearance.coat != "ginger" and game.player.hero_sprite.material is ShaderMaterial, "coat selection updates the in-world character material"):
		return
	game._cycle_appearance("pattern", 1)
	game._cycle_appearance("features", 1)
	if not _expect(game.player._current_appearance_asset.ends_with("humanoid_cat_tall_bushy.svg"), "ear and tail preset swaps to its own silhouette sheet"):
		return
	game._cycle_appearance("outfit", 1)
	game._cycle_appearance("eyes", 1)
	game._complete_character_creation()
	if not _expect(not game.character_creator_panel.visible, "character creator confirms and closes"):
		return
	if not _expect(game.save_manager.SLOT_COUNT == 3 and game.save_manager.slot_has_save(1), "first character confirmation creates slot one in the three-slot manager"):
		return
	game._open_save_menu()
	if not _expect(game.context_menu.get_item_count() == 3, "save menu exposes three independent slots"):
		return
	game._open_load_menu()
	if not _expect(game.context_menu.get_item_count() == 3 and game.context_menu.is_item_disabled(1), "load menu shows empty slots as unavailable"):
		return
	if not _expect(game.world.map_loaded, "Kenney Tiled forest map loads"):
		return
	if not _expect(game.interior_catalog.get("rooms", []).size() == 8 and game.world.exterior_doors.size() == 8, "eight data-driven village buildings have matching exterior doors"):
		return
	if not _expect(game._get_nearest_resource_index() >= 0, "starter village has harvestable resources within interaction range"):
		return
	game._update_context_prompt()
	if not _expect(game.interaction_prompt.visible and game.interaction_prompt.text.contains("СОБРАТЬ"), "resource prompt matches the actual interaction radius"):
		return
	var available_ids := PackedStringArray()
	for door in game.world.exterior_doors:
		available_ids.append(String(door.id))
	if not _expect(available_ids.has("herbalist") and available_ids.has("bakery"), "herbalist shop and bakery entrances are registered"):
		return
	if not _expect(available_ids.has("market") and available_ids.has("mira_home") and available_ids.has("bruno_home"), "market and both resident home entrances are registered"):
		return
	# Exercise every exterior doorway, room tiles, furniture and the safe return path.
	for door in game.world.exterior_doors:
		var raw_door_position: Array = door.position
		game.player.position = Vector2(float(raw_door_position[0]), float(raw_door_position[1]))
		game.player.gather()
		if not _expect(game.player.in_interior and game.interior_room != null, "exterior doorway enters " + String(door.id)):
			return
		if not _expect(not game.world.visible and not game.farm.visible and game.interior_room.tile_layer != null, "interior hides outdoor layers and builds its tile room"):
			return
		if not _expect(game.interaction_prompt.text.contains("ВХОДНОЙ ДВЕРИ"), "interior prompt guides the player toward the exit while away from it"):
			return
		if not _expect(game.player.position.distance_to(game.interior_room.exit_position) > 58.0, String(door.id) + " room spawn starts away from the exit trigger"):
			return
		game._update_context_prompt()
		game.player.position = game.interior_room.exit_position
		game._update_context_prompt()
		if not _expect(game.interaction_prompt.text.contains("ВЫЙТИ ИЗ ЗДАНИЯ"), "exit prompt appears only beside the interior door"):
			return
		game.player.position = game.interior_room.spawn_position
		if not _expect(game.interior_room.furniture_count >= 5 and game.interior_room.exit_position.y > 280.0, String(door.id) + " interior contains authored furniture and a clear exit"):
			return
		if not _expect(game.player.position.x > 0.0 and game.player.position.x < 640.0 and game.player.position.y > 0.0 and game.player.position.y < 360.0, String(door.id) + " spawn point is inside the room bounds"):
			return
		game.player.position = game.interior_room.exit_position
		game.player.gather()
		if not _expect(not game.player.in_interior and game.world.visible and game.farm.visible and game.interior_room == null, "interior exit restores the outdoor world"):
			return
		await process_frame

	if not _expect(game.world.ground_layer != null, "custom CAT KINGDOM ground map loads"):
		return
	if not _expect(game.world.ground_layer.get_cell_atlas_coords(Vector2i(38, 17)) == Vector2i(6, 0), "visible water tiles align beneath the lake collision"):
		return
	if not _expect(game.world.ground_layer.get_cell_source_id(Vector2i(29, 28)) == 0, "village stone plaza is painted into the ground map"):
		return
	if not _expect(game.farm != null and game.farm.plots.size() == 20, "farm manager creates a 5 by 4 field"):
		return
	if not _expect(game.farm.CROP_DATA.size() == 8 and game.farm.get_crop_ids().size() == 8, "eight crop types load from data"):
		return
	if not _expect(game.farm.CROP_DATA.has("sunflower") and game.farm.CROP_DATA.sunflower.grow_days == 5, "late crop definitions carry growth and sale data"):
		return
	game._select_seed_by_index(7)
	if not _expect(game.farm.selected_seed == "sunflower", "eight-slot crop hotbar selects the final crop"):
		return
	game._select_seed_by_index(0)
	var first_plot: Vector2 = game.farm.plots[0].position
	game.farm.interact_at(first_plot)
	game.farm.interact_at(first_plot)
	game.farm.interact_at(first_plot)
	if not _expect(game.farm.plots[0].watered and game.farm.seeds.turnip == 7, "player can till, plant and water a crop"):
		return
	game.farm.advance_day()
	game.farm.interact_at(first_plot)
	game.farm.advance_day()
	if not _expect(game.farm.plots[0].mature, "turnip matures after two watered in-game days"):
		return
	game.farm.interact_at(first_plot)
	if not _expect(game.farm.harvest.turnip == 1, "mature crop can be harvested into inventory"):
		return
	if not _expect(game.farm.harvested_total == 1, "farm tracks cumulative harvested crops even after selling"):
		return
	var rain_plot: Dictionary = game.farm.plots[1]
	rain_plot.tilled = true
	rain_plot.crop = "turnip"
	rain_plot.days_left = 2
	rain_plot.watered = false
	rain_plot.mature = false
	game.farm.plots[1] = rain_plot
	game.farm.advance_day(true)
	if not _expect(game.farm.plots[1].watered, "rainy day automatically waters the next crop growth cycle"):
		return
	if not _expect(game.world.dungeon_loaded and game.world.get_node_or_null("Dungeon_Floor") != null, "first mine floor map loads"):
		return
	if not _expect(game.world.get_node_or_null("MineFloor2_Floor") != null, "second mine floor map loads with its own tile layers"):
		return
	var mine_guardian_found := false
	for enemy in game.world.enemies:
		if enemy.kind == "mine_guardian":
			mine_guardian_found = true
	if not _expect(mine_guardian_found, "second mine floor contains an ore guardian miniboss"):
		return
	if not _expect(game.world.biome_regions.size() == 2, "frost grove and ember marsh regions are registered"):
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
	if not _expect(game.get_node_or_null("HUD/Quickbar") != null, "desktop quickbar is visible"):
		return
	if not _expect(game.interaction_prompt != null, "contextual interaction hint is available"):
		return
	if not _expect(game.inventory_dialog != null and game.journal_dialog != null, "PC inventory and quest journal windows are available"):
		return
	if not _expect(game.villagers.size() == 4, "four named village residents are present"):
		return
	var mira_record: Dictionary = game.villagers.filter(func(npc): return npc.id == "Mira")[0]
	var bruno_record: Dictionary = game.villagers.filter(func(npc): return npc.id == "Bruno")[0]
	if not _expect(mira_record.home_position.distance_to(Vector2(1420, 1448)) < 1.0 and bruno_record.home_position.distance_to(Vector2(648, 1320)) < 1.0, "Mira and Bruno schedules point to their authored home doorsteps"):
		return
	if not _expect(bruno_record.work_position.distance_to(Vector2(1680, 1004)) < 1.0, "Bruno's work schedule leads to the smithy entrance"):
		return
	if not _expect(game.weather_overlay != null and game.weather_catalog.get("weather", []).size() == 3, "sunny, cloudy and rainy weather data loads with a rain overlay"):
		return
	var scheduled_npc: Dictionary = game.villagers[0]
	game.game_minutes = 8.0 * 60.0
	game.weather_type = "sunny"
	if not _expect(game._get_villager_schedule_target(scheduled_npc) == scheduled_npc.work_position, "villager goes to work in the morning"):
		return
	game.game_minutes = 14.0 * 60.0
	if not _expect(game._get_villager_schedule_target(scheduled_npc) == scheduled_npc.hangout_position, "villager visits the shared place in the afternoon"):
		return
	game.game_minutes = 21.0 * 60.0
	if not _expect(game._get_villager_schedule_target(scheduled_npc) == scheduled_npc.home_position, "villager returns home at night"):
		return
	game.game_minutes = 10.0 * 60.0
	game.weather_type = "rainy"
	game._apply_weather()
	if not _expect(game._get_villager_schedule_target(scheduled_npc) == scheduled_npc.home_position and game.weather_overlay.raining, "rain sends villagers indoors and enables the rain overlay"):
		return
	game.weather_type = "sunny"
	game._apply_weather()
	game.game_minutes = 8.0 * 60.0

	if not _expect(game.context_menu != null, "context action menu is available"):
		return
	game._open_context_menu("campfire")
	if not _expect(game.context_menu.get_item_count() == 5, "campfire exposes rest, cook, eat, sleep and recipe actions"):
		return
	game._open_context_menu("trader")
	if not _expect(game.context_menu.get_item_count() == 2, "trader exposes seed purchase and sell actions"):
		return
	game._open_context_menu("villager")
	if not _expect(game.context_menu.get_item_count() == 2, "villager exposes talk and gift actions"):
		return
	game._open_context_menu("craft")
	if not _expect(game.context_menu.get_item_count() == 15, "craft menu exposes fifteen data-driven recipes"):
		return
	if not _expect(InputMap.has_action("sprint"), "desktop input includes sprint"):
		return
	game._refresh_inventory_dialog()
	if not _expect(game.inventory_dialog.dialog_text.contains("РЕСУРСЫ"), "inventory shows current resources"):
		return
	game._refresh_journal_dialog()
	if not _expect(game.journal_dialog.dialog_text.contains("ГЛАВНАЯ ИСТОРИЯ"), "journal shows main story and daily quests"):
		return
	var has_gamepad_motion := false
	for input_event in InputMap.action_get_events("move_left"):
		if input_event is InputEventJoypadMotion:
			has_gamepad_motion = true
	if not _expect(has_gamepad_motion, "desktop build registers gamepad movement"):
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
	# CI validates sound toggling and asset loading without starting real OGG
	# playback, which otherwise remains active in a headless audio server.
	game.sound_enabled = false
	if not _expect(game.world.original_atlas != null, "original enemy and prop atlas loads"):
		return
	if not _expect(game.world.get_node_or_null("LakeCollision") != null and game.world.get_node_or_null("DungeonWallNorth") != null, "water and dungeon collision barriers are built"):
		return
	if not _expect(game.world.get_node_or_null("MarketNorthWall") != null and game.world.get_node_or_null("MiraHomeNorthWall") != null and game.world.get_node_or_null("BrunoHomeNorthWall") != null, "market and resident homes have collision shells"):
		return
	if not _expect(game.world.village_facade_atlas != null, "original market and resident-home facade atlas loads"):
		return
	if not _expect(game.world.get_node_or_null("FarmFenceNorth") == null and game.world.get_node_or_null("FarmFenceSouth") == null and game.world.get_node_or_null("VillageHouseWest") == null, "misaligned invisible village barriers are removed"):
		return
	if not _expect(is_equal_approx(game.player.camera.zoom.x, 1.0), "camera stays on the pixel-perfect logical grid"):
		return
	game.player.position = Vector2(930, 850)
	for step in range(45):
		await physics_frame
		game.player.velocity = Vector2(220, 0)
		game.player.move_and_slide()
	if not _expect(game.player.position.x > 1040, "player can walk through the previously blocked village route"):
		return
	game.player.position = game.world.get_spawn_point()
	game.player.velocity = Vector2.ZERO
	game.world.set_collision_debug(true)
	if not _expect(game.world.show_collision_debug, "collision debug overlay can be enabled"):
		return
	game.world.set_collision_debug(false)
	if not _expect(game.world.get_node_or_null("Kenney_Forest_Canopy") != null, "forest canopy layer exists"):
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
	if not _expect(game.player.hero_sprite.sprite_frames.get_frame_count("idle_5") == 4, "cat idle animation contains four expressive frames"):
		return
	if not _expect(game.player.hero_sprite.sprite_frames.has_animation("run_5"), "cat sprint animation is registered"):
		return
	var cat_idle_texture: Texture2D = game.player.hero_sprite.sprite_frames.get_frame_texture("idle_5", 0)
	if not _expect(cat_idle_texture != null and cat_idle_texture.get_size() == Vector2(32, 48), "original humanoid cat sprite uses the 32x48 feet-pivot frame"):
		return
	if not _expect(game.trader != null and game.trader.sprite_frames != null, "village trader NPC is present"):
		return
	game.berries = 2
	game.player.health = 50
	game.eat_berry()
	if not _expect(game.player.health == 75 and game.berries == 1, "berries heal the player"):
		return
	var initial_stamina: float = game.player.stamina
	game.world.resources.append({"position": game.player.position + Vector2(88, 0), "kind": "tree", "amount": 1, "max_amount": 1, "alive": true, "respawn": 0.0})
	game.player.gather()
	if not _expect(game.wood == 1 and game.wood_gathered_total == 1, "gathering awards wood and quest progress"):
		return
	var depleted_node: Dictionary = game.world.resources.back()
	if not _expect(not depleted_node.alive, "depleted resource node disappears"):
		return
	depleted_node.respawn = 0.1
	game.world._process(0.2)
	if not _expect(depleted_node.alive and depleted_node.amount == 1, "forest resources regenerate over time"):
		return
	if not _expect(is_equal_approx(game.player.stamina, initial_stamina - 5.0), "successful tree harvesting spends exactly five stamina"):
		return
	var position_before_empty_attempt: Vector2 = game.player.position
	game.player.position = Vector2(60, 60)
	var stamina_before_empty_attempt: float = game.player.stamina
	game.player.gather()
	if not _expect(is_equal_approx(game.player.stamina, stamina_before_empty_attempt), "failed gathering attempt does not consume stamina"):
		return
	game.player.position = position_before_empty_attempt
	var stamina_before_dodge: float = game.player.stamina
	var health_before_dodge: int = game.player.health
	game.player.do_dodge()
	if not _expect(game.player.stamina == stamina_before_dodge - 18.0 and game.player.invulnerable_timer > 0.0, "dodge spends stamina and grants brief invulnerability"):
		return
	game.world.enemies.append({"position": game.player.position + Vector2(0, 20), "kind": "slime", "hp": 42, "max_hp": 42, "alive": true, "respawn": 0.0})
	game._update_enemies(0.1)
	if not _expect(game.player.health == health_before_dodge, "dodge prevents contact damage"):
		return
	game.player.dodge_timer = 0.0
	game.player.invulnerable_timer = 0.0
	game.player.dodge_cooldown = 0.0
	game.player.position = game.world.FOREST_PORTAL
	game.player.gather()
	if not _expect(game.player.in_dungeon and game.player.dungeon_floor == 1 and game.player.position.x > 3200, "forest portal enters mine floor one"):
		return
	game.player.position = game.world.MINE_FLOOR_2_ENTRANCE
	game.player.gather()
	if not _expect(game.player.in_dungeon and game.player.dungeon_floor == 2 and game.player.position.x > 4200, "mine entrance leads to floor two without leaving the dungeon"):
		return
	game.player.position = game.world.MINE_TREASURE_CHEST
	var chest_coins_before: int = game.coins
	game.player.gather()
	if not _expect(game.world.loot_chest_opened and game.coins == chest_coins_before + 25, "floor two treasure chest grants its reward"):
		return
	game.player.position = game.world.MINE_FLOOR_1_RETURN
	game.player.gather()
	if not _expect(game.player.in_dungeon and game.player.dungeon_floor == 1 and game.player.position.x < 4100, "floor two return passage leads safely back to floor one"):
		return
	game.player.position = game.world.DUNGEON_PORTAL
	game.player.gather()
	if not _expect(not game.player.in_dungeon and game.player.position.x < 3200, "first floor exit returns to the forest"):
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
	game.world.enemies.append({"position": game.player.position + Vector2(0, 40), "kind": "boss", "hp": 28, "max_hp": 28, "alive": true, "respawn": 0.0})
	game.player.do_attack()
	if not _expect(game.boss_defeated, "forest guardian can be defeated"):
		return
	game.player.gather()
	if not _expect(game.story_stage == 3, "returning to the trader completes the story"):
		return
	var coins_before_trade: int = game.coins
	game.player.gather()
	if not _expect(game.context_menu_mode == "trader", "interacting with Mars opens the trader menu"):
		return
	game._on_context_action_selected(2)
	if not _expect(game.berries == 0 and game.coins == coins_before_trade + 22, "trader sells berries and the harvested turnip from the context menu"):
		return
	game.player.position = Vector2(930, 900)
	game._start_fishing()
	if not _expect(game.fishing_state == "waiting", "fishing can start from the lakeshore"):
		return
	game.fishing_timer = 0.01
	game._process(0.02)
	if not _expect(game.fishing_state == "bite", "fishing bite is triggered after the wait"):
		return
	game._on_gather_requested()
	if not _expect(game.fish == 1, "reeling in the fishing line awards a fish"):
		return
	var coins_before_fish_sale: int = game.coins
	game.player.position = game.trader.position
	game._on_gather_requested()
	if not _expect(game.context_menu_mode == "trader", "trader menu opens before fish sale"):
		return
	game._on_context_action_selected(2)
	if not _expect(game.fish == 0 and game.coins == coins_before_fish_sale + 6, "trader buys caught fish from context menu"):
		return
	var mira: Dictionary = game.villagers[0]
	var mira_sprite: AnimatedSprite2D = mira.sprite
	game.player.position = mira_sprite.position
	game.berries = 1
	if not _expect(game._talk_to_villager(), "villager can be talked to"):
		return
	game._give_villager_gift()
	if not _expect(game.relationships.get("Mira", 0) == 1 and game.berries == 0, "gift increases a villager friendship level"):
		return
	game.wood = 5
	game.stone = 3
	game.world.resources.clear()
	game.player.position = Vector2(2200, 1600)
	game.player.facing = Vector2.DOWN
	var debug_place: Vector2 = (game.player.position + game.player.facing * 52.0).snapped(Vector2(32, 32))
	game._craft_recipe("campfire")
	if not _expect(game.world.structures.size() == 1 and game.world.structures[0].kind == "campfire", "campfire crafting creates a structure from its recipe"):
		return
	if not _expect(game.recipe_catalog.size() == 15, "fifteen recipes load from JSON"):
		return
	game.wood = 3
	game.stone = 0
	var campfire_position: Vector2 = game.world.structures[0].position
	game.player.facing = Vector2.DOWN
	game.player.position = campfire_position - Vector2(0, 52)
	game._craft_recipe("fence")
	if not _expect(game.world.structures.size() == 1 and game.wood == 3, "blocked placement consumes no materials"):
		return
	game.player.position = Vector2(3040, 3000)
	game.player.facing = Vector2.RIGHT
	game._craft_recipe("fence")
	if not _expect(game.world.structures.size() == 2 and game.world.structures.back().kind == "fence", "crafting places a wooden fence in a free grid cell"):
		return
	if not _expect(game.world.built_collision_bodies.size() == 1, "placed fence receives a matching collision body"):
		return
	game.player.position = game.world.structures[0].position
	game.player.health = 50
	game.player.stamina = 100
	game.player.position = game.world.structures[0].position
	game.player.gather()
	if not _expect(game.context_menu_mode == "campfire" and game.context_menu.get_item_count() == 5, "interacting with a campfire opens contextual actions"):
		return
	game._on_context_action_selected(1)
	if not _expect(game.player.health == 80, "rest action at the campfire restores health"):
		return
	game.fish = 1
	game.berries = 1
	game._cook_meal()
	if not _expect(game.meals == 1 and game.fish == 0 and game.berries == 0, "campfire cooks fish and berry into a meal"):
		return
	game.player.health = 40
	game.player.stamina = 20
	game._eat_meal()
	if not _expect(game.meals == 0 and game.player.health == 85 and game.player.stamina == 65.0, "fish stew restores health and stamina"):
		return
	game.wood = 8
	game.stone = 6
	game.upgrade_weapon()
	if not _expect(game.weapon_level == 2, "weapon upgrade increases level"):
		return
	game.kills = 5
	game.wood_gathered_total = 10
	game.stone_gathered_total = 5
	game.crystals_gathered_total = 3
	game.herbs_gathered_total = 5
	game.farm.harvested_total = 5
	game._claim_quests()
	if not _expect(game.hunt_claimed and game.gather_claimed and game.rare_quest_claimed and game.harvest_quest_claimed, "all four data-driven side quests can be claimed"):
		return
	game.character_appearance = {"coat": "blue", "pattern": "siamese", "features": "tall_bushy", "outfit": "royal", "eyes": "ice"}
	game._apply_character_appearance()
	game.wood = 17
	game.farm.seeds.turnip = 7
	game.fish = 2
	game.meals = 1
	game.relationships["Mira"] = 4
	game.gifts_today["Mira"] = game.game_day
	game.sound_enabled = false
	game._save_game()
	game.wood = 0
	game.farm.seeds.turnip = 0
	game.fish = 0
	game.meals = 0
	game.relationships["Mira"] = 0
	game.gifts_today.clear()
	game.weapon_level = 1
	game.character_appearance = {"coat": "ginger", "pattern": "tabby", "features": "classic_long", "outfit": "traveler", "eyes": "amber"}
	game._apply_character_appearance()
	game.world.structures.clear()
	game.hunt_claimed = false
	game.gather_claimed = false
	game.rare_quest_claimed = false
	game.harvest_quest_claimed = false
	game.sound_enabled = true
	game.story_stage = 0
	game.boss_defeated = false
	game._load_game()
	if not _expect(game.wood == 17, "inventory persists across save/load"):
		return
	if not _expect(game.farm.seeds.turnip == 7, "farm seed inventory persists across save/load"):
		return
	if not _expect(game.character_appearance.coat == "blue" and game.character_appearance.pattern == "siamese" and game.character_appearance.features == "tall_bushy" and game.character_appearance.outfit == "royal" and game.character_appearance.eyes == "ice", "custom cat appearance persists across save/load"):
		return
	if not _expect(game.fish == 2 and game.meals == 1, "fish and cooked meal inventory persist across save/load"):
		return
	if not _expect(game.relationships.get("Mira", 0) == 4 and int(game.gifts_today.get("Mira", -1)) == game.game_day, "villager friendship and daily gift state persist across save/load"):
		return
	if not _expect(game.weapon_level == 2, "weapon upgrade persists"):
		return
	if not _expect(game.world.structures.size() == 2, "campfire and crafted fence persist across save/load"):
		return
	if not _expect(game.world.built_collision_bodies.size() == 1, "saved fence collision is rebuilt when loading the world"):
		return
	if not _expect(game.world.loot_chest_opened, "mine treasure chest state persists across save/load"):
		return
	if not _expect(game.hunt_claimed and game.gather_claimed and game.rare_quest_claimed and game.harvest_quest_claimed, "all side-quest claims persist"):
		return
	if not _expect(game.farm.harvested_total == 5, "cumulative crop harvest count persists with the farm save"):
		return
	game.active_save_slot = 2
	game.wood = 3
	game._save_game()
	if not _expect(game.save_manager.slot_has_save(2), "second save slot can be created independently"):
		return
	game.active_save_slot = 1
	game._load_game()
	if not _expect(game.wood == 17, "loading slot one restores its own inventory"):
		return
	game.active_save_slot = 2
	game._load_game()
	if not _expect(game.wood == 3, "loading slot two restores a different independent inventory"):
		return
	print("CAT KINGDOM: all gameplay smoke tests passed")
	# Explicitly release test-held references before exiting the SceneTree so the
	# headless runner reports actual project leaks rather than test-local handles.
	game.context_menu.hide()
	game.character_creator_panel.hide()
	# Stop and release headless OGG playback handles created by combat/gathering tests.
	for audio_player in [game.sfx_player, game.impact_player]:
		if is_instance_valid(audio_player):
			audio_player.stop()
			audio_player.stream = null
			audio_player.free()
	game.sfx_player = null
	game.impact_player = null
	scheduled_npc.clear()
	mira.clear()
	mira_sprite = null
	cat_idle_texture = null
	game.free()
	game = null
	packed = null
	await process_frame
	await process_frame
	quit(0)

extends SceneTree
## Integration regression. Position, enemy-defeat and growth fixtures are explicit;
## the separate keyboard walkthrough proves the actual full ruins achievement.
var game: Node2D
var checks := 0
var failures := 0
var proof := ""

func check(value: bool, message: String) -> void:
	checks += 1
	if value:
		print("HOMESTEAD OK: " + message)
	else:
		failures += 1
		printerr("HOMESTEAD FAIL: " + message)

func key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
		await physics_frame

func click(button: Button) -> void:
	await process_frame
	await process_frame
	var point := root.get_final_transform() * button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	Input.parse_input_event(motion)
	await process_frame
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await process_frame

func capture(file: String) -> void:
	if proof.is_empty() or DisplayServer.get_name() == "headless":
		return
	game._update_region()
	game._update_hud()
	await physics_frame
	game.player.camera.force_update_scroll()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(proof.path_join(file + ".png"))

func freeze() -> void:
	game.set_process(false)
	game.world.set_process(false)
	game.player.set_physics_process(false)
	game.farm.set_process(false)
	game.player.camera.position_smoothing_enabled = false

func _initialize() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		proof = OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(proof)
	call_deferred("run")

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://homestead-test.save"
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path + suffix))
	root.add_child(game)
	await process_frame
	freeze()
	check(is_instance_valid(game.farm) and game.farm._soil.size() == 44, "normal campaign wires real farm before loading")
	check(game.player.appearance_id == "traveller" and not game.player.royal_unlocked, "new game begins with traveller and royal locked")
	check(game.trader.sprite_frames != game.player.hero_sprite.sprite_frames, "Mars never clones player frames")
	var merchant: AtlasTexture = game.trader.sprite_frames.get_frame_texture("idle", 0)
	check(merchant.atlas.resource_path == "res://hero/mars.png", "Mars uses his own original merchant atlas")
	game.player.position = Vector2(900, 960)
	await capture("after-mars")
	var stats: Dictionary = game.arsenal.hero_stats().duplicate(true)
	var economy: Dictionary = game.pack.snapshot()
	await key(KEY_C)
	check(game.appearance_menu.visible and paused and game.appearance_menu.buttons.size() == 5, "C opens exactly five choices and pauses gameplay")
	check(game.appearance_menu.buttons.royal.disabled, "royal card is visibly locked before the achievement")
	await capture("after-wardrobe-locked")
	await click(game.appearance_menu.buttons.ranger)
	check(game.player.appearance_id == "ranger", "real mouse selects ranger from C menu")
	check(game.arsenal.hero_stats() == stats and game.pack.snapshot() == economy, "appearance changes no combat stats or economy")
	await key(KEY_C)
	check(not paused and not game.appearance_menu.visible and not game.pause_panel.visible, "C closes wardrobe without opening another pause UI")
	await key(KEY_F5)
	game.player.set_appearance("explorer")
	game.player.play_interaction("rock")
	game.player.pose_timer = 0.2
	game.farm._minutes = 0.7
	await key(KEY_F9)
	check(game.player.appearance_id == "ranger", "F9 restores selected appearance")
	check(game.player.visual_action == "" and game.player.visual_timer == 0 and game.player.pose_timer == 0, "load clears contextual and combat poses")
	check(game.farm._minutes == 0, "load discards pending pre-load farm time")
	var path: String = game.save_path
	game.queue_free()
	await create_timer(0.4).timeout
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = path
	root.add_child(game)
	await process_frame
	freeze()
	check(game.player.appearance_id == "ranger", "selected look survives destroyed and recreated campaign scene")
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value("player", "appearance", "royal")
	cfg.set_value("player", "royal_unlocked", true)
	cfg.set_value("progress", "boss_defeated", true)
	cfg.set_value("progress", "story_stage", 3)
	cfg.set_value("dungeon", "state", {})
	cfg.save(path)
	await key(KEY_F9)
	check(not game.player.royal_unlocked and game.player.appearance_id == "traveller", "cosmetic and legacy boss/story flags cannot grant royal form")
	cfg.set_value("player", "appearance", "unknown-look")
	cfg.save(path)
	await key(KEY_F9)
	check(game.player.appearance_id == "traveller", "unknown saved appearance safely falls back")
	# Defeat-only fixture must not unlock until the real relic interaction succeeds.
	var ruins: KingdomRuins = game.world.ruins
	ruins.enter(game, 4, Vector2i(15, 7))
	game.player.position = ruins.point(4, Vector2i(15, 7))
	ruins.interact(game)
	check(not ruins.victory_claimed and not game.player.royal_unlocked, "protected relic cannot unlock royal before guardian defeat")
	ruins.defeated.append("ancient_guardian")
	game._update_hud()
	check(not game.player.royal_unlocked, "guardian defeat alone does not grant cosmetic reward")
	ruins.interact(game)
	check(ruins.victory_claimed and "relic" in ruins.opened and game.player.royal_unlocked, "successful actual relic interaction derives royal access immediately")
	await key(KEY_C)
	check(not game.appearance_menu.buttons.royal.disabled, "earned reward is selectable in the real wardrobe")
	await click(game.appearance_menu.buttons.royal)
	await capture("after-wardrobe-earned")
	await key(KEY_ESCAPE)
	check(game.player.appearance_id == "royal" and not paused, "mouse equips earned royal and Escape returns to game")
	game.player.set_appearance("traveller")
	await key(KEY_F9)
	check(game.player.appearance_id == "royal" and game.player.royal_unlocked, "earned royal appearance persists with dungeon achievement")
	game.player.in_dungeon = false
	game.player.position = Vector2(400, 1870)
	game.player.sync_camera_bounds()
	game.player.reset_visual_state()
	await capture("after-field")
	var renderer: Node2D = game.get_node("ArsenalVisuals")
	game.player.attack_timer = 0.0
	game.player.pose_timer = 0.0
	for kind: String in ["tree", "rock", "berry", "herb", "crystal"]:
		var node: Dictionary = {}
		for candidate: Dictionary in game.world.resources:
			if candidate.kind == kind and candidate.alive and Rect2(680, 420, 1850, 2350).has_point(candidate.position):
				node = candidate
				break
		check(not node.is_empty(), "campaign has gatherable " + kind)
		if node.is_empty():
			continue
		game.player.position = node.position + Vector2(55 if kind == "tree" else 25, 0)
		game.player.stamina = 100.0
		var old_amount: int = node.amount
		var old_max: float = game.player.max_stamina
		game.player.gather()
		var expected: String = {"tree": "chop", "rock": "mine", "crystal": "mine", "berry": "harvest", "herb": "harvest"}[kind]
		check(game.player.visual_action == expected and node.amount == old_amount - 1 and is_equal_approx(game.player.stamina, 92.0 + game.player.max_stamina - old_max), kind + " resolves one reward, one stamina price and contextual pose")
		check(not renderer.held_weapon_visible(), "combat weapon hidden during " + expected)
		await capture("after-gather-" + kind)
	game.player.reset_visual_state()
	check(renderer.held_weapon_visible(), "held weapon returns after visual reset")
	game.player.take_damage(1)
	check(not renderer.held_weapon_visible(), "held weapon hides on hurt")
	game.player.health = 1
	game.player.take_damage(100)
	check(not renderer.held_weapon_visible() and game.player.visual_action == "death", "held weapon hides on death")
	game._load_game()
	check(renderer.held_weapon_visible() and game.player.visual_action == "", "load clears death pose and restores held weapon")
	# Fractional growth save regression. Freeze processing so each step is exact.
	game.player.in_dungeon = false
	game.player.position = game.farm.plot_position(0)
	game.pack.execute("farm_kit")
	game.pack.execute("farm_plant", {"plot": 0, "crop": "carrot"})
	game.pack.execute("farm_water", {"plot": 0})
	game.farm.reset_pending_time()
	var age: float = game.pack.snapshot().farm.plots[0].age
	game.farm._process(0.125)
	check(game._save_game(), "fractional growth save succeeds")
	check(is_equal_approx(float(game.pack.snapshot().farm.plots[0].age), age + 0.25), "save flushes final quarter-minute before pack snapshot")
	game.farm._process(0.3)
	game._load_game()
	check(is_equal_approx(float(game.pack.snapshot().farm.plots[0].age), age + 0.25) and game.farm._minutes == 0, "F9 restores exact growth without replaying unsaved time")
	game.farm._process(0.125)
	game._save_game()
	check(is_equal_approx(float(game.pack.snapshot().farm.plots[0].age), age + 0.5), "next save adds only post-load active growth")
	var catalog = preload("res://pack/pack_catalog.gd")
	var icons_ok := true
	for item: String in catalog.ITEMS:
		var definition: Dictionary = catalog.ITEMS[item]
		if definition.has("farm_icon"):
			var texture: AtlasTexture = game.pack_gameplay.window._texture(item)
			icons_ok = icons_ok and texture.atlas.resource_path == "res://farm/assets/crops.png" and texture.region == Rect2(int(definition.farm_icon[0]) * 16, int(definition.farm_icon[1]) * 16, 16, 16)
	check(icons_ok, "every farm inventory item uses original crop icon region")
	await key(KEY_C)
	await key(KEY_H)
	check(game.appearance_menu.visible and not game.farm.panel.visible, "farm shortcut cannot stack a second modal over wardrobe")
	await key(KEY_ESCAPE)
	game.queue_free()
	await create_timer(0.4).timeout
	print("HOMESTEAD TEST: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)

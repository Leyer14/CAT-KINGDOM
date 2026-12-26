extends SceneTree
## Integration fixtures are explicit. Separate keyboard walkthroughs establish
## both complete dungeons without modifying health, rewards or boss state.
var game: Node
var checks := 0
var failures := 0
const SAVE := "user://crossroads-test.save"

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if ok:
		print("CROSSROADS OK: " + message)
	else:
		failures += 1
		printerr("CROSSROADS FAILED: " + message)

func key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
		await physics_frame

func freeze() -> void:
	game.set_process(false)
	game.world.set_process(false)
	game.player.set_physics_process(false)
	game.farm.set_process(false)
	game.combat.set_process(false)

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = SAVE
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(SAVE + suffix)
	root.add_child(game)
	await process_frame
	freeze()
	check(game.player.appearance_id == "traveller" and game.farm != null and game.desktop_hud != null and game.world.bog != null, "normal scene connects hero, farm, compact HUD and both dungeons")
	check(not game.player.royal_unlocked, "fresh campaign has royal locked")
	var bog: KingdomBogShrine = game.world.bog
	var ruins: KingdomRuins = game.world.ruins
	# Side-dungeon achievement fixture cannot complete the forest story.
	bog.enter(game, 2)
	bog.boss_defeated = true
	bog.guardian().alive = false
	game.player.position = bog.point(2, Vector2i(15, 4))
	bog.interact(game)
	check(bog.reward_claimed and not game.player.royal_unlocked and not game.boss_defeated, "shrine charm never grants royal or forest relic victory")
	check("СВЯТИЛИЩЕ" in game.ruins_title.text and "Святилище" in game.desktop_hud.region.text, "shrine has its own contextual title")
	check("Забрать" not in game.interaction_hint.text and "получен" in game.desktop_hud.objective.text, "claimed charm has no obsolete pickup instruction")
	bog.leave()
	game.player.position = game.farm.plot_position(0)
	game._update_region()
	game._update_hud()
	check(game.ruins_title.text.is_empty() and not game.ruins_panel.visible and not game.boss_health.visible, "overworld clears both dungeon title and boss UI immediately")
	check("Руины" not in game.desktop_hud.region.text and "Святилище" not in game.desktop_hud.region.text, "farm never displays a dungeon heading")
	# Exact cost/refund contract, with physics and regen frozen.
	game.player.stamina = 100.0
	game.player.dodge_timer = 0.0
	game.player.dodge_cooldown = 0.0
	bog.previous_dodge = false
	game.player.do_dodge()
	bog.tick(game, 0.0)
	check(is_equal_approx(game.player.stamina, 88.0), "earned charm refunds exactly six of eighteen stamina outside shrine")
	bog.tick(game, 0.0)
	check(is_equal_approx(game.player.stamina, 88.0), "same dodge cannot refund twice")
	game.player.do_dodge()
	bog.tick(game, 0.0)
	check(is_equal_approx(game.player.stamina, 88.0), "rejected cooldown dodge grants no refund")
	game.player.dodge_timer = 0.0
	game.player.dodge_cooldown = 0.0
	bog.tick(game, 0.0)
	bog.reward_claimed = false
	game.player.do_dodge()
	bog.tick(game, 0.0)
	check(is_equal_approx(game.player.stamina, 70.0), "unearned charm provides no refund")
	bog.reward_claimed = true
	game.player.dodge_timer = 0.0
	# Relic fixture drives the real guarded interaction, not a cosmetic flag.
	ruins.enter(game, 4, Vector2i(15, 6))
	ruins.interact(game)
	check(not game.player.royal_unlocked and not ruins.victory_claimed, "relic remains protected before ancient guardian defeat")
	ruins.defeated.append("ancient_guardian")
	game._update_hud()
	check(not game.player.royal_unlocked, "defeat without pickup still cannot grant royal")
	ruins.interact(game)
	check(game.recovered_forest_heart() and game.player.royal_unlocked, "royal derives from ancient guardian plus recovered relic")
	check("Забрать" not in game.interaction_hint.text and "Сердце леса у тебя" in game.desktop_hud.objective.text, "relic pickup immediately removes obsolete pickup goal and hint")
	game.player.set_appearance("royal")
	await key(KEY_F5)
	game.world.ruins.hint = "[E] Забрать Сердце леса"
	await key(KEY_F9)
	check("Забрать" not in game.interaction_hint.text, "F9 recomputes claimed relic hint without a process tick")
	check(game.player.appearance_id == "royal" and bog.reward_claimed, "F9 retains independent relic and charm achievements")
	var gold: int = game.coins
	var experience: int = game.xp
	ruins.interact(game)
	check(game.coins == gold and game.xp == experience, "repeating relic interaction after F9 grants nothing twice")
	ruins.enter(game, 0, Vector2i(2, 10))
	ruins.interact(game)
	game.player.position = game.farm.plot_position(0)
	game._update_region()
	game._update_hud()
	check(not game.player.in_dungeon and game.ruins_title.text.is_empty() and not game.interaction_hint.visible, "real ruins exit clears contextual dungeon UI")
	check("Вернись к Марсу" in game.desktop_hud.objective.text, "overworld story acknowledges relic already carried")
	game.story_stage = 2
	game.player.position = game.trader.position
	game.player.stamina = game.player.max_stamina
	game.player.gather()
	check(game.story_stage == 3 and "Лес спасён" in game.desktop_hud.objective.text, "Mars completes story only with actual forest relic")
	# Exercise all persistent systems in one save, then load repeatedly without
	# replaying transactions, growth, rewards, stamina refunds or upgrade costs.
	game.player.position = game.farm.plot_position(0)
	game.pack.execute("farm_kit")
	game.pack.execute("farm_plant", {"plot": 0, "crop": "carrot"})
	game.pack.execute("farm_water", {"plot": 0})
	game.arsenal.ranks.axe = 3
	game.arsenal.active_id = "axe"
	game._sync_progression(false)
	await key(KEY_F5)
	var economy: Dictionary = game.pack.snapshot()
	for repeat in range(3):
		await key(KEY_F9)
	check(game.pack.snapshot() == economy and game.arsenal.ranks.axe == 3 and game.arsenal.active_id == "axe", "three F9 reloads preserve farm and arsenal without repeated charges or rewards")
	check(not bog.active and not game.player.in_dungeon and game.ruins_title.text.is_empty(), "overworld reload cannot retain shrine title or active state")
	bog.enter(game, 1)
	bog.valves.assign(["west", "east"])
	await key(KEY_F5)
	bog.leave()
	await key(KEY_F9)
	check(bog.active and bog.current_room == 1 and bog.valves.size() == 2 and game.player.dungeon_bounds == bog.bounds(1), "F9 restores shrine room, valves and camera bounds independently of ruins room")
	check("СВЯТИЛИЩЕ" in game.ruins_title.text and not game.boss_health.visible, "shrine reload cannot show stale ruins guardian")
	bog.enter(game, 0, Vector2i(2, 10))
	bog.interact(game)
	check(not bog.active and not game.player.in_dungeon and game.ruins_title.text.is_empty(), "real shrine exit clears title immediately")
	var path: String = game.save_path
	game.queue_free()
	await create_timer(0.4).timeout
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = path
	root.add_child(game)
	await process_frame
	freeze()
	check(game.recovered_forest_heart() and game.world.bog.reward_claimed and game.player.appearance_id == "royal", "fresh campaign scene retains both dungeon achievements and earned appearance")
	check(game.arsenal.ranks.axe == 3 and game.pack.snapshot().farm.plots[0].crop == "carrot", "fresh scene keeps farm crop and upgraded weapon")
	var valid_path: String = game.save_path
	game.save_path = "user://nonexistent-crossroads-directory/failure.save"
	game._exit_game()
	check(not game._exiting and not game.is_queued_for_deletion(), "failed exit save keeps the current playable scene available for retry")
	game.save_path = valid_path
	game.queue_free()
	await create_timer(0.4).timeout
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(SAVE + suffix)
	print("CAT KINGDOM CROSSROADS: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)

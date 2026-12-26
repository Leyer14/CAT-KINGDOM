extends SceneTree
## Real campaign scene, actual desktop input. Explicit fixtures isolate economics.
var checks := 0
var failures := 0
var game: Node2D
var ui: Control
var proof_dir := ""

func check(value: bool, description: String) -> void:
	checks += 1
	if value:
		print("CAMPAIGN PACK OK: " + description)
	else:
		failures += 1
		printerr("CAMPAIGN PACK FAIL: " + description)

func key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame

func click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = root.get_final_transform() * point
	Input.parse_input_event(motion)
	await process_frame
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = root.get_final_transform() * point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await process_frame

func select_item(item: String) -> void:
	# Containers sort deferred; never compute a click from pre-layout coordinates.
	await process_frame
	await process_frame
	for button in ui._slots:
		if str(button.name).begins_with("Item_" + item + "_"):
			await click(button.get_global_rect().get_center())
			return
	check(false, "visible item card exists: " + item)

func uid(item: String) -> int:
	for value in game.pack.snapshot().entries:
		if value.item == item:
			return int(value.uid)
	return 0

func capture(filename: String) -> void:
	if not proof_dir.is_empty() and DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(proof_dir.path_join(filename + ".png"))

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		proof_dir = args[0]
		DirAccess.make_dir_recursive_absolute(proof_dir)
	call_deferred("run")

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://pack_campaign_test.save"
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path + suffix))
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.world.set_process(false)
	ui = game.pack_gameplay.window
	check(game.pack.snapshot().entries.is_empty() and game.coins == 0, "new campaign contains no standalone demo fixture rewards")
	check(ui.external_weapon_upgrades and ui.state == game.pack, "campaign binds one authoritative pack and external arsenal")
	await key(KEY_I)
	check(ui.visible and paused, "I opens live campaign inventory and pauses combat")
	await click(Vector2(350, 100))
	check(ui.mode == "bag", "crafting is unavailable away from the village trader")
	await key(KEY_ESCAPE)
	check(not ui.visible and not paused, "Escape closes inventory without opening the pause menu")

	# A real attack event in an authored dungeon room creates a spatial drop.
	game.world.ruins.enter(game, 0, Vector2i(20, 12))
	game.player.camera.reset_smoothing()
	await process_frame
	var enemy := {"position": game.player.position + Vector2(40, 0), "kind": "wolf", "hp": 1, "max_hp": 42, "alive": true, "respawn": 0.0, "ruins": true, "room": 0, "id": "pack_test_wolf"}
	game.world.enemies.append(enemy)
	game.player.facing = Vector2.RIGHT
	game.player.attack_timer = 0.0
	var target: Vector2 = game.player.get_global_transform_with_canvas() * Vector2(40, 0)
	await click(target)
	check(not enemy.alive and game.kills == 1 and game.coins == 7 and game.xp == 18, "real mouse attack grants the original kill reward exactly once")
	check(game.pack.snapshot().drops.size() == 1 and game.pack.snapshot().drops.values()[0].gold == 0, "combat also creates item-only loot without duplicate coins")
	var token: String = game.pack.snapshot().drops.keys()[0]
	check(game.pack_gameplay.locations[token].position == enemy.position and game.pack_gameplay.locations[token].room == 0, "enemy drop uses its real world position and room")
	await capture("after-gameplay-drop")
	await key(KEY_G)
	check(ui.visible and ui.mode == "loot", "G inspects nearby gameplay loot")
	await click(Vector2(312, 204))
	await capture("after-loot-inspection")
	await click(Vector2(760, 400))
	check(game.pack.count("leather") == 2 and game.pack.snapshot().drops.is_empty() and game.coins == 7, "mouse collects wolf materials once with no extra currency")
	check(not game.pack.execute("collect", {"token": token}).ok, "collected loot cannot be replayed")
	await key(KEY_I)
	game.world.ruins.enter(game, 0, Vector2i(23, 6))
	game.set_process(true)
	await key(KEY_E)
	game.set_process(false)
	check("supply" in game.world.ruins.opened and game.berries == 4 and game.coins == 19, "real E opens a campaign chest and retains its original single reward")
	check(game.pack.snapshot().drops.has("ruins:supply") and game.pack.snapshot().drops["ruins:supply"].gold == 0, "unopened chest additionally creates one item-only spatial cache")
	var chest_before: Dictionary = game.pack.snapshot()
	game.set_process(true)
	await key(KEY_E)
	game.set_process(false)
	check(game.pack.snapshot() == chest_before, "pressing E on an opened chest cannot reroll or duplicate its contents")
	await key(KEY_G)
	await click(Vector2(312, 204))
	await capture("after-chest")
	await click(Vector2(760, 400))
	check(game.pack.count("ore") >= 3 and game.pack.count("potion") >= 1 and game.coins == 19, "chest UI collection grants materials without paying the old coins twice")
	await key(KEY_I)
	game.world.ruins.enter(game, 5, Vector2i(22, 10))
	game.set_process(true)
	await key(KEY_E)
	game.set_process(false)
	var annex_location: Dictionary = game.pack_gameplay.locations["ruins:secret_cache"].duplicate(true)
	game._save_game()
	var annex_before: Dictionary = game.pack.snapshot()
	game._load_game()
	check(game.pack_gameplay.locations["ruins:secret_cache"] == annex_location and annex_location.room == 5 and game.pack.snapshot() == annex_before, "sixth-room secret chest keeps exact position, room and one-time ownership after load")

	# A genuine old ConfigFile snapshot, not the separate module demo save.
	var legacy := ConfigFile.new()
	legacy.set_value("player", "position", game.trader.position + Vector2(0, 50))
	legacy.set_value("player", "health", 73)
	legacy.set_value("inventory", "wood", 14)
	legacy.set_value("inventory", "stone", 12)
	legacy.set_value("inventory", "berries", 4)
	legacy.set_value("progress", "coins", 300)
	legacy.set_value("progress", "xp", 80)
	legacy.set_value("progress", "weapon_level", 3)
	legacy.set_value("progress", "hunt_claimed", true)
	legacy.set_value("dungeon", "state", {"opened": ["supply"]})
	legacy.save(game.save_path)
	game._load_game()
	check(game.wood == 14 and game.stone == 12 and game.berries == 4 and game.coins == 300, "old scalar inventory and money migrate into pack exactly")
	check(game.weapon_level == 3 and game.player.health == 73 and game.hunt_claimed, "migration preserves arsenal, health and claimed quest flags")
	game.spawn_chest_loot("supply")
	check(game.pack.snapshot().drops.is_empty(), "already-open old chest cannot grant the new items on migration")
	game._save_game()
	var migrated: Dictionary = game.pack.snapshot()
	game._load_game()
	check(game.pack.snapshot() == migrated, "second load does not repeat migration or rewards")
	game.wood += 1
	check(game.pack.count("wood") == 15, "legacy scalar caller updates the same pack instead of a duplicate wallet")
	game.pack.execute("pickup", {"item": "wood", "count": 1})
	check(game.wood == 16, "pack transactions are immediately visible to legacy progression")

	# Explicit integration-test materials, not production starter inventory.
	for pair in [["ore", 30], ["leather", 20], ["herb", 12], ["crystal", 8], ["stone", 30], ["wood", 25], ["potion", 3], ["tonic", 2]]:
		game.pack.execute("pickup", {"item": pair[0], "count": pair[1]})
	game.coins = 1000
	game.player.position = game.trader.position + Vector2(0, 50)
	game.player.in_dungeon = false
	game.player.sync_camera_bounds()
	game.player.camera.reset_smoothing()
	game._update_hud()
	await key(KEY_I)
	await capture("after-inventory")
	await click(Vector2(350, 100))
	await select_item("moonmail")
	check(ui.mode == "craft" and ui.selected_item == "moonmail", "mouse opens the actual village crafting station")
	await capture("after-crafting")
	await click(Vector2(760, 400))
	check(game.pack.count("moonmail") == 1 and game.coins == 930 and game.pack.count("ore") == 20, "armor crafting charges its exact recipe once")
	await click(Vector2(130, 100))
	await select_item("moonmail")
	await click(Vector2(760, 400))
	check(game.player.equipment_armor_bonus == 12 and game.player.armor == game.arsenal.hero_stats().armor + 12, "equipped crafted armor changes the real player's defense")
	var hp: int = game.player.health
	game.player.take_damage(23)
	check(game.player.health == hp - maxi(1, 23 - game.player.armor), "live damage calculation consumes equipment defense")
	await click(Vector2(660, 435))
	check(game.pack.entry(uid("moonmail")).level == 1 and game.player.equipment_armor_bonus == 14 and game.coins == 910, "armor upgrade adds defense and charges once")
	await click(Vector2(760, 400))
	check(game.player.equipment_armor_bonus == 0, "unequip removes the armor bonus")
	await click(Vector2(760, 400))
	check(game.player.equipment_armor_bonus == 14, "re-equip restores but never stacks armor")
	check(ui._tertiary.disabled and ui._sell.disabled, "equipped armor cannot be discarded or sold")

	await click(Vector2(350, 100))
	await select_item("iron_sword")
	await click(Vector2(760, 400))
	await click(Vector2(130, 100))
	await select_item("iron_sword")
	game.arsenal.active_id = "bow"
	await click(Vector2(760, 400))
	check(game.arsenal.active_id == "sword" and game.weapon_profile().damage == game.arsenal.stats().damage + 6, "equipping a crafted blade selects swords and adds only its delta, never another base weapon hit")
	var before: Dictionary = game.pack.snapshot()
	var rank: int = game.weapon_level
	var cost: Dictionary = game.arsenal.upgrade_cost()
	await click(Vector2(660, 435))
	check(game.pack_gameplay.arsenal_dialog.visible and game.pack.snapshot() == before and game.weapon_level == rank, "external arsenal handoff itself costs nothing")
	await capture("after-arsenal-handoff")
	await click(game.pack_gameplay.arsenal_confirm.get_global_rect().get_center())
	check(game.weapon_level == rank + 1 and game.wood == _count(before, "wood") - cost.wood and game.stone == _count(before, "stone") - cost.stone and game.coins == before.gold - cost.coins, "arsenal confirmation charges the sole family-rank recipe exactly once")
	check(game.pack.entry(uid("iron_sword")).level == 0, "family rank is never copied into pack enhancement")
	await click(Vector2(660, 435))
	var cancel_before: Dictionary = game.pack.snapshot()
	await click(game.pack_gameplay.arsenal_cancel.get_global_rect().get_center())
	check(game.pack.snapshot() == cancel_before, "canceling the arsenal handoff cannot charge resources")

	await click(Vector2(600, 100))
	await select_item("potion")
	var money: int = game.coins
	var stock: int = game.pack.snapshot().shop.potion
	var potions: int = game.pack.count("potion")
	await click(Vector2(760, 400))
	check(game.pack.count("potion") == potions + 1 and game.coins == money - 28 and game.pack.snapshot().shop.potion == stock - 1, "live merchant purchase shares coins and finite stock")
	await capture("after-trading")
	await click(Vector2(660, 435))
	check(game.pack.count("potion") == potions and game.coins == money - 14, "merchant sell removes one item and gives its exact half-price")
	await key(KEY_I)
	await key(KEY_2)
	check(game.weapon_profile().damage == game.arsenal.stats().damage, "switching to axe does not inherit the equipped sword blade bonus")
	await key(KEY_1)
	game.player.health = 37
	game.player.stamina = 10.0
	await key(KEY_I)
	await select_item("potion")
	await click(Vector2(760, 400))
	check(game.player.health == 97 and game.pack.count("potion") == potions - 1, "consumable UI applies healing to the campaign player")
	await click(Vector2(760, 400))
	check(game.player.health == game.player.max_health, "second potion clamps to the current progression health maximum")
	var remaining: int = game.pack.count("potion")
	await click(Vector2(760, 400))
	check(game.pack.count("potion") == remaining and ui._primary.disabled, "full health disables use without consuming the remaining potion")
	await select_item("tonic")
	await click(Vector2(760, 400))
	check(game.player.stamina == 60.0 and game.pack.count("tonic") == 1, "tonic applies stamina exactly once while the world is paused")

	await select_item("wood")
	await click(Vector2(870, 435))
	var drops: Dictionary = game.pack.snapshot().drops
	check(drops.size() == 1 and drops.values()[0].entries[0].count == 1, "discarding an unequipped item creates one persistent ground item")
	var dropped: String = drops.keys()[0]
	var location: Dictionary = game.pack_gameplay.locations[dropped].duplicate(true)
	await key(KEY_I)
	game.player.position += Vector2(350, 0)
	game._save_game()
	await key(KEY_F9)
	check(game.pack_gameplay.locations[dropped] == location and game.pack.snapshot().drops == drops, "F9 preserves exact drop position, room, contents and ownership")
	await key(KEY_I)
	await click(Vector2(820, 100))
	check(ui.accessible_drops.is_empty(), "loot UI cannot collect distant items from the other side of the world")
	await key(KEY_I)
	game.player.position = location.position
	await key(KEY_G)
	await click(Vector2(312, 204))
	await click(Vector2(760, 400))
	check(not game.pack.snapshot().drops.has(dropped), "returning to its world location allows the saved item to be collected")
	await key(KEY_I)
	game._save_game()
	var stable: Dictionary = game.pack.snapshot()
	game._load_game()
	check(game.pack.snapshot() == stable and game.player.equipment_armor_bonus == 14, "equipment, enhancements, stock, money and claims survive another load without stacking")
	game._save_game()
	check(FileAccess.file_exists(game.save_path + ".bak"), "campaign save retains a last-good backup")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path))
	game._load_game()
	check(game.pack.snapshot() == stable, "missing primary save recovers its last-good backup without duplicate rewards")
	game._save_game()
	var broken := ConfigFile.new()
	broken.load(game.save_path)
	var invalid: Dictionary = broken.get_value("pack", "state")
	invalid.gold = -1
	broken.set_value("pack", "state", invalid)
	broken.save(game.save_path)
	game._load_game()
	check(game.pack.snapshot() == stable, "invalid new pack save aborts instead of replaying legacy scalar rewards")

	# Full-bag integration: world nodes and old reward callers must not lose items.
	var tiny = load("res://pack/pack_state.gd").new(1)
	tiny.execute("pickup", {"item": "wood", "count": 99})
	game.pack.restore(tiny.snapshot())
	game.player.position += Vector2(350, 0)
	game.world.resources.clear()
	var node := {"kind": "tree", "position": game.player.position + Vector2(24, 0), "alive": true, "amount": 3}
	game.world.resources.append(node)
	var gathered: int = game.wood_gathered_total
	game._on_gather_requested()
	check(node.amount == 3 and game.wood_gathered_total == gathered, "full pack cannot deplete a resource or advance gathering rewards")
	game.berries += 4
	check(game.pack.count("berry") == 0 and game.pack.snapshot().drops.size() == 1, "legacy reward overflow becomes a recoverable spatial bag rather than disappearing")
	await key(KEY_G)
	await click(Vector2(312, 204))
	check(ui._primary.disabled and game.pack.snapshot().drops.size() == 1, "full-bag collect stays disabled and the complete reward remains on the ground")
	await capture("after-full-bag")
	await key(KEY_I)
	game._save_game()
	var overflow: Dictionary = game.pack.snapshot()
	game._load_game()
	check(game.pack.snapshot() == overflow, "full-bag overflow is saved and reloaded without loss or extra rewards")
	paused = false
	game.queue_free()
	await create_timer(0.3).timeout
	print("CAT KINGDOM CAMPAIGN PACK: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)

func _count(data: Dictionary, item: String) -> int:
	var total := 0
	for value in data.entries:
		if value.item == item:
			total += int(value.count)
	return total

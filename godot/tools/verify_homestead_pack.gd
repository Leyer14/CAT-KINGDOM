extends SceneTree
## Run externally against the EXE's embedded PCK with Linux Godot.
## This is a packaged-resource/interoperability probe, not native Windows proof.
var failures := 0
var game: Node2D

func check(value: bool, message: String) -> void:
	if value:
		print("PACKAGED HOMESTEAD OK: " + message)
	else:
		failures += 1
		printerr("PACKAGED HOMESTEAD FAIL: " + message)

func key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://packaged-homestead.save"
	root.add_child(game)
	await process_frame
	check(is_instance_valid(game.farm) and game.farm._plants.size() == 44, "real farm adapter and 44 crop sprites load from embedded PCK")
	check(game.player.available_appearances().size() == 5 and not game.player.royal_unlocked, "all five hero atlases load; royal stays locked")
	check(game.trader.sprite_frames.get_frame_texture("idle", 0).atlas.resource_path == "res://hero/mars.png", "original Mars atlas is packaged")
	await key(KEY_C)
	check(paused and game.appearance_menu.visible and game.appearance_menu.buttons.royal.disabled, "C opens packaged wardrobe with locked royal")
	game.appearance_menu.buttons.herbalist.grab_focus()
	await key(KEY_ENTER)
	await key(KEY_ESCAPE)
	check(game.player.appearance_id == "herbalist" and not paused, "mapped wardrobe controls equip and save herbalist")
	game.player.set_appearance("traveller")
	await key(KEY_F9)
	check(game.player.appearance_id == "herbalist", "F9 restores packaged outfit")
	game.player.position = Vector2(400, 1810)
	await key(KEY_H)
	check(game.farm.panel.visible and paused, "H opens packaged farm ledger")
	game.farm.panel._kit.grab_focus()
	await key(KEY_ENTER)
	await key(KEY_ESCAPE)
	check(game.pack.count("seed_carrot") == 3 and not paused, "packaged farm starter kit uses authoritative inventory")
	game.player.position = game.farm.plot_position(0)
	await key(KEY_E)
	await key(KEY_E)
	check(game.pack.snapshot().farm.plots[0].crop == "carrot" and game.pack.snapshot().farm.plots[0].watered, "packaged E plants and waters through production wiring")
	game._save_game()
	game._load_game()
	check(game.pack.snapshot().farm.plots[0].watered, "crop state survives packaged save/load")
	check(not ResourceLoader.exists("res://hero/hero_test.gd") and not ResourceLoader.exists("res://tests/homestead_test.gd"), "test scripts are excluded from distribution")
	game.queue_free()
	await create_timer(0.4).timeout
	print("PACKAGED HOMESTEAD: %d failures" % failures)
	quit(1 if failures else 0)

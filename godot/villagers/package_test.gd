extends SceneTree
## External probe against a Windows EXE's embedded PCK on Linux Godot.
## This verifies packaged resources and scripting interoperability, not native Windows.
var failures := 0
var checks := 0
var game: Node2D

func check(value: bool, message: String) -> void:
	checks += 1
	if value:
		print("VILLAGE PACKAGE OK: " + message)
	else:
		failures += 1
		printerr("VILLAGE PACKAGE FAIL: " + message)

func _initialize() -> void:
	call_deferred("run")

func key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://packaged-village.save"
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path + suffix))
	root.add_child(game)
	await create_timer(0.2).timeout
	var village: Node2D = game.get_node_or_null("VillageLife")
	check(village != null and village.residents.size() == 3, "production village module loads from embedded PCK")
	if village == null:
		quit(1)
		return
	for id in ["borey", "leya", "sova"]:
		var actor: Node2D = village.residents[id]
		var atlas: Texture2D = actor.sprite.sprite_frames.get_frame_texture("work_up", 2).atlas
		check(atlas.get_size() == Vector2(512, 256), id + " full animated atlas packaged")
		check(load("res://villagers/art/" + id + "_portrait.png").get_size() == Vector2(128, 128), id + " portrait packaged")
	check(ResourceLoader.exists("res://villagers/art/props.png"), "physical workplace pixel-art props packaged")
	check(game.trader.sprite_frames.get_frame_texture("idle", 0).atlas.resource_path == "res://hero/mars.png", "original Mars preserved in package")
	await key(KEY_J)
	check(paused and village.panel.visible and not village.panel.talking and village.panel.buttons.accept.disabled, "packaged J journal cannot transact remotely")
	await key(KEY_ESCAPE)
	game.player.position = village.residents.borey.position + Vector2(0, 32)
	await key(KEY_E)
	check(paused and village.panel.visible and village.panel.selected == "borey", "packaged E opens conversation through real input")
	village.panel.buttons.accept.grab_focus()
	await key(KEY_ENTER)
	check(village.ledger.person("borey").accepted, "packaged Enter accepts and persists personal quest")
	await key(KEY_ESCAPE)
	await key(KEY_F9)
	check(village.ledger.person("borey").accepted and game.xp == 0 and game.coins == 0, "packaged F9 restores acceptance without any reward duplication")
	check(not ResourceLoader.exists("res://villagers/ledger_test.gd") and not ResourceLoader.exists("res://villagers/village_walkthrough.gd") and not ResourceLoader.exists("res://villagers/package_test.gd"), "development tests and input scripts excluded from distribution")
	game.queue_free()
	await create_timer(0.3).timeout
	print("VILLAGE PACKAGE: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

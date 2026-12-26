extends SceneTree
var failed := false
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	if scene == null:
		printerr("PACKAGED FAIL: main scene missing")
		quit(1)
		return
	var game = scene.instantiate()
	game.save_path = "user://packaged_campaign_test.save"
	root.add_child(game)
	await process_frame
	if game.pack == null or game.pack_gameplay == null:
		failed = true
		printerr("PACKAGED FAIL: pack campaign wiring missing")
	var ui: Control = game.pack_gameplay.window
	game.pack_gameplay.open()
	await process_frame
	if not ui.visible or not ui.external_weapon_upgrades or ui.theme.default_font == null or not ui.theme.default_font.has_char(0x0416):
		failed = true
		printerr("PACKAGED FAIL: inventory, Cyrillic font or external arsenal missing")
	else:
		print("PACKAGED OK: main campaign, authored pack UI/font and arsenal delegation load from exported Windows PCK")
	game.pack_gameplay.close()
	game.queue_free()
	await create_timer(0.3).timeout
	quit(1 if failed else 0)

extends SceneTree
## Exported executable smoke test with graceful scene disposal before process exit.
var game

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://cat_kingdom_export_smoke.save"
	root.add_child(game)
	for index in range(120):
		await process_frame
	if not is_instance_valid(game):
		printerr("EXPORTED LAUNCH FAILED: game scene disappeared during startup")
		quit(1)
		return
	game.queue_free()
	await process_frame
	await process_frame
	if is_instance_valid(game):
		printerr("EXPORTED LAUNCH FAILED: scene was not disposed")
		quit(1)
		return
	print("EXPORTED LAUNCH OK: 120 frames, live scene and clean disposal")
	quit()

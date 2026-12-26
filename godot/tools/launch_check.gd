extends SceneTree
## Exercise the real application's two exit controls; an abrupt --quit-after
## tears down the engine before asynchronous Ogg playback can release resources.
var exit_deadline := 0

func _initialize() -> void:
	process_frame.connect(watchdog)
	call_deferred("run")

func watchdog() -> void:
	if exit_deadline > 0 and Time.get_ticks_msec() > exit_deadline:
		printerr("LAUNCH FAILED: graceful exit did not terminate the game")
		quit(1)

func run() -> void:
	var mode := "menu"
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		mode = args[0]
	var game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://launch_check.save"
	root.add_child(game)
	for index in range(120):
		await process_frame
	if auto_accept_quit or game.music.context.is_empty():
		printerr("LAUNCH FAILED: close handler or live music missing")
		quit(1)
		return
	if mode == "window":
		game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	else:
		game._toggle_pause()
		var exit_button := game.pause_panel.find_child("ExitGame", true, false) as Button
		if not paused or exit_button == null:
			printerr("LAUNCH FAILED: pause menu exit button missing")
			quit(1)
			return
		exit_button.pressed.emit()
	if paused or not game.is_queued_for_deletion():
		printerr("LAUNCH FAILED: exit failed to unpause and retire the scene")
		quit(1)
		return
	# A second request must not schedule a second shutdown or touch freed nodes.
	game._exit_game()
	await process_frame
	if is_instance_valid(game):
		printerr("LAUNCH FAILED: exited scene is still alive")
		quit(1)
		return
	print("LAUNCH OK: 120 running frames, live music, %s control and scene disposal" % mode)
	exit_deadline = Time.get_ticks_msec() + 3000

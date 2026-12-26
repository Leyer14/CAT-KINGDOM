extends SceneTree
## Exercises the real viewport event pipeline, not direct button signals.
var game: Node
var failures := 0
var checks := 0
const SAVE = "user://desktop_hud_test.save"

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if ok:
		print("HUD OK: " + message)
	else:
		failures += 1
		printerr("HUD FAILED: " + message)

func key(code: Key, shift := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.shift_pressed = shift
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.shift_pressed = shift
	Input.parse_input_event(event)
	await process_frame

func click(control: Control) -> void:
	var p := root.get_screen_transform() * control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.global_position = p
	Input.parse_input_event(motion)
	await process_frame
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = p
		event.global_position = p
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame

func find_button(node: Node, node_name: String) -> Button:
	return node.find_child(node_name, true, false) as Button

func run() -> void:
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(SAVE + suffix)
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = SAVE
	root.add_child(game)
	await physics_frame
	await process_frame
	await create_timer(0.05).timeout
	var hud: Node = game.desktop_hud
	var status: KingdomArsenalStatus = game.get_node("HUD/ArsenalStatus")
	if DisplayServer.get_name() == "headless":
		# Dummy font ascent/descent is about 2x GL in Godot 4.4.1; the actual
		# rendered rectangle is checked by this same suite under a GL display.
		check(status.custom_minimum_size == Vector2(256, 110), "compact vitals design size (dummy font metrics; GL checks rendered bounds)")
	else:
		check(status.size.x <= 270 and status.size.y <= 120, "vitals occupy a compact corner, not a side panel (%s)" % status.size)
	check(not game.overworld_panel.visible and not game.ruins_panel.visible, "legacy detail panels never obscure gameplay")
	check(status.health.value == game.player.health and status.stamina.max_value == game.player.max_stamina, "health and stamina read real player values")
	check("Ур. 1" in status.level_label.text and "XP 0 / 60" in status.level_label.text, "level and XP threshold remain permanently visible")
	check(status.mouse_filter == Control.MOUSE_FILTER_IGNORE and status.health_text.mouse_filter == Control.MOUSE_FILTER_IGNORE, "informational HUD regions pass through combat clicks")
	check("Марсом" in hud.objective.text, "village card shows only the current story objective")
	if DisplayServer.get_name() != "headless":
		check(hud.objective_card.get_global_rect().end.y <= hud.dock.position.y, "objective refits above controls after font metrics settle")
	await key(KEY_J)
	check(paused and hud.journal.visible and hud.shade.visible, "J opens journal and pauses world")
	check(root.gui_get_focus_owner() == hud.journal_close, "journal opens with keyboard focus on safe return")
	var clock_before: float = game.game_minutes
	await create_timer(0.12).timeout
	check(is_equal_approx(game.game_minutes, clock_before), "journal freezes the game clock")
	for i in range(4):
		await key(KEY_TAB)
		var focused := root.gui_get_focus_owner()
		check(focused != null and hud.journal.is_ancestor_of(focused), "journal Tab focus remains inside modal")
	await key(KEY_ESCAPE)
	check(not paused and not hud.journal.visible and not hud.shade.visible, "Escape closes journal without accidentally opening pause")
	await click(hud.pause_button)
	check(paused and game.pause_panel.visible, "mouse pause button pauses without attacking")
	check(root.gui_get_focus_owner() == hud.resume_button, "pause starts with visible focus on Continue")
	await key(KEY_ESCAPE)
	check(not paused and not game.pause_panel.visible and not hud.shade.visible, "Escape resumes even though main is paused")
	await key(KEY_ESCAPE)
	check(paused and game.pause_panel.visible, "Escape opens pause through keyboard")
	await key(KEY_ENTER)
	check(not paused and not game.pause_panel.visible, "Enter activates focused Continue")
	game.kills = 5
	hud.refresh_context()
	check("Награда" in hud.journal_button.text, "completed quest signals a contextual reward without another panel")
	await click(hud.journal_button)
	var money: int = game.coins
	await click(hud.reward_button)
	check(game.hunt_claimed and game.coins == money + 35, "mouse reward button uses campaign transaction exactly once")
	check(hud.reward_button.disabled, "claimed reward is disabled immediately")
	await click(hud.reward_button)
	check(game.coins == money + 35, "repeated click cannot duplicate quest reward")
	await key(KEY_J)
	await key(KEY_I)
	check(paused and game.pack_gameplay.window.visible, "reserved I still opens inventory")
	await key(KEY_J)
	check(not hud.journal.visible and game.pack_gameplay.window.visible, "journal cannot overlap inventory")
	await key(KEY_I)
	check(not paused and not game.pack_gameplay.window.visible, "I closes inventory and resumes")
	game.berries = 2
	game.player.health = 40
	game.wood = 100
	game.stone = 100
	game.coins = 1000
	await key(KEY_ESCAPE)
	await click(find_button(game.pause_panel, "EatBerry"))
	check(game.player.health == 65 and game.berries == 1, "legacy healing remains accessible by pause button")
	var old_rank: int = game.weapon_level
	await click(find_button(game.pause_panel, "Upgrade"))
	check(game.weapon_level == old_rank + 1, "legacy weapon upgrade remains accessible by pause button")
	var old_structures: int = game.world.structures.size()
	await click(find_button(game.pause_panel, "Campfire"))
	check(game.world.structures.size() == old_structures + 1, "legacy campfire remains accessible by pause button")
	await click(find_button(game.pause_panel, "Save"))
	check(not paused and FileAccess.file_exists(SAVE), "save control persists game and resumes")
	game.world.ruins.enter(game, 4, Vector2i(18, 10))
	await process_frame
	hud.refresh_context()
	check(status.visible and game.boss_health.visible, "vitals persist in ruins alongside boss health")
	check(game.boss_health.size.y <= 10, "boss health remains a thin strip, not a default tall progress widget")
	check(hud.objective.text == game.world.ruins.objective(), "ruins card uses real dungeon objective")
	if DisplayServer.get_name() != "headless":
		check(hud.objective_card.get_global_rect().end.y <= hud.dock.position.y, "two-line dungeon objective does not overlap controls")
	var guardian: Dictionary
	for enemy in game.world.enemies:
		if enemy.kind == "boss" and enemy.get("room", -1) == 4:
			guardian = enemy
	guardian.mode = "slam"
	hud.refresh_context()
	check("SPACE" in game.boss_status.text, "boss slam cue states the evasive input, not just a color")
	guardian.alive = false
	hud.refresh_context()
	check(not game.boss_health.visible, "boss cue disappears on victory")
	check(game.get_node("HUD/MiniMap").size.x <= 154, "minimap is compact in forest and ruins")
	for node_name in ["ExitGame", "Credits", "Sound", "Save"]:
		check(find_button(game.pause_panel, node_name) != null, node_name + " remains accessible")
	paused = false
	game.queue_free()
	await create_timer(0.4).timeout
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(SAVE + suffix)
	print("CAT KINGDOM DESKTOP HUD: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)

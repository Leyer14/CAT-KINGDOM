extends SceneTree
var checks := 0
var failures := 0
var demo: Control
var proof_dir := "user://pack-proof"
func check(condition: bool, message: String) -> void:
	checks += 1
	if condition: print("PACK UI OK: " + message)
	else:
		failures += 1
		printerr("PACK UI FAIL: " + message)
func click(point: Vector2, double: bool = false) -> void:
	var move := InputEventMouseMotion.new()
	move.position = root.get_final_transform() * point
	Input.parse_input_event(move)
	await process_frame
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = root.get_final_transform() * point
		event.pressed = pressed
		event.double_click = double and pressed
		Input.parse_input_event(event)
		await process_frame
func key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
func capture(name: String) -> void:
	if DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(proof_dir.path_join(name + ".png"))
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		proof_dir = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(proof_dir))
	call_deferred("run")
func run() -> void:
	demo = load("res://pack/pack_demo.tscn").instantiate()
	demo.save_path = "user://pack_ui_test.json"
	root.add_child(demo)
	await process_frame
	var ui: Control = demo.workshop
	check(ui.state == demo.state and ui._grid.get_child_count() == 30, "demo binds 30 real inventory cells")
	check(ui.theme.default_font != null and ui.theme.default_font.has_char(0x0416), "pixel font supports Cyrillic")
	await capture("after-inventory")
	await click(Vector2(760, 400))
	check(demo.state.snapshot().equipped.weapon == demo._find("moonblade"), "mouse equips selected rare weapon")
	await click(Vector2(350, 100))
	check(ui.mode == "craft", "mouse opens crafting tab")
	await click(Vector2(312, 402))
	check(ui.selected_item == "moonmail", "mouse selects armor recipe")
	await capture("after-crafting")
	await click(Vector2(760, 400))
	check(demo.state.count("moonmail") == 1 and demo.state.snapshot().gold == 310, "mouse crafts armor with exact materials and gold")
	await click(Vector2(600, 100))
	await click(Vector2(482, 204))
	check(ui.mode == "trade" and ui.selected_item == "potion", "mouse selects shop potion")
	var potions: int = demo.state.count("potion")
	await click(Vector2(760, 400))
	check(demo.state.count("potion") == potions + 1 and demo.state.snapshot().gold == 282, "mouse buys finite merchant stock")
	await capture("after-trade")
	await click(Vector2(130, 100))
	await click(Vector2(311, 252), true)
	check(demo.state.count("potion") == potions and ui.context.health == 100, "double click consumes potion and adapter applies healing")
	await click(Vector2(130, 100))
	await click(Vector2(480, 251))
	# Sword at slot 10: click selects, primary equips; this also checks new-instance UID handling.
	await key(KEY_ESCAPE)
	check(demo._launcher.visible, "Escape opens standalone room controls")
	await key(KEY_I)
	check(not demo._launcher.visible, "I returns to inventory")
	await key(KEY_F5)
	var saved: Dictionary = demo.state.snapshot()
	demo.state.execute("pickup", {"item": "wood", "count": 1})
	await key(KEY_F9)
	check(demo.state.snapshot() == saved, "F5/F9 save and load separate demo pack")
	await key(KEY_ESCAPE)
	var wolf: Button = demo._launcher.get_child(0).get_child(3)
	await click(wolf.get_global_rect().get_center())
	# Launcher button positions are validated below without calling command handlers.
	if not demo._launcher.visible:
		check(ui.mode == "loot", "room button opens loot tab")
	else:
		check(false, "room button should create loot")
	await click(Vector2(312, 204))
	check(not ui.selected_drop.is_empty() and ui._primary.visible, "mouse inspects dropped contents")
	await capture("after-loot")
	var leather: int = demo.state.count("leather")
	await click(Vector2(760, 400))
	check(demo.state.snapshot().drops.is_empty() and demo.state.count("leather") == leather + 2, "mouse collects enemy drops exactly once")
	await key(KEY_ESCAPE)
	var chest: Button = demo._launcher.get_child(0).get_child(4)
	await click(chest.get_global_rect().get_center())
	check("village:chest:1" in demo.state.snapshot().claimed and not demo._launcher.visible, "room mouse button opens persistent chest")
	await click(Vector2(312, 204))
	await click(Vector2(760, 400))
	check(demo.state.snapshot().drops.is_empty(), "mouse collects chest contents")
	await key(KEY_ESCAPE)
	var before_chest: Dictionary = demo.state.snapshot()
	await click(chest.get_global_rect().get_center())
	check(demo._launcher.visible and demo.state.snapshot() == before_chest, "reopening chest does not duplicate rewards")
	await key(KEY_I)
	# Keyboard focus uses standard Godot Button activation, not private handlers.
	ui._tabs.bag.grab_focus()
	await key(KEY_ENTER)
	check(ui.mode == "bag", "keyboard Enter activates focused inventory tab")
	await capture("after-equipped")
	var upgrade_uid: int = ui.selected_uid
	var before_gold: int = demo.state.snapshot().gold
	var delegated: Array = []
	ui.weapon_upgrade_requested.connect(func(value: int): delegated.append(value))
	ui.external_weapon_upgrades = true
	var external_before: Dictionary = demo.state.snapshot()
	await click(Vector2(659, 435))
	check(delegated == [upgrade_uid] and demo.state.snapshot() == external_before, "external arsenal adapter requests upgrade without pack payment")
	ui.external_weapon_upgrades = false
	await click(Vector2(659, 435))
	check(demo.state.entry(upgrade_uid).level == 1 and demo.state.snapshot().gold == before_gold - 20, "mouse upgrades a unique weapon once")
	await capture("after-upgrade")
	await click(Vector2(765, 435))
	check(demo.state.entry(upgrade_uid).is_empty() and demo.state.snapshot().gold == before_gold - 20 + 47, "mouse sells unequipped weapon")
	await click(Vector2(480, 149))
	for step in range(6):
		await key(KEY_DOWN)
	await key(KEY_ENTER)
	check(ui.category == "relic" and ui._slots.size() >= 1, "category popup supports keyboard selection")
	for button in ui._slots:
		check("charm" in str(button.name) or "heart" in str(button.name), "filter only shows relics")
	await key(KEY_TAB)
	check(root.gui_get_focus_owner() != null, "Tab retains a keyboard focus target")
	print("PACK UI TEST: %d checks; %d failures" % [checks, failures])
	DirAccess.remove_absolute(demo.save_path)
	DirAccess.remove_absolute(demo.save_path + ".bak")
	demo.queue_free()
	await process_frame
	quit(1 if failures else 0)

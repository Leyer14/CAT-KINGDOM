extends Node
## Desktop-only HUD. Gameplay remains owned by main, arsenal and pack.
## The center is deliberately empty; details require an explicit journal/pause action.
const Status = preload("res://scripts/arsenal_status.gd")
const Map = preload("res://scripts/minimap.gd")
const INK = Color("#f0e5c8")
const MUTED = Color("#b8cbc3")
const GOLD = Color("#e8cc8d")
var game: Node
var layer: CanvasLayer
var journal: PanelContainer
var journal_text: Label
var objective: Label
var region: Label
var shade: ColorRect
var pause_button: Button
var journal_button: Button
var resume_button: Button
var journal_close: Button
var reward_button: Button
var last_focus: Control
var dock: HBoxContainer
var objective_card: PanelContainer

func build(owner_game: Node, owner_layer: CanvasLayer) -> void:
	game = owner_game
	layer = owner_layer
	process_mode = Node.PROCESS_MODE_ALWAYS
	var status := Status.new()
	status.name = "ArsenalStatus"
	status.game = game
	layer.add_child(status)
	var map := Map.new()
	map.name = "MiniMap"
	layer.add_child(map)
	# Kept as off-screen data labels for the campaign's existing update contract.
	game.overworld_panel = panel(layer, Vector2.ZERO, Vector2.ZERO)
	game.overworld_panel.hide()
	for property in ["hp_label", "stamina_label", "resource_label", "quest_label", "clock_label"]:
		var legacy := Label.new()
		legacy.hide()
		game.overworld_panel.add_child(legacy)
		game.set(property, legacy)
	game.ruins_panel = panel(layer, Vector2.ZERO, Vector2.ZERO)
	game.ruins_panel.hide()
	for property in ["ruins_title", "ruins_status", "ruins_objective"]:
		var legacy := Label.new()
		legacy.hide()
		game.ruins_panel.add_child(legacy)
		game.set(property, legacy)
	var card := panel(layer, Vector2(14, 423), Vector2(292, 65))
	objective_card = card
	card.name = "Objective"
	var stack := column(card, 3)
	region = text(stack, "", 11, GOLD)
	objective = text(stack, "", 13, INK)
	objective.custom_minimum_size.x = 272
	objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ignore_mouse(card)
	dock = HBoxContainer.new()
	dock.name = "DesktopActions"
	dock.position = Vector2(14, 498)
	dock.add_theme_constant_override("separation", 6)
	layer.add_child(dock)
	button(dock, "Рюкзак  I", "Открыть рюкзак и снаряжение [I]", func(): game.pack_gameplay.open(), "OpenInventory")
	journal_button = button(dock, "Задания  J", "Цели, прогресс и награды [J]", toggle_journal, "OpenJournal")
	pause_button = button(dock, "Пауза  Esc", "Пауза, сохранение, звук и помощь [Esc]", game._toggle_pause, "OpenPause")
	game.boss_status = text(layer, "", 14, Color("#ffe0a4"))
	game.boss_status.name = "GuardianStatus"
	game.boss_status.position = Vector2(324, 440)
	game.boss_status.size = Vector2(382, 24)
	game.boss_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game.boss_status.add_theme_color_override("font_shadow_color", Color("#10232c"))
	game.boss_status.add_theme_constant_override("outline_size", 5)
	game.boss_status.add_theme_color_override("font_outline_color", Color("#10232c"))
	game.boss_health = ProgressBar.new()
	game.boss_health.name = "GuardianHealth"
	game.boss_health.position = Vector2(334, 466)
	game.boss_health.size = Vector2(362, 8)
	game.boss_health.show_percentage = false
	var back := StyleBoxFlat.new()
	back.bg_color = Color("#142a30")
	game.boss_health.add_theme_stylebox_override("background", back)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#dc786d")
	game.boss_health.add_theme_stylebox_override("fill", fill)
	layer.add_child(game.boss_health)
	# Resize after theme minimums update; assigning before show_percentage=false
	# otherwise leaves the default 28px-tall progress widget in the combat area.
	game.boss_health.set_deferred("size", Vector2(362, 6))
	game.interaction_hint = text(layer, "", 13, INK)
	game.interaction_hint.position = Vector2(320, 495)
	game.interaction_hint.size = Vector2(626, 30)
	game.interaction_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game.interaction_hint.add_theme_constant_override("outline_size", 4)
	game.interaction_hint.add_theme_color_override("font_outline_color", Color("#10232c"))
	game.toast_label = text(layer, "", 14, Color("#ffe5ad"))
	game.toast_label.position = Vector2(290, 22)
	game.toast_label.size = Vector2(490, 70)
	game.toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	game.toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game.toast_label.add_theme_constant_override("outline_size", 5)
	game.toast_label.add_theme_color_override("font_outline_color", Color("#10232c"))
	ignore_mouse(game.boss_status)
	ignore_mouse(game.boss_health)
	ignore_mouse(game.interaction_hint)
	ignore_mouse(game.toast_label)
	shade = ColorRect.new()
	shade.name = "MenuBackdrop"
	shade.color = Color("#07151bd9")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(shade)
	shade.hide()
	build_pause()
	build_journal()
	get_viewport().size_changed.connect(layout)
	call_deferred("layout")
	refresh_context()

func layout() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	objective_card.position = Vector2(14, viewport_size.y - 117)
	dock.position = Vector2(14, viewport_size.y - 42)
	game.boss_status.position = Vector2(viewport_size.x * 0.5 - 156, viewport_size.y - 100)
	game.boss_health.position = Vector2(viewport_size.x * 0.5 - 146, viewport_size.y - 74)
	game.interaction_hint.position = Vector2(320, viewport_size.y - 45)
	game.interaction_hint.size.x = maxf(200, viewport_size.x - 334)
	game.toast_label.size.x = maxf(200, viewport_size.x - 470)
	game.pause_panel.position = (viewport_size - game.pause_panel.size) * 0.5
	journal.position = (viewport_size - journal.size) * 0.5

func panel(parent: Node, at: Vector2, minimum: Vector2) -> PanelContainer:
	var result := PanelContainer.new()
	result.position = at
	result.custom_minimum_size = minimum
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#142a30f2")
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	result.add_theme_stylebox_override("panel", style)
	parent.add_child(result)
	return result

func column(parent: Node, gap: int = 8) -> VBoxContainer:
	var result := VBoxContainer.new()
	result.add_theme_constant_override("separation", gap)
	parent.add_child(result)
	return result

func text(parent: Node, value: String, font_size: int, color: Color = INK) -> Label:
	var result := Label.new()
	result.text = value
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(result)
	return result

func button(parent: Node, value: String, hint: String, action: Callable, node_name: String = "") -> Button:
	var result := Button.new()
	if not node_name.is_empty():
		result.name = node_name
	result.text = value
	result.tooltip_text = hint
	result.custom_minimum_size = Vector2(88, 30)
	result.add_theme_font_size_override("font_size", 12)
	result.add_theme_color_override("font_color", INK)
	result.add_theme_color_override("font_hover_color", Color("#fff4d4"))
	result.add_theme_color_override("font_focus_color", Color("#fff4d4"))
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#243f43") if state == "normal" else Color("#3b5b58")
		if state == "disabled":
			style.bg_color = Color("#1a3037")
		if state == "focus":
			style.bg_color = Color.TRANSPARENT
			style.border_color = GOLD
			style.set_border_width_all(2)
		style.content_margin_left = 10
		style.content_margin_right = 10
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		result.add_theme_stylebox_override(state, style)
	result.pressed.connect(action)
	parent.add_child(result)
	return result

func build_pause() -> void:
	game.pause_panel = panel(layer, Vector2(260, 62), Vector2(440, 416))
	game.pause_panel.name = "PauseMenu"
	var stack := column(game.pause_panel, 8)
	text(stack, "Пауза", 24, GOLD)
	text(stack, "CAT KINGDOM  /  Дневник путешествия", 12, MUTED)
	resume_button = button(stack, "Продолжить  ·  Esc", "Вернуться в игру", game._toggle_pause, "Resume")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	stack.add_child(row)
	button(row, "Сохранить игру", "Сохранить и вернуться в игру [F5]", game._save_from_pause, "Save")
	game.sound_button = button(row, "ЗВУК: ВКЛ", "Включить или выключить музыку и звуки", game._toggle_sound, "Sound")
	var quick := HBoxContainer.new()
	quick.add_theme_constant_override("separation", 8)
	stack.add_child(quick)
	button(quick, "Ягода  ·  R", "Съесть ягоду и восстановить 25 здоровья", game.eat_berry, "EatBerry")
	button(quick, "Костёр  ·  B", "Построить костёр из дерева и камня", game.build_campfire, "Campfire")
	button(quick, "Оружие  ·  U", "Улучшить активное оружие", game.upgrade_weapon.bind(true), "Upgrade")
	var help := text(stack, "WASD / стрелки — движение\nЛКМ / F — удар · ПКМ / E — взаимодействие\nSpace — рывок · 1–4 — оружие\nI — рюкзак · G — добыча · J — задания\nC — облик · H — ферма\nR — ягода · B — костёр · U — улучшение\nF5 — сохранить · F9 — загрузить", 13, MUTED)
	help.add_theme_constant_override("line_spacing", 3)
	var credits := AcceptDialog.new()
	credits.title = "Авторы и лицензии"
	credits.dialog_text = "CAT KINGDOM — оригинальный проект.\n\nПрежний кот: skristi, Gray Cat Asset Pack, CC BY 4.0.\nhttps://opengameart.org/content/gray-cat-asset-pack\nТайлы и звуки: Kenney, CC0 1.0 · https://kenney.nl\nГерой, Марс, ферма, святилище, окружение, враги, предметы и UI: CAT KINGDOM.\nTiny5: Stefan Schmidt, SIL Open Font License.\nПолный список: assets/ASSET_SOURCES.md и ASSET_NOTICES.txt."
	layer.add_child(credits)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	stack.add_child(footer)
	button(footer, "Авторы и лицензии", "Происхождение ресурсов и лицензии", func(): credits.popup_centered(Vector2i(620, 290)), "Credits")
	button(footer, "Выйти из игры", "Сохранить прогресс и выйти", game._exit_game, "ExitGame")
	game.pause_panel.hide()

func build_journal() -> void:
	journal = panel(layer, Vector2(230, 82), Vector2(500, 370))
	journal.name = "QuestJournal"
	var stack := column(journal, 12)
	text(stack, "Задания", 24, GOLD)
	text(stack, "Все цели и награды — здесь. Игра на паузе.", 13, MUTED)
	journal_text = text(stack, "", 15)
	journal_text.custom_minimum_size = Vector2(480, 205)
	journal_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	journal_text.add_theme_constant_override("line_spacing", 5)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	stack.add_child(row)
	reward_button = button(row, "Забрать награды", "Получить все выполненные награды заданий", func(): game._claim_quests(); refresh_context(), "ClaimRewards")
	journal_close = button(row, "Вернуться  ·  J / Esc", "Закрыть журнал и продолжить игру", toggle_journal, "CloseJournal")
	journal.hide()

func toggle_journal() -> void:
	if not journal.visible and get_tree().paused:
		return
	var opening := not journal.visible
	if opening:
		last_focus = get_viewport().gui_get_focus_owner()
	journal.visible = opening
	get_tree().paused = opening
	game.music.set_paused(opening)
	game.sfx_player.stream_paused = opening
	game.impact_player.stream_paused = opening
	shade.visible = opening
	set_dock_focus(not opening)
	refresh_context()
	if opening:
		journal_close.grab_focus()
	elif is_instance_valid(last_focus):
		last_focus.grab_focus()
	else:
		journal_close.release_focus()

func pause_changed(opening: bool) -> void:
	shade.visible = opening
	set_dock_focus(not opening)
	if opening:
		last_focus = get_viewport().gui_get_focus_owner()
		resume_button.grab_focus()
	elif is_instance_valid(last_focus):
		last_focus.grab_focus()
	else:
		resume_button.release_focus()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_J and (journal.visible or not get_tree().paused):
		toggle_journal()
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_ESCAPE and journal.visible:
		toggle_journal()
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_ESCAPE and game.pause_panel.visible:
		game._toggle_pause()
		get_viewport().set_input_as_handled()

func set_dock_focus(enabled: bool) -> void:
	for child in dock.get_children():
		child.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE

func _process(_delta: float) -> void:
	refresh_context()

func refresh_context() -> void:
	if game == null or not is_instance_valid(game.player) or objective == null:
		return
	var dungeon: KingdomRuins = game.world.ruins
	var shrine: KingdomBogShrine = game.world.bog
	var in_bog: bool = game.player.in_dungeon and shrine.active
	var in_ruins: bool = game.player.in_dungeon and not in_bog
	var place: String = game.current_biome.title if game.current_biome != null else ("Деревня" if game.world.is_village_safe(game.player.position) else "Дикий лес")
	var hour := int(game.game_minutes) / 60
	var minute := int(game.game_minutes) % 60
	if in_bog:
		place = "Святилище / " + shrine.TITLES[shrine.current_room]
	elif in_ruins:
		place = "Руины / " + dungeon.TITLES[dungeon.current_room]
	region.text = "%s  ·  %02d:%02d" % [place, hour, minute]
	var story: String = game.campaign_objective()
	objective.text = shrine.objective() if in_bog else (dungeon.objective() if in_ruins else story)
	# A panel may have grown while fallback font metrics were warming up.
	# Refit it to the actual one/two-line objective rather than retaining that height.
	objective_card.reset_size()
	var ready: bool = (not game.hunt_claimed and game.kills >= 5) or (not game.gather_claimed and game.wood_gathered_total >= 10) or (not game.rare_quest_claimed and game.crystals_gathered_total >= 3 and game.herbs_gathered_total >= 5)
	journal_button.text = "Награда!  J" if ready else "Задания  J"
	reward_button.disabled = not ready
	var hunt := "получено" if game.hunt_claimed else "%d / 5" % mini(game.kills, 5)
	var wood := "получено" if game.gather_claimed else "%d / 10" % mini(game.wood_gathered_total, 10)
	var rare := "получено" if game.rare_quest_claimed else "%d / 3 кристалла · %d / 5 трав" % [mini(game.crystals_gathered_total, 3), mini(game.herbs_gathered_total, 5)]
	journal_text.text = "%s\n\nОхота: %s\nДревесина: %s\nРедкие находки: %s\n\nЗапасы: дерево %d · камень %d · ягоды %d" % [story, hunt, wood, rare, game.wood, game.stone, game.berries]
	game.overworld_panel.hide()
	game.ruins_panel.hide()
	# Refresh from stable object state, not a hint cached before F9/claim/exit.
	# HUD still runs while the campaign process loop is paused or frozen.
	if in_bog:
		var nearby := shrine.nearest(game.player.position)
		shrine.hint = "[E] " + str(nearby.label) if not nearby.is_empty() else "WASD движение · F / ЛКМ удар · Space рывок · R ягода"
	elif in_ruins:
		var nearby := dungeon.nearest(game.player.position)
		dungeon.hint = "[E] " + str(nearby.label) if not nearby.is_empty() else "WASD движение · F / ЛКМ удар · Space рывок · R ягода"
	game.interaction_hint.visible = in_ruins or in_bog
	game.interaction_hint.text = shrine.hint if in_bog else (dungeon.hint if in_ruins else "")
	game.ruins_title.text = "СВЯТИЛИЩЕ ТРЯСИНЫ / " + shrine.TITLES[shrine.current_room].to_upper() if in_bog else ("ДРЕВНИЕ РУИНЫ / " + dungeon.TITLES[dungeon.current_room].to_upper() if in_ruins else "")
	game.ruins_status.text = "Затворы %d/2 · Ягоды %d [R]" % [shrine.valves.size(), game.berries] if in_bog else ("Ключи %d · Ягоды %d [R]" % [dungeon.keys.size(), game.berries] if in_ruins else "")
	game.ruins_objective.text = objective.text if in_ruins or in_bog else ""
	var guardian: Dictionary = {}
	if in_bog:
		if shrine.current_room == 2:
			guardian = shrine.guardian()
			if not guardian.get("alive", false):
				guardian = {}
	else:
		for enemy in game.world.enemies:
			if enemy.kind == "boss" and enemy.alive and not enemy.get("bog", false):
				var nearby: bool = game.player.position.distance_to(enemy.position) < 400
				var same_room: bool = enemy.get("ruins", false) and in_ruins and enemy.get("room", -1) == dungeon.current_room
				if same_room or (not in_ruins and not enemy.get("ruins", false) and nearby):
					guardian = enemy
					break
	game.boss_status.visible = not guardian.is_empty()
	game.boss_health.visible = not guardian.is_empty()
	game.boss_health.modulate = Color.WHITE
	game.boss_status.add_theme_font_size_override("font_size", 12 if in_bog else 14)
	# Two shrine cue lines remain above the same thin health strip and never
	# overlap the bottom interaction hint.
	game.boss_status.position.y = get_viewport().get_visible_rect().size.y - (112 if in_bog else 100)
	if not guardian.is_empty():
		game.boss_health.max_value = guardian.max_hp
		game.boss_health.value = guardian.hp
		if in_bog:
			game.boss_status.text = "СТРАЖ ТРЯСИНЫ · ФАЗА %d · %d/%d\n%s" % [shrine.phase, guardian.hp, guardian.max_hp, shrine.boss_caption()]
		else:
			game.boss_status.text = "ЛЕСНОЙ СТРАЖ  ·  %d / %d" % [guardian.hp, guardian.max_hp]
			if guardian.get("mode", "") == "slam":
				game.boss_status.text = "УДАР ПО КРУГУ · РЫВОК [SPACE]"
				game.boss_health.modulate = Color("#ffe0a4")

func ignore_mouse(node: Node) -> void:
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		ignore_mouse(child)

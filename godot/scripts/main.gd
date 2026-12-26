extends Node2D
const PackState = preload("res://pack/pack_state.gd")
var pack = PackState.new()
var pack_gameplay: Node2D
var farm: Node2D
var village: Node2D
var appearance_menu: Control
var title_screen
var settings_menu
var settings_layer: CanvasLayer
const WorldScript = preload("res://scripts/world.gd")
const PlayerScript = preload("res://scripts/player.gd")
const ControlsScript = preload("res://scripts/virtual_controls.gd")
const MiniMapScript = preload("res://scripts/minimap.gd")
var save_path := "user://cat_kingdom.save"
var player: KingdomPlayer
var world: KingdomWorld
var trader: AnimatedSprite2D
var sfx_player: AudioStreamPlayer
var impact_player: AudioStreamPlayer
var music: KingdomMusic
var boss_status: Label
var boss_health: ProgressBar
var footstep_timer := 0.0
var hp_label: Label
var stamina_label: Label
var resource_label: Label
var quest_label: Label
var quest_card: PanelContainer
var quest_toggle: Button
var clock_label: Label
var toast_label: Label
var pause_panel: PanelContainer
var virtual_controls: Control
var sound_button: Button
var sound_enabled := true
var wood: int = 0:
	get:
		return pack.count("wood")
	set(value):
		_set_campaign_count("wood", value)
var wood_gathered_total := 0
var stone: int = 0:
	get:
		return pack.count("stone")
	set(value):
		_set_campaign_count("stone", value)
var stone_gathered_total := 0
var berries: int = 0:
	get:
		return pack.count("berry")
	set(value):
		_set_campaign_count("berry", value)
var coins: int = 0:
	get:
		return int(pack.snapshot().gold)
	set(value):
		pack.execute("set_gold", {"count": value})
var kills := 0
var arsenal := preload("res://scripts/arsenal.gd").new()
var combat: KingdomCombat
var _restoring_progression := false
var xp: int = 0:
	set(value):
		var old_level := arsenal.level()
		xp = maxi(0, value)
		arsenal.total_xp = xp
		if is_instance_valid(player):
			_sync_progression(not _restoring_progression)
			if not _restoring_progression and arsenal.level() > old_level and is_instance_valid(toast_label):
				_show_toast("Новый уровень %d! Здоровье, сила и защита выросли" % arsenal.level())
var weapon_level: int = 1:
	get:
		return int(arsenal.ranks[arsenal.active_id])
	set(value):
		arsenal.ranks[arsenal.active_id] = clampi(value, 1, arsenal.MAX_RANK)
		if is_instance_valid(player):
			_sync_progression(false)
var hunt_claimed := false
var gather_claimed := false
var crystals_gathered_total := 0
var herbs_gathered_total := 0
var rare_quest_claimed := false
var story_stage := 0
var boss_defeated := false
var game_day := 1
var game_minutes := 480.0
var toast_time := 0.0
var enemy_hit_cooldown := 0.0
var current_biome: KingdomBiome
var overworld_panel: PanelContainer
var ruins_panel: PanelContainer
var ruins_title: Label
var ruins_status: Label
var ruins_objective: Label
var interaction_hint: Label
var _exiting := false
func _ready() -> void:
	get_tree().auto_accept_quit = false
	add_to_group("game_root")
	world = WorldScript.new()
	world.name = "World"
	add_child(world)
	player = PlayerScript.new()
	player.name = "Player"
	player.add_to_group("player")
	player.position = world.get_spawn_point()
	player.health_changed.connect(_update_hud)
	player.stamina_changed.connect(_update_hud)
	player.attacked.connect(_on_attack)
	player.gather_requested.connect(_on_gather_requested)
	add_child(player)
	combat = preload("res://scripts/combat.gd").new()
	combat.name = "Combat"
	combat.game = self
	add_child(combat)
	var arsenal_visuals := preload("res://scripts/arsenal_visuals.gd").new()
	arsenal_visuals.name = "ArsenalVisuals"
	arsenal_visuals.game = self
	add_child(arsenal_visuals)
	_sync_progression(false)
	_create_trader()
	_setup_audio()
	_build_hud()
	pack_gameplay = preload("res://pack/pack_gameplay.gd").new()
	pack_gameplay.game = self
	add_child(pack_gameplay)
	farm = preload("res://farm/farm_gameplay.gd").new()
	farm.game = self
	add_child(farm)
	appearance_menu = preload("res://hero/appearance_menu.gd").new()
	appearance_menu.game = self
	get_node("HUD").add_child(appearance_menu)
	village = preload("res://villagers/village_life.gd").new()
	village.game = self
	add_child(village)
	if DisplayServer.get_name() == "headless":
		_load_game()
		_update_music()
		_update_hud()
	else:
		_update_music()
		_update_hud()
		_create_settings_menu()
		_show_title_screen()
func _create_settings_menu() -> void:
	settings_layer = CanvasLayer.new()
	settings_layer.name = "SettingsLayer"
	settings_layer.layer = 40
	settings_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(settings_layer)
	settings_menu = preload("res://scripts/settings_menu.gd").new()
	settings_menu.name = "SettingsMenu"
	settings_layer.add_child(settings_menu)

func _show_title_screen() -> void:
	title_screen = preload("res://scripts/title_screen.gd").new()
	title_screen.name = "TitleScreen"
	title_screen.game = self
	add_child(title_screen)
	get_tree().paused = true

func _continue_game() -> void:
	if title_screen == null:
		return
	_load_game()
	_update_hud()
	title_screen.queue_free()
	title_screen = null
	get_tree().paused = false
	_show_toast("С возвращением в королевство!")

func _start_new_game() -> void:
	get_tree().paused = false
	for suffix in ["", ".bak", ".tmp"]:
		var path := ProjectSettings.globalize_path(save_path + suffix)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	get_tree().reload_current_scene()

func _open_settings() -> void:
	if settings_menu != null and is_instance_valid(settings_menu):
		settings_menu.open_menu()

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var panel := PanelContainer.new()
	overworld_panel = panel
	panel.position = Vector2(12, 12)
	panel.custom_minimum_size = Vector2(224, 88)
	panel.add_theme_stylebox_override("panel", _panel_style())
	layer.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 2)
	panel.add_child(stack)
	var heading := Label.new()
	heading.text = "CAT KINGDOM  ·  WILDWOOD"
	heading.add_theme_font_size_override("font_size", 11)
	heading.add_theme_color_override("font_color", Color("#f3d69a"))
	stack.add_child(heading)
	clock_label = Label.new()
	clock_label.add_theme_font_size_override("font_size", 11)
	stack.add_child(clock_label)
	hp_label = Label.new()
	hp_label.add_theme_font_size_override("font_size", 12)
	hp_label.add_theme_color_override("font_color", Color("#f0a08c"))
	stack.add_child(hp_label)
	stamina_label = Label.new()
	stamina_label.add_theme_font_size_override("font_size", 12)
	stamina_label.add_theme_color_override("font_color", Color("#e8d18c"))
	stack.add_child(stamina_label)

	var resources_panel := PanelContainer.new()
	resources_panel.position = Vector2(250, 12)
	resources_panel.custom_minimum_size = Vector2(330, 34)
	resources_panel.add_theme_stylebox_override("panel", _panel_style())
	layer.add_child(resources_panel)
	resource_label = Label.new()
	resource_label.add_theme_font_size_override("font_size", 12)
	resource_label.add_theme_color_override("font_color", Color("#d6e2c7"))
	resource_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resources_panel.add_child(resource_label)

	quest_card = PanelContainer.new()
	quest_card.name = "QuestCard"
	quest_card.anchor_top = 1.0
	quest_card.anchor_bottom = 1.0
	quest_card.offset_left = 12
	quest_card.offset_right = 322
	quest_card.offset_top = -112
	quest_card.offset_bottom = -48
	quest_card.visible = false
	quest_card.add_theme_stylebox_override("panel", _panel_style())
	layer.add_child(quest_card)
	quest_label = Label.new()
	quest_label.add_theme_font_size_override("font_size", 11)
	quest_label.add_theme_color_override("font_color", Color("#e6d9ac"))
	quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_card.add_child(quest_label)

	quest_toggle = Button.new()
	quest_toggle.text = "ЗАДАНИЯ  ▾"
	quest_toggle.anchor_top = 1.0
	quest_toggle.anchor_bottom = 1.0
	quest_toggle.offset_left = 12
	quest_toggle.offset_right = 116
	quest_toggle.offset_top = -42
	quest_toggle.offset_bottom = -10
	quest_toggle.add_theme_font_size_override("font_size", 10)
	quest_toggle.add_theme_stylebox_override("normal", _button_style(Color("#405b43")))
	quest_toggle.pressed.connect(_toggle_quest_card)
	layer.add_child(quest_toggle)

	var quick_panel := PanelContainer.new()
	quick_panel.anchor_left = 1.0
	quick_panel.anchor_right = 1.0
	quick_panel.anchor_top = 1.0
	quick_panel.anchor_bottom = 1.0
	quick_panel.offset_left = -378
	quick_panel.offset_right = -12
	quick_panel.offset_top = -52
	quick_panel.offset_bottom = -10
	quick_panel.add_theme_stylebox_override("panel", _panel_style())
	layer.add_child(quick_panel)
	var quick_bar := HBoxContainer.new()
	quick_bar.add_theme_constant_override("separation", 6)
	quick_panel.add_child(quick_bar)
	var bag_button := Button.new()
	bag_button.text = "РЮКЗАК  [I]"
	bag_button.custom_minimum_size = Vector2(108, 30)
	bag_button.add_theme_font_size_override("font_size", 10)
	bag_button.pressed.connect(_open_inventory)
	quick_bar.add_child(bag_button)
	var eat_button := Button.new()
	eat_button.text = "ЯГОДА  [R]"
	eat_button.custom_minimum_size = Vector2(100, 30)
	eat_button.add_theme_font_size_override("font_size", 10)
	eat_button.add_theme_stylebox_override("normal", _button_style(Color("#527448")))
	eat_button.pressed.connect(eat_berry)
	quick_bar.add_child(eat_button)
	var pause_button := Button.new()
	pause_button.text = "ПАУЗА  [Esc]"
	pause_button.custom_minimum_size = Vector2(112, 30)
	pause_button.add_theme_font_size_override("font_size", 10)
	pause_button.add_theme_stylebox_override("normal", _button_style(Color("#6b5147")))
	pause_button.pressed.connect(_toggle_pause)
	quick_bar.add_child(pause_button)

	toast_label = Label.new()
	toast_label.position = Vector2(250, 120)
	toast_label.size = Vector2(460, 54)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.add_theme_font_size_override("font_size", 16)
	toast_label.add_theme_color_override("font_color", Color("#fff0b8"))
	toast_label.add_theme_color_override("font_shadow_color", Color("#10221b"))
	toast_label.add_theme_constant_override("shadow_outline_size", 3)
	layer.add_child(toast_label)
	var mini_map := MiniMapScript.new()
	mini_map.name = "MiniMap"
	layer.add_child(mini_map)
	_build_pause_menu(layer)
	_build_ruins_hud(layer)
	var arsenal_status := preload("res://scripts/arsenal_status.gd").new()
	arsenal_status.name = "ArsenalStatus"
	arsenal_status.game = self
	layer.add_child(arsenal_status)
func _toggle_quest_card() -> void:
	if quest_card == null or quest_toggle == null:
		return
	quest_card.visible = not quest_card.visible
	quest_toggle.text = "ЗАДАНИЯ  ▴" if quest_card.visible else "ЗАДАНИЯ  ▾"

func _open_inventory() -> void:
	if pack_gameplay != null:
		pack_gameplay.open()

func _build_ruins_hud(layer: CanvasLayer) -> void:
	ruins_panel = PanelContainer.new()
	ruins_panel.position = Vector2(14, 14)
	ruins_panel.custom_minimum_size = Vector2(718, 96)
	var style := _panel_style()
	style.bg_color = Color("#15232eea")
	style.border_color = Color("#a99674")
	ruins_panel.add_theme_stylebox_override("panel", style)
	layer.add_child(ruins_panel)
	var stack := VBoxContainer.new()
	ruins_panel.add_child(stack)
	ruins_title = Label.new()
	ruins_title.add_theme_font_size_override("font_size", 19)
	ruins_title.add_theme_color_override("font_color", Color("#efddb5"))
	stack.add_child(ruins_title)
	ruins_status = Label.new()
	ruins_status.add_theme_font_size_override("font_size", 13)
	ruins_status.add_theme_color_override("font_color", Color("#a8d5cd"))
	stack.add_child(ruins_status)
	ruins_objective = Label.new()
	ruins_objective.add_theme_font_size_override("font_size", 12)
	stack.add_child(ruins_objective)
	boss_status = Label.new()
	boss_status.name = "GuardianStatus"
	boss_status.position = Vector2(260, 441)
	boss_status.size = Vector2(440, 26)
	boss_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_status.add_theme_font_size_override("font_size", 15)
	boss_status.add_theme_color_override("font_color", Color("#ffe2ac"))
	boss_status.add_theme_color_override("font_shadow_color", Color("#101a25"))
	boss_status.add_theme_constant_override("shadow_outline_size", 4)
	layer.add_child(boss_status)
	boss_health = ProgressBar.new()
	boss_health.name = "GuardianHealth"
	boss_health.position = Vector2(300, 470)
	boss_health.size = Vector2(360, 10)
	boss_health.show_percentage = false
	var health_back := StyleBoxFlat.new()
	health_back.bg_color = Color("#202a35")
	health_back.border_color = Color("#d8b988")
	health_back.set_border_width_all(1)
	boss_health.add_theme_stylebox_override("background", health_back)
	var health_fill := StyleBoxFlat.new()
	health_fill.bg_color = Color("#d67b60")
	boss_health.add_theme_stylebox_override("fill", health_fill)
	layer.add_child(boss_health)
	interaction_hint = Label.new()
	interaction_hint.position = Vector2(150, 494)
	interaction_hint.size = Vector2(660, 34)
	interaction_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	interaction_hint.add_theme_font_size_override("font_size", 15)
	interaction_hint.add_theme_color_override("font_color", Color("#f5e7bd"))
	interaction_hint.add_theme_color_override("font_shadow_color", Color("#101f2b"))
	interaction_hint.add_theme_constant_override("shadow_offset_x", 2)
	interaction_hint.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(interaction_hint)
	toast_label.position = Vector2(130, 122)
	toast_label.size = Vector2(700, 66)
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 17)
func _setup_audio() -> void:
	music = preload("res://scripts/music.gd").new()
	music.name = "MusicDirector"
	add_child(music)
	sfx_player = AudioStreamPlayer.new()
	sfx_player.volume_db = -9.0
	add_child(sfx_player)
	impact_player = AudioStreamPlayer.new()
	impact_player.volume_db = -7.0
	add_child(impact_player)
func _play_sfx(file_name: String, impact: bool = false) -> void:
	if not sound_enabled:
		return
	var stream := load("res://assets/audio/kenney/" + file_name) as AudioStream
	if stream == null:
		return
	var channel := impact_player if impact else sfx_player
	channel.stream = stream
	channel.play()
func _update_footsteps(delta: float) -> void:
	if player.velocity.length() < 12.0:
		footstep_timer = 0.0
		return
	footstep_timer -= delta
	if footstep_timer <= 0.0:
		footstep_timer = 0.34
		if not sfx_player.playing:
			_play_sfx("footstep_grass_00%d.ogg" % randi_range(0, 1))
func _create_trader() -> void:
	trader = AnimatedSprite2D.new()
	trader.name = "TraderMars"
	trader.sprite_frames = SpriteFrames.new()
	trader.sprite_frames.add_animation("idle")
	trader.sprite_frames.set_animation_speed("idle", 2.0)
	for i in range(4):
		var frame := AtlasTexture.new()
		frame.atlas = preload("res://hero/mars.png")
		frame.region = Rect2(i * 48, 0, 48, 64)
		trader.sprite_frames.add_frame("idle", frame)
	trader.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	trader.offset = Vector2(0, -15)
	trader.position = Vector2(920, 900)
	trader.scale = Vector2.ONE
	trader.z_index = 1
	if trader.sprite_frames != null:
		trader.play("idle")
	add_child(trader)
	var name_tag := Label.new()
	name_tag.text = "МАРС · ТОРГОВЕЦ\nI · ЛАВКА И КУЗНЯ"
	name_tag.position = trader.position + Vector2(-50, -78)
	name_tag.add_theme_font_size_override("font_size", 10)
	name_tag.add_theme_color_override("font_color", Color("#ffe4a3"))
	add_child(name_tag)
func _build_pause_menu(layer: CanvasLayer) -> void:
	pause_panel = PanelContainer.new()
	pause_panel.name = "PauseMenu"
	pause_panel.anchor_left = 0.5
	pause_panel.anchor_right = 0.5
	pause_panel.anchor_top = 0.5
	pause_panel.anchor_bottom = 0.5
	pause_panel.offset_left = -170
	pause_panel.offset_right = 170
	pause_panel.offset_top = -170
	pause_panel.offset_bottom = 170
	pause_panel.add_theme_stylebox_override("panel", _panel_style())
	pause_panel.visible = false
	layer.add_child(pause_panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 9)
	pause_panel.add_child(stack)
	var title := Label.new()
	title.text = "ПАУЗА"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("#f3d69a"))
	title.add_theme_font_size_override("font_size", 22)
	stack.add_child(title)
	var resume := Button.new()
	resume.text = "ПРОДОЛЖИТЬ"
	resume.custom_minimum_size = Vector2(280, 38)
	resume.pressed.connect(_toggle_pause)
	stack.add_child(resume)
	var save_button := Button.new()
	save_button.text = "СОХРАНИТЬ ИГРУ"
	save_button.custom_minimum_size = Vector2(280, 38)
	save_button.pressed.connect(_save_from_pause)
	stack.add_child(save_button)
	var settings_button := Button.new()
	settings_button.text = "НАСТРОЙКИ ГРАФИКИ И ЭКРАНА"
	settings_button.custom_minimum_size = Vector2(280, 38)
	settings_button.pressed.connect(_open_settings)
	stack.add_child(settings_button)
	sound_button = Button.new()
	sound_button.text = "ЗВУК: ВКЛ"
	sound_button.custom_minimum_size = Vector2(280, 38)
	sound_button.pressed.connect(_toggle_sound)
	stack.add_child(sound_button)
	var exit_button := Button.new()
	exit_button.name = "ExitGame"
	exit_button.text = "ВЫЙТИ ИЗ ИГРЫ"
	exit_button.custom_minimum_size = Vector2(280, 38)
	exit_button.pressed.connect(_exit_game)
	stack.add_child(exit_button)
func _toggle_pause() -> void:
	if pack_gameplay != null and pack_gameplay.window.visible:
		pack_gameplay.close()
		return
	var should_pause := not get_tree().paused
	pause_panel.visible = should_pause
	if virtual_controls != null:
		virtual_controls.visible = not should_pause
	music.set_paused(should_pause)
	sfx_player.stream_paused = should_pause
	impact_player.stream_paused = should_pause
	get_tree().paused = should_pause
func _toggle_sound() -> void:
	sound_enabled = not sound_enabled
	_apply_audio_settings()
	sound_button.text = "ЗВУК: ВКЛ" if sound_enabled else "ЗВУК: ВЫКЛ"
	_save_game()
func _save_from_pause() -> void:
	if _save_game():
		_show_toast("Игра сохранена")
	_toggle_pause()
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_exit_game()

func _exit_game() -> void:
	if _exiting:
		return
	_exiting = true
	var tree := get_tree()
	tree.paused = false
	# Dispose the running scene before quitting the engine. Ogg playback releases
	# are consumed on the audio thread, including when exiting a paused game.
	tree.create_timer(0.35).timeout.connect(tree.quit)
	queue_free()
func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#18372fe8")
	style.border_color = Color("#d9c18c")
	style.set_border_width_all(2)
	style.set_corner_radius_all(7)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style
func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color("#e3c88e")
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	return style
func _process(delta: float) -> void:
	toast_time = maxf(0.0, toast_time - delta)
	if toast_time == 0.0:
		toast_label.text = ""
	enemy_hit_cooldown = maxf(0.0, enemy_hit_cooldown - delta)
	game_minutes += delta * 2.0
	if game_minutes >= 1440.0:
		game_minutes -= 1440.0
		game_day += 1
	if Input.is_action_just_pressed("attack"):
		player.do_attack()
	if Input.is_action_just_pressed("interact"):
		player.gather()
	_update_enemies(delta)
	world.ruins.tick(self, delta)
	_update_ruins_hud()
	_update_footsteps(delta)
	_update_region()
	_update_clock()
	_update_music()
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not get_tree().paused:
		if event.button_index == MOUSE_BUTTON_LEFT:
			var aim: Vector2 = player.get_global_transform_with_canvas().affine_inverse() * event.position
			if aim.length() > 0.5:
				player.facing = aim.normalized()
			player.do_attack()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			var world_target: Vector2 = world.get_global_transform_with_canvas().affine_inverse() * event.position
			player.gather(world_target)
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if get_tree().paused and event.physical_keycode != KEY_ESCAPE:
		return
	match event.physical_keycode:
		KEY_C:
			appearance_menu.open()
		KEY_G:
			pack_gameplay.interact()
		KEY_I:
			pack_gameplay.open()
		KEY_1:
			equip_weapon("sword")
		KEY_2:
			equip_weapon("axe")
		KEY_3:
			equip_weapon("bow")
		KEY_4:
			equip_weapon("staff")
		KEY_F5:
			if _save_game():
				_show_toast("Игра сохранена · F9 загрузить")
		KEY_F9:
			_load_game()
			_update_hud()
			_show_toast("Сохранение загружено")
		KEY_ESCAPE:
			_toggle_pause()
		KEY_B:
			build_campfire()
		KEY_U:
			upgrade_weapon()
		KEY_R:
			eat_berry()
		KEY_Q:
			_claim_quests()
func _update_region() -> void:
	var biome: KingdomBiome = null if player.in_dungeon else world.biome_at(player.position)
	if biome == current_biome:
		return
	current_biome = biome
	if biome != null:
		_show_toast(biome.title)
func _update_clock() -> void:
	if not is_instance_valid(clock_label):
		return
	var total_minutes := int(game_minutes)
	var hour := int(total_minutes / 60) % 24
	var minute := total_minutes % 60
	var sun := "☀" if hour >= 6 and hour < 19 else "☾"
	clock_label.text = "%s День %d  ·  %02d:%02d" % [sun, game_day, hour, minute]
	var tint := Color("#ffffff")
	if hour >= 20 or hour < 5:
		tint = Color("#8794c4")
	elif hour >= 18:
		tint = Color("#e9b18a")
	world.modulate = Color.WHITE if player.in_dungeon else tint
	if world.wildwood != null:
		world.wildwood.set_night(1.0 if hour >= 20 or hour < 5 else 0.55 if hour >= 18 else 0.0)
func _on_attack() -> void:
	_play_sfx("knifeSlice.ogg")
	combat.attack(weapon_profile())
	_update_hud()

func equip_weapon(id: String) -> bool:
	if get_tree().paused or not arsenal.definitions.has(id):
		return false
	arsenal.active_id = id
	_sync_progression(false)
	_show_toast("%s · ранг %d" % [arsenal.stats().name, weapon_level])
	_update_hud()
	_save_game()
	return true

func award_xp(amount: int) -> void:
	xp += maxi(0, amount)

func _set_campaign_count(item: String, value: int) -> void:
	var previous: int = pack.count(item)
	if value > previous:
		award_item(item, value - previous)
	else:
		pack.execute("set_count", {"item": item, "count": value})

func award_item(item: String, amount: int) -> void:
	var result: Dictionary = pack.execute("pickup", {"item": item, "count": amount})
	if not result.ok and pack_gameplay != null:
		pack_gameplay.store_reward(item, amount)

func weapon_profile() -> Dictionary:
	var profile: Dictionary = arsenal.stats()
	if pack_gameplay != null:
		profile.damage += pack_gameplay.attack_bonus()
	return profile

func spawn_enemy_loot(enemy: Dictionary) -> void:
	pack_gameplay.spawn_enemy_loot(enemy)

func spawn_chest_loot(id: String) -> void:
	pack_gameplay.spawn_chest_loot(id)

func _sync_progression(grant_growth: bool = false) -> void:
	var stats: Dictionary = arsenal.hero_stats()
	var extra_health := maxi(0, int(stats.max_health) - player.max_health)
	var extra_stamina := maxf(0.0, float(stats.max_stamina) - player.max_stamina)
	player.max_health = int(stats.max_health)
	player.max_stamina = float(stats.max_stamina)
	player.armor = int(stats.armor) + player.equipment_armor_bonus
	player.critical_chance = float(arsenal.stats().crit)
	player.attack_profile = weapon_profile()
	if grant_growth:
		player.health += extra_health
		player.stamina += extra_stamina
	player.health = clampi(player.health, 0, player.max_health)
	player.stamina = clampf(player.stamina, 0.0, player.max_stamina)
func _on_gather_requested(target_position: Vector2 = Vector2.ZERO) -> void:
	if is_instance_valid(village) and village.interact():
		return
	if is_instance_valid(farm) and farm.interact():
		player.play_interaction("harvest")
		return
	if player.in_dungeon:
		var target := world.ruins.nearest(player.position)
		if not target.is_empty():
			var kind := str(target.id)
			player.facing = (world.ruins.point(world.ruins.current_room, target.cell) - player.position).normalized()
			player.play_interaction("mine" if kind in ["ore", "root_crystal"] else ("harvest" if kind == "root_herb" else "interact"))
		world.ruins.interact(self)
		return
	if player.position.distance_to(world.FOREST_PORTAL) < 110.0:
		world.ruins.enter(self, 0, Vector2i(4, 10))
		_show_toast("Древние руины · E осмотреть · начни с огня и сундука")
		_save_game()
		return
	for structure in world.structures:
		if structure.kind == "campfire" and player.position.distance_to(structure.position) < 54.0:
			player.facing = (structure.position - player.position).normalized()
			player.play_interaction("campfire")
			player.heal(30)
			player.stamina = player.max_stamina
			player.stamina_changed.emit(player.stamina)
			_show_toast("У костра ты восстановил силы")
			_save_game()
			return
	if trader != null and player.position.distance_to(trader.position) < 76.0:
		player.facing = (trader.position - player.position).normalized()
		player.play_interaction("talk")
		if story_stage == 0:
			story_stage = 1
			_show_toast("Марс: лесу грозит беда. Собери 10 дерева и 5 камня!")
			_update_hud()
			_save_game()
			return
		if story_stage == 1:
			if wood_gathered_total >= 10 and stone_gathered_total >= 5:
				story_stage = 2
				_show_toast("Марс: отлично! Найди Лесного стража в древних руинах.")
			else:
				_show_toast("Марс: нужно ещё дерево и камень. Не сдавайся!")
			_update_hud()
			_save_game()
			return
		if story_stage == 2 and boss_defeated:
			story_stage = 3
			_show_toast("Марс: ты спас лес! Теперь это королевство котов.")
			_update_hud()
			_save_game()
			return
		if berries > 0:
			var sold := berries
			coins += sold * 4
			berries = 0
			_show_toast("Марс купил ягоды: +%d монет · I открыть лавку" % (sold * 4))
			_play_sfx("handleCoins.ogg")
			_update_hud()
			_save_game()
		else:
			pack_gameplay.open("trade")
		return

	# Mouse interaction selects the resource under the cursor. Keyboard/touch
	# interaction selects the nearest reachable resource in front of the player.
	var target_index := -1
	var best_score := INF
	for i in range(world.resources.size()):
		var node: Dictionary = world.resources[i]
		if not node.alive:
			continue
		var resource_point: Vector2 = node.position
		var player_distance := player.position.distance_to(resource_point)
		if player_distance > 112.0:
			continue
		var score := player_distance
		if target_position != Vector2.ZERO:
			var cursor_distance := target_position.distance_to(node.position)
			if cursor_distance > 88.0:
				continue
			score = cursor_distance + player_distance * 0.12
		if score < best_score:
			best_score = score
			target_index = i
	if target_index < 0:
		_show_toast("Подойди ближе к ресурсу и нажми E или кликни по нему")
		return
	if player.stamina < 8.0:
		_show_toast("Недостаточно выносливости для сбора")
		return
	var node: Dictionary = world.resources[target_index]
	var facing_delta: Vector2 = node.position - player.position
	if facing_delta.length() > 0.01:
		player.facing = facing_delta.normalized()
	var item_id: String = {"tree": "wood", "rock": "stone", "berry": "berry", "herb": "herb", "crystal": "crystal"}.get(node.kind, "")
	if item_id.is_empty() or not pack.quote("pickup", {"item": item_id}).ok:
		_show_toast("Рюкзак полон · освободи место [I]")
		return
	player.stamina -= 8.0
	player.stamina_changed.emit(player.stamina)
	player.play_interaction(str(node.kind))
	if node.kind in ["herb", "crystal"]:
		pack.execute("pickup", {"item": item_id})
	node.amount -= 1
	match node.kind:
		"tree":
			wood += 1
			_play_sfx("chop.ogg")
			wood_gathered_total += 1
			_show_toast("Получено: древесина")
		"rock":
			stone += 1
			stone_gathered_total += 1
			_play_sfx("metalClick.ogg")
			_show_toast("Получен: камень")
		"berry":
			berries += 1
			_play_sfx("handleCoins.ogg")
			_show_toast("Получены: ягоды")
		"herb":
			herbs_gathered_total += 1
			xp += 3
			_play_sfx("handleCoins.ogg")
			_show_toast("Собрана целебная трава: +3 опыта")
		"crystal":
			crystals_gathered_total += 1
			coins += 6
			xp += 8
			_play_sfx("metalClick.ogg")
			_show_toast("Редкий кристалл: +6 монет и 8 опыта")
	if node.amount <= 0:
		node.alive = false
		node.respawn = 90.0
	world.refresh_resources()
	_update_hud()
	_save_game()
func eat_berry() -> void:
	if berries <= 0:
		_show_toast("У тебя нет ягод")
		return
	if player.health >= player.max_health:
		_show_toast("Здоровье уже полное")
		return
	berries -= 1
	_play_sfx("handleCoins.ogg")
	player.heal(25)
	_show_toast("Съедена ягода: +25 здоровья")
	_update_hud()
	_save_game()
func build_campfire() -> void:
	if wood < 5 or stone < 3:
		_show_toast("Для костра нужно 5 дерева и 3 камня")
		return
	wood -= 5
	stone -= 3
	_play_sfx("chop.ogg")
	world.structures.append({"kind": "campfire", "position": player.position - player.facing * 48.0})
	world.queue_redraw()
	_show_toast("Костёр построен! Подойди к нему и нажми E")
	_update_hud()
	_save_game()
func upgrade_weapon(from_workshop: bool = false) -> void:
	if get_tree().paused and not from_workshop:
		return
	var cost: Dictionary = arsenal.upgrade_cost()
	if cost.is_empty():
		_show_toast("Оружие уже максимального ранга")
		return
	if wood < cost.wood or stone < cost.stone or coins < cost.coins:
		_show_toast("Нужно: %d дерева, %d камня, %d монет [U]" % [cost.wood, cost.stone, cost.coins])
		return
	wood -= int(cost.wood)
	stone -= int(cost.stone)
	coins -= int(cost.coins)
	weapon_level += 1
	_play_sfx("metalClick.ogg")
	_show_toast("%s улучшен: ранг %d" % [arsenal.stats().name, weapon_level])
	_update_hud()
	_save_game()
func _claim_quests() -> void:
	var reward_count := 0
	var coins_awarded := 0
	if kills >= 5 and not hunt_claimed:
		hunt_claimed = true
		coins += 35
		xp += 40
		coins_awarded += 35
		reward_count += 1
	if wood_gathered_total >= 10 and not gather_claimed:
		gather_claimed = true
		coins += 25
		xp += 30
		coins_awarded += 25
		reward_count += 1
	if crystals_gathered_total >= 3 and herbs_gathered_total >= 5 and not rare_quest_claimed:
		rare_quest_claimed = true
		coins += 80
		xp += 120
		coins_awarded += 80
		reward_count += 1
	if reward_count > 0:
		_show_toast("Награды получены! +%d монет" % coins_awarded)
	else:
		_show_toast("Задания: 5 побед и 10 древесины")
	_update_hud()
	_save_game()
func _update_enemies(delta: float) -> void:
	for enemy in world.enemies:
		if not enemy.alive:
			continue
		world.creatures.prepare(enemy)
		var dungeon_enemy: bool = enemy.get("ruins", false)
		var sanctuary := not player.in_dungeon and world.is_village_safe(player.position)
		if sanctuary or dungeon_enemy != player.in_dungeon or (dungeon_enemy and enemy.get("room", -1) != world.ruins.current_room):
			# Returning to a room must never trigger an unseen, completed swing.
			# Entering the sanctuary likewise cancels impacts already in flight.
			enemy.erase("mode")
			world.creatures.pose(enemy, "idle")
			enemy.av_cooldown = 0.25
			if enemy.kind == "boss":
				enemy.cooldown = 1.0
			continue
		if dungeon_enemy and enemy.kind == "boss":
			continue
		enemy.av_cooldown = maxf(0.0, float(enemy.av_cooldown)-delta)
		enemy.arsenal_slow_time = maxf(0.0, float(enemy.get("arsenal_slow_time", 0.0)) - delta)
		var offset: Vector2 = player.position-enemy.position
		var distance := offset.length()
		if enemy.av_anim == "attack":
			if not enemy.av_hit_done and float(enemy.av_time) >= world.creatures.hit_time(enemy):
				enemy.av_hit_done = true
				var aim: Vector2 = enemy.get("av_aim", Vector2.RIGHT)
				if distance < 72.0 and (distance < 1.0 or aim.dot(offset.normalized()) > 0.25) and world.clear_terrain_between(enemy.position, player.position):
					if enemy_hit_cooldown <= 0.0 and player.invulnerable_timer <= 0.0:
						enemy_hit_cooldown = 0.65
						_damage_player(15 if enemy.kind == "boss" else (9 if enemy.kind == "wraith" else 7), "Враг ранил тебя! Следи за замахом")
			if world.creatures.finished(enemy):
				world.creatures.pose(enemy, "idle")
				enemy.av_cooldown = 0.7
			continue
		if enemy.av_anim == "hurt" and not world.creatures.finished(enemy):
			continue
		world.creatures.face(enemy, offset)
		if distance <= 54.0 and enemy.av_cooldown <= 0.0 and world.clear_terrain_between(enemy.position, player.position):
			world.creatures.pose(enemy, "attack")
			enemy.av_aim = offset.normalized() if distance > 0.0 else Vector2.RIGHT
		elif distance < 240.0 and distance > 44.0:
			world.creatures.pose(enemy, "move")
			world.move_enemy(enemy, offset.normalized() * 38.0 * delta * (1.0 - float(enemy.get("arsenal_slow", 0.0)) if enemy.arsenal_slow_time > 0.0 else 1.0))
		else:
			world.creatures.pose(enemy, "idle")

func music_context() -> String:
	for enemy in world.enemies:
		var sanctuary := not player.in_dungeon and world.is_village_safe(player.position)
		if not sanctuary and enemy.alive and enemy.kind == "boss" and enemy.get("ruins", false) == player.in_dungeon:
			if (not player.in_dungeon or enemy.get("room", -1) == world.ruins.current_room) and enemy.position.distance_to(player.position) < 340:
				return "boss"
	if player.in_dungeon:
		return "ruins"
	var hour := int(game_minutes / 60.0) % 24
	if hour >= 20 or hour < 5:
		return "night"
	return "village" if world.is_village_safe(player.position) else "forest"

func _update_music() -> void:
	if music != null:
		music.request(music_context())

func _apply_audio_settings() -> void:
	if music != null:
		music.set_enabled(sound_enabled)
	if not sound_enabled:
		sfx_player.stop()
		impact_player.stop()

func _damage_player(amount: int, message: String) -> void:
	if player.invulnerable_timer > 0.0 or (not player.in_dungeon and world.is_village_safe(player.position)):
		return
	player.take_damage(amount)
	_show_toast(message)
	if player.health <= 0:
		combat.reset()
		player.health = 60
		player.invulnerable_timer = 2.0
		player.dodge_timer = 0.0
		coins = maxi(0, coins-10)
		if player.in_dungeon:
			world.ruins.enter(self, 0, Vector2i(6, 12))
		else:
			player.position = world.get_spawn_point()
		_show_toast("Ты очнулся у безопасного огня. Потеряно 10 монет")
	_update_hud()
	_save_game()
func _update_ruins_hud() -> void:
	if ruins_panel == null:
		return
	var guardian: Dictionary = {}
	if player.in_dungeon:
		for enemy in world.enemies:
			if enemy.kind == "boss" and enemy.alive and enemy.get("room", -1) == world.ruins.current_room:
				guardian = enemy
	boss_status.visible = not guardian.is_empty()
	boss_health.visible = boss_status.visible
	if not guardian.is_empty():
		boss_health.max_value = guardian.max_hp
		boss_health.value = guardian.hp
		boss_status.text = "ДРЕВНИЙ СТРАЖ  ·  %d / %d" % [guardian.hp, guardian.max_hp]
		if guardian.get("mode", "") == "slam":
			boss_status.text = "УДАР ПО КРУГУ  ·  УЙДИ ИЛИ РЫВОК [SPACE]"
	overworld_panel.visible = not player.in_dungeon
	ruins_panel.visible = player.in_dungeon
	interaction_hint.visible = player.in_dungeon
	if player.in_dungeon:
		var dungeon := world.ruins
		ruins_title.text = "ДРЕВНИЕ РУИНЫ  /  " + dungeon.TITLES[dungeon.current_room].to_upper()
		ruins_status.text = "Здоровье %d/%d   ·   Силы %d   ·   Ягоды %d [R]   ·   Монеты %d   ·   Ключи %d" % [player.health, player.max_health, int(player.stamina), berries, coins, dungeon.keys.size()]
		ruins_objective.text = dungeon.objective()
		interaction_hint.text = dungeon.hint
func _show_toast(message: String) -> void:
	toast_label.text = message
	toast_time = 4.5 if player.in_dungeon else 2.5
## Access is derived from the actual dungeon achievement, never a cosmetic flag,
## story-stage shortcut, legacy boss flag or merely visiting the guardian room.
func _sync_royal_access() -> void:
	if not is_instance_valid(player):
		return
	var ruins := world.ruins
	player.set_royal_unlocked(ruins.victory_claimed and "relic" in ruins.opened and "ancient_guardian" in ruins.defeated)

func _update_hud(_value = null) -> void:
	_sync_royal_access()
	_update_ruins_hud()
	if not is_instance_valid(player) or not is_instance_valid(hp_label):
		return
	hp_label.text = "❤ Здоровье: %d / %d" % [player.health, player.max_health]
	stamina_label.text = "⚡ Выносливость: %d / %d" % [roundi(player.stamina), roundi(player.max_stamina)]
	resource_label.text = "Дерево %d · Камень %d · Ягоды %d · Монеты %d" % [wood, stone, berries, coins]
	var hunt_status := "✓" if hunt_claimed else "%d/5" % kills
	var wood_status := "✓" if gather_claimed else "%d/10" % wood_gathered_total
	var rare_status := "✓" if rare_quest_claimed else "%d/3 крист. · %d/5 трав" % [crystals_gathered_total, herbs_gathered_total]
	var story_text := "Поговори с Марсом у деревни" if story_stage == 0 else ("Собери дерево %d/10 и камень %d/5" % [wood_gathered_total, stone_gathered_total] if story_stage == 1 else ("Найди Лесного стража в древних руинах" if story_stage == 2 else "Лес спасён! Исследуй королевство"))
	quest_label.text = "СЮЖЕТ: %s\nОхота %s  ·  Древесина %s\nРедкие находки: %s" % [story_text, hunt_status, wood_status, rare_status]
func _save_game() -> bool:
	# Flush before pack snapshot: keep even a fraction of an active second.
	if is_instance_valid(farm):
		farm.flush_growth()
	var cfg := ConfigFile.new()
	cfg.set_value("player", "position", player.position)
	cfg.set_value("player", "health", player.health)
	cfg.set_value("player", "stamina", player.stamina)
	cfg.set_value("player", "in_dungeon", player.in_dungeon)
	cfg.set_value("player", "appearance", player.appearance_id)
	cfg.set_value("inventory", "wood", wood)
	cfg.set_value("inventory", "wood_gathered_total", wood_gathered_total)
	cfg.set_value("inventory", "stone", stone)
	cfg.set_value("inventory", "stone_gathered_total", stone_gathered_total)
	cfg.set_value("inventory", "berries", berries)
	cfg.set_value("progress", "coins", coins)
	cfg.set_value("progress", "kills", kills)
	cfg.set_value("progress", "xp", xp)
	cfg.set_value("progress", "weapon_level", int(arsenal.ranks.sword))
	cfg.set_value("arsenal", "state", arsenal.save_state())
	cfg.set_value("progress", "hunt_claimed", hunt_claimed)
	cfg.set_value("progress", "gather_claimed", gather_claimed)
	cfg.set_value("progress", "crystals_gathered_total", crystals_gathered_total)
	cfg.set_value("progress", "herbs_gathered_total", herbs_gathered_total)
	cfg.set_value("progress", "rare_quest_claimed", rare_quest_claimed)
	cfg.set_value("progress", "story_stage", story_stage)
	cfg.set_value("progress", "boss_defeated", boss_defeated)
	cfg.set_value("progress", "sound_enabled", sound_enabled)
	cfg.set_value("progress", "game_day", game_day)
	cfg.set_value("progress", "game_minutes", game_minutes)
	cfg.set_value("dungeon", "state", world.ruins.save_state())
	cfg.set_value("world", "structures", world.structures)
	cfg.set_value("world", "resources", world.resources)
	cfg.set_value("world", "enemies", world.enemies)
	pack_gameplay.save_to_config(cfg)
	if is_instance_valid(village):
		village.save_to_config(cfg)
	var target := ProjectSettings.globalize_path(save_path)
	var temporary := target + ".tmp"
	var backup := target + ".bak"
	if cfg.save(temporary) != OK:
		_show_toast("Не удалось сохранить игру · прежнее сохранение не изменено")
		return false
	if FileAccess.file_exists(target):
		if FileAccess.file_exists(backup):
			DirAccess.remove_absolute(backup)
		if DirAccess.rename_absolute(target, backup) != OK:
			_show_toast("Не удалось создать резервную копию сохранения")
			return false
	if DirAccess.rename_absolute(temporary, target) != OK:
		if FileAccess.file_exists(backup):
			DirAccess.rename_absolute(backup, target)
		_show_toast("Ошибка замены сохранения · восстановлена прежняя копия")
		return false
	return true
func _load_game() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
		if cfg.load(save_path + ".bak") != OK:
			return
		_show_toast("Загружена последняя резервная копия сохранения")
	if not pack_gameplay.restore_from_config(cfg):
		return
	player.position = cfg.get_value("player", "position", player.position)
	player.health = int(cfg.get_value("player", "health", 100))
	player.in_dungeon = bool(cfg.get_value("player", "in_dungeon", false))
	wood_gathered_total = int(cfg.get_value("inventory", "wood_gathered_total", wood))
	stone_gathered_total = int(cfg.get_value("inventory", "stone_gathered_total", stone))
	kills = int(cfg.get_value("progress", "kills", 0))
	_restoring_progression = true
	arsenal.restore(cfg.get_value("arsenal", "state", {}), int(cfg.get_value("progress", "weapon_level", 1)))
	xp = int(cfg.get_value("progress", "xp", 0))
	_sync_progression(false)
	player.health = clampi(int(cfg.get_value("player", "health", player.max_health)), 1, player.max_health)
	player.stamina = clampf(float(cfg.get_value("player", "stamina", player.max_stamina)), 0.0, player.max_stamina)
	_restoring_progression = false
	combat.reset()
	player.attack_timer = 0.0
	player.pose_timer = 0.0
	player.dodge_timer = 0.0
	player.dodge_cooldown = 0.0
	player.invulnerable_timer = 0.0
	hunt_claimed = bool(cfg.get_value("progress", "hunt_claimed", false))
	gather_claimed = bool(cfg.get_value("progress", "gather_claimed", false))
	crystals_gathered_total = int(cfg.get_value("progress", "crystals_gathered_total", 0))
	herbs_gathered_total = int(cfg.get_value("progress", "herbs_gathered_total", 0))
	rare_quest_claimed = bool(cfg.get_value("progress", "rare_quest_claimed", false))
	story_stage = int(cfg.get_value("progress", "story_stage", 0))
	boss_defeated = bool(cfg.get_value("progress", "boss_defeated", false))
	sound_enabled = bool(cfg.get_value("progress", "sound_enabled", true))
	_apply_audio_settings()
	if sound_button != null:
		sound_button.text = "ЗВУК: ВКЛ" if sound_enabled else "ЗВУК: ВЫКЛ"
	game_day = int(cfg.get_value("progress", "game_day", 1))
	game_minutes = float(cfg.get_value("progress", "game_minutes", 480.0))
	world.ruins.restore(cfg.get_value("dungeon", "state", {}))
	_sync_royal_access()
	if not player.set_appearance(str(cfg.get_value("player", "appearance", "traveller"))):
		player.set_appearance("traveller")
	player.reset_visual_state()
	if is_instance_valid(farm):
		farm.reset_pending_time()
	for key in ["structures", "resources", "enemies"]:
		if not cfg.has_section_key("world", key):
			continue
		var saved: Array = cfg.get_value("world", key, [])
		var target: Array = world.structures if key == "structures" else (world.resources if key == "resources" else world.enemies)
		target.clear()
		for entry in saved:
			if entry is Dictionary:
				target.append(entry)
	# The former one-room boss is replaced, not duplicated, when migrating old saves.
	for index in range(world.enemies.size()-1, -1, -1):
		var enemy := world.enemies[index]
		if enemy.position.x >= 3200 and not enemy.get("ruins", false):
			world.enemies.remove_at(index)
	world.ruins.ensure_enemies(world)
	# Saved inventory/progression survives; transient poses cannot land stale hits.
	for enemy in world.enemies:
		world.creatures.reset(enemy)
		enemy.erase("arsenal_slow_time")
		enemy.erase("arsenal_slow")
		enemy.erase("mode")
		enemy.erase("windup")
		enemy.erase("cooldown")
	world.settle_entities()
	player.dungeon_bounds = world.ruins.bounds(world.ruins.current_room)
	if player.in_dungeon:
		player.position = world.ruins.safe_position(player.position)
	else:
		player.position = world.walk_grid.nearest_reachable(player.position if player.position.x < 3200 else world.get_spawn_point())
	player.sync_camera_bounds()
	player.camera.reset_smoothing()
	if is_instance_valid(village):
		village.restore_from_config(cfg)
	_update_music()

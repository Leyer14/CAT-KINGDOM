extends Node2D
## Campaign adapter: PackState owns items and money; this owns spatial access.
const Pack = preload("res://pack/pack_state.gd")
const Workshop = preload("res://pack/pack_workshop.gd")
const Catalog = preload("res://pack/pack_catalog.gd")
const ICONS = preload("res://pack/assets/items.png")
var game: Node
var window: Control
var arsenal_dialog: Control
var arsenal_confirm: Button
var arsenal_cancel: Button
var arsenal_text: Label
var locations: Dictionary = {}
var serial := 0
var loading := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "PackGameplay"
	z_index = 4
	game.pack.changed.connect(_pack_changed)
	window = Workshop.new()
	window.name = "PackWorkshop"
	window.external_weapon_upgrades = true
	window.bind_state(game.pack)
	game.get_node("HUD").add_child(window)
	window.hide()
	window.close_requested.connect(close)
	window.action_performed.connect(_action)
	window.weapon_upgrade_requested.connect(_open_arsenal)
	_build_arsenal_overlay()
	_pack_changed()

func _build_arsenal_overlay() -> void:
	# One viewport for all Windows DPI modes; no native popup steals input focus.
	arsenal_dialog = Control.new()
	arsenal_dialog.name = "WeaponUpgrade"
	arsenal_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	arsenal_dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	arsenal_dialog.theme = window.theme
	var backdrop := TextureRect.new()
	backdrop.texture = preload("res://pack/assets/workshop_floor.png")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arsenal_dialog.add_child(backdrop)
	var panel := PanelContainer.new()
	panel.position = Vector2(220, 136)
	panel.custom_minimum_size = Vector2(520, 270)
	panel.add_theme_stylebox_override("panel", window._style("#152731f5", "#e2c888", 2))
	arsenal_dialog.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 16)
	panel.add_child(stack)
	var heading := Label.new()
	heading.text = "АРСЕНАЛ · СЕМЕЙСТВО МЕЧЕЙ"
	heading.add_theme_font_size_override("font_size", 24)
	heading.add_theme_color_override("font_color", Color("#f1d293"))
	stack.add_child(heading)
	arsenal_text = Label.new()
	arsenal_text.custom_minimum_size = Vector2(500, 130)
	arsenal_text.add_theme_font_size_override("font_size", 18)
	stack.add_child(arsenal_text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	stack.add_child(row)
	arsenal_confirm = Button.new()
	arsenal_confirm.text = "УЛУЧШИТЬ РАНГ"
	arsenal_confirm.custom_minimum_size = Vector2(240, 40)
	arsenal_confirm.pressed.connect(_confirm_upgrade)
	row.add_child(arsenal_confirm)
	arsenal_cancel = Button.new()
	arsenal_cancel.text = "НАЗАД В РЮКЗАК"
	arsenal_cancel.custom_minimum_size = Vector2(240, 40)
	arsenal_cancel.pressed.connect(_return_from_arsenal)
	row.add_child(arsenal_cancel)
	game.get_node("HUD").add_child(arsenal_dialog)
	arsenal_dialog.hide()

func _unhandled_key_input(event: InputEvent) -> void:
	if arsenal_dialog.visible and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE, KEY_I]:
		_return_from_arsenal()
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	queue_redraw()

func near_trader() -> bool:
	return not game.player.in_dungeon and game.trader != null and game.player.position.distance_to(game.trader.position) < 110.0

func open(mode: String = "bag") -> void:
	if game.pause_panel.visible:
		return
	window.trade_allowed = near_trader()
	window.crafting_allowed = near_trader()
	window.restrict_loot = true
	window.accessible_drops = nearby_tokens()
	window.mode = mode
	window.category = "all"
	window.selected_item = ""
	window.selected_uid = 0
	window.selected_drop = ""
	window.page = 0
	window.campaign_damage = int(game.weapon_profile().damage)
	window.campaign_rank = int(game.arsenal.ranks.sword)
	window.refresh_context(context())
	window.show()
	game.get_tree().paused = true
	game.music.set_paused(true)

func close() -> void:
	arsenal_dialog.hide()
	window.hide()
	game.get_tree().paused = false
	game.music.set_paused(false)
	game._save_game()

func context() -> Dictionary:
	return {"health": game.player.health, "max_health": game.player.max_health, "stamina": int(game.player.stamina), "max_stamina": int(game.player.max_stamina)}

func _action(command: String, result: Dictionary) -> void:
	if not result.get("ok", false):
		return
	if command == "equip":
		var selected: Dictionary = game.pack.entry(window.selected_uid)
		if not selected.is_empty() and Catalog.ITEMS[selected.item].category == "weapon":
			game.arsenal.active_id = "sword"
	if result.has("effects"):
		game.player.heal(int(result.effects.get("heal", 0)))
		game.player.stamina = minf(game.player.max_stamina, game.player.stamina + float(result.effects.get("stamina", 0)))
		game.player.stamina_changed.emit(game.player.stamina)
	if result.has("drop_id"):
		locations[str(result.drop_id)] = here()
	_sync_equipment()
	window.accessible_drops = nearby_tokens()
	window.campaign_damage = int(game.weapon_profile().damage)
	window.campaign_rank = int(game.arsenal.ranks.sword)
	window.refresh_context(context())
	game._update_hud()
	game._save_game()

func _pack_changed() -> void:
	var drops: Dictionary = game.pack.snapshot().drops
	for token in locations.keys():
		if not drops.has(token):
			locations.erase(token)
	for token in drops:
		if not locations.has(token):
			locations[token] = here()
	_sync_equipment()
	queue_redraw()

func _sync_equipment() -> void:
	if not is_instance_valid(game.player):
		return
	game.player.equipment_armor_bonus = int(game.pack.stats().defense)
	game._sync_progression(false)

func attack_bonus() -> int:
	# Arsenal already supplies the full base damage and rank scaling.
	# Pack swords are alternative blades for that family, not another base hit.
	var bonus := 0
	var data: Dictionary = game.pack.snapshot()
	for slot in data.equipped:
		var value: Dictionary = game.pack.entry(int(data.equipped[slot]))
		var item: Dictionary = Catalog.ITEMS[value.item]
		if slot == "weapon":
			if game.arsenal.active_id == "sword":
				bonus += maxi(0, int(item.get("attack", 0)) - int(Catalog.ITEMS.sword.attack))
		else:
			bonus += int(item.get("attack", 0))
	return bonus

func _open_arsenal(uid: int) -> void:
	var value: Dictionary = game.pack.entry(uid)
	if value.is_empty() or Catalog.ITEMS[value.item].category != "weapon":
		return
	# The pack's authored blades belong to the sword family.
	game.arsenal.active_id = "sword"
	game._sync_progression(false)
	_show_arsenal()

func _show_arsenal() -> void:
	var stats: Dictionary = game.arsenal.stats()
	var cost: Dictionary = game.arsenal.upgrade_cost()
	arsenal_text.text = "%s · ранг %d / 5\nУрон в бою: %d\n%s\nБроня улучшается отдельно в рюкзаке." % [
		stats.name, stats.rank, game.weapon_profile().damage,
		"Максимальный ранг достигнут." if cost.is_empty() else "Цена: %d дерева · %d камня · %d монет" % [cost.wood, cost.stone, cost.coins]]
	arsenal_confirm.disabled = cost.is_empty() or game.wood < cost.get("wood", 0) or game.stone < cost.get("stone", 0) or game.coins < cost.get("coins", 0)
	window.hide()
	arsenal_dialog.show()
	if arsenal_confirm.disabled:
		arsenal_cancel.call_deferred("grab_focus")
	else:
		arsenal_confirm.call_deferred("grab_focus")

func _confirm_upgrade() -> void:
	if arsenal_confirm.disabled:
		return
	game.upgrade_weapon(true)
	arsenal_dialog.hide()
	window.show()
	window.campaign_damage = int(game.weapon_profile().damage)
	window.campaign_rank = int(game.arsenal.ranks.sword)
	window.refresh_context(context())
	game._save_game()

func _return_from_arsenal() -> void:
	arsenal_dialog.hide()
	window.show()
	window.campaign_damage = int(game.weapon_profile().damage)
	window.campaign_rank = int(game.arsenal.ranks.sword)
	window.refresh_context(context())
	game._save_game()

func here(point: Vector2 = Vector2.INF) -> Dictionary:
	# Ground art is pixel-aligned; integers also round-trip ConfigFile exactly.
	return {"position": (game.player.position if point == Vector2.INF else point).round(),
		"room": game.world.ruins.current_room if game.player.in_dungeon else -1}

func nearby_tokens() -> Array:
	var result: Array = []
	var room: int = game.world.ruins.current_room if game.player.in_dungeon else -1
	for token in game.pack.snapshot().drops:
		var location: Dictionary = locations.get(token, {})
		if int(location.get("room", -2)) == room and game.player.position.distance_to(location.get("position", Vector2.INF)) < 88.0:
			result.append(token)
	return result

func interact() -> bool:
	var tokens := nearby_tokens()
	if tokens.is_empty():
		return false
	open("loot")
	window.selected_drop = str(tokens[0])
	window.campaign_damage = int(game.weapon_profile().damage)
	window.campaign_rank = int(game.arsenal.ranks.sword)
	window.refresh_context(context())
	return true

func store_reward(item: String, amount: int) -> void:
	serial += 1
	var token := "reward:%d" % serial
	locations[token] = here()
	var result: Dictionary = game.pack.execute("store_reward", {"token": token, "item": item, "count": amount})
	if not result.ok:
		locations.erase(token)
	game._show_toast(result.message)

func spawn_enemy_loot(enemy: Dictionary) -> void:
	serial += 1
	var token := "enemy:%d" % serial
	while token in game.pack.snapshot().claimed or game.pack.snapshot().drops.has(token):
		serial += 1
		token = "enemy:%d" % serial
	locations[token] = here(enemy.position)
	# Currency and XP remain the existing single combat reward.
	var result: Dictionary = game.pack.execute("loot", {"token": token, "source": str(enemy.kind), "item_only": true})
	if not result.ok:
		locations.erase(token)
	game._show_toast("Выпала добыча · подойди и нажми G")
	queue_redraw()

func spawn_chest_loot(id: String) -> void:
	if id in ["ore", "root_crystal", "root_herb"]:
		game.award_item("ore" if id == "ore" else ("crystal" if id == "root_crystal" else "herb"), 3 if id == "ore" else (2 if id == "root_herb" else 1))
	var token := "ruins:" + id
	if id not in ["supply", "forge_cache", "secret_cache", "relic"]:
		return
	var object: Dictionary = game.world.ruins.nearest(game.player.position)
	locations[token] = here(game.world.ruins.point(game.world.ruins.current_room, object.cell)) if object.get("id", "") == id else here()
	var result: Dictionary = game.pack.execute("open_chest", {"token": token, "source": "ancient" if id in ["secret_cache", "relic"] else "chest", "item_only": true})
	if not result.ok and not game.pack.snapshot().drops.has(token):
		locations.erase(token)

func save_to_config(cfg: ConfigFile) -> void:
	cfg.set_value("pack", "state", game.pack.snapshot())
	cfg.set_value("pack", "locations", locations.duplicate(true))
	cfg.set_value("pack", "serial", serial)

func restore_from_config(cfg: ConfigFile) -> bool:
	loading = true
	var candidate = Pack.new()
	if cfg.has_section_key("pack", "state"):
		var saved: Variant = cfg.get_value("pack", "state")
		if not saved is Dictionary or not candidate.restore(saved).ok:
			game._show_toast("Сохранение рюкзака повреждено · загрузка отменена")
			loading = false
			return false
		var saved_locations: Variant = cfg.get_value("pack", "locations", {})
		locations.clear()
		if saved_locations is Dictionary:
			for token in saved_locations:
				var loc: Variant = saved_locations[token]
				if loc is Dictionary and loc.get("position") is Vector2 and is_finite(loc.position.x) and is_finite(loc.position.y) and int(loc.get("room", -2)) in [-1, 0, 1, 2, 3, 4, 5]:
					locations[token] = loc.duplicate(true)
		serial = maxi(0, int(cfg.get_value("pack", "serial", 0)))
	else:
		# Old saves had unbounded scalar resources. Expand only migration capacity;
		# Oversized unsupported saves are rejected without altering live state.
		candidate = Pack.new(120)
		for pair in [["wood", "wood"], ["stone", "stone"], ["berries", "berry"]]:
			var count := maxi(0, int(cfg.get_value("inventory", pair[0], 0)))
			var result: Dictionary = candidate.execute("set_count", {"item": pair[1], "count": count})
			if not result.ok:
				loading = false
				game._show_toast("Слишком большой старый рюкзак · загрузка отменена без изменений")
				return false
		candidate.execute("set_gold", {"count": clampi(int(cfg.get_value("progress", "coins", 0)), 0, Pack.MAX_GOLD)})
		# Old chest rewards are already in the scalar inventory; do not replay them.
		var dungeon: Dictionary = cfg.get_value("dungeon", "state", {})
		var migrated: Dictionary = candidate.snapshot()
		for id in dungeon.get("opened", []):
			migrated.claimed.append("ruins:" + str(id))
		candidate.restore(migrated)
		locations.clear()
		serial = 0
	var fallback: Vector2 = cfg.get_value("player", "position", game.player.position)
	var dungeon_state: Dictionary = cfg.get_value("dungeon", "state", {})
	for token in candidate.snapshot().drops:
		if not locations.has(token):
			locations[token] = {"position": fallback, "room": int(dungeon_state.get("room", 0)) if cfg.get_value("player", "in_dungeon", false) else -1}
	game.pack.restore(candidate.snapshot())
	loading = false
	_pack_changed()
	return true

func _draw() -> void:
	if game == null or game.player == null:
		return
	var room: int = game.world.ruins.current_room if game.player.in_dungeon else -1
	var font := ThemeDB.fallback_font
	var drops: Dictionary = game.pack.snapshot().drops
	for token in drops:
		var location: Dictionary = locations.get(token, {})
		if int(location.get("room", -2)) != room:
			continue
		var point: Vector2 = location.position
		var drop: Dictionary = drops[token]
		var item: Dictionary = Catalog.ITEMS[drop.entries[0].item] if not drop.entries.is_empty() else Catalog.ITEMS.charm
		var icon := int(item.icon)
		var destination := Rect2(point - Vector2(12, 20), Vector2(24, 24))
		if item.has("farm_icon"):
			draw_texture_rect_region(preload("res://farm/assets/crops.png"), destination, Rect2(int(item.farm_icon[0]) * 16, int(item.farm_icon[1]) * 16, 16, 16))
		else:
			draw_texture_rect_region(ICONS, destination, Rect2((icon % 10) * 24, (icon / 10) * 24, 24, 24))
		if game.player.position.distance_to(point) < 88.0:
			draw_string(font, point + Vector2(-32, -25), "G · добыча", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#ffe1a2"))

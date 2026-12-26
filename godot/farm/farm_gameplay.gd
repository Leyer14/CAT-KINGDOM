extends Node2D
## Small campaign seam:
##   farm = preload("res://farm/farm_gameplay.gd").new(); farm.game = self; add_child(farm)
##   In _on_gather_requested BEFORE ordinary resources: if farm.interact(): return
## Save/load is automatic: farm data is part of PackState. No shared main/world edits required.
const Rules = preload("res://farm/farm_rules.gd")
const FarmPanel = preload("res://farm/farm_panel.gd")
const ATLAS = preload("res://farm/assets/crops.png")
const STATION := Vector2(432, 1792)
const REACH := 35.0
var game: Node2D
var panel: Control
var selected_crop := "carrot"
var selected_plot := -1
var _minutes := 0.0
var _refresh := 0.0
var _soil: Array[Sprite2D] = []
var _plants: Array[Sprite2D] = []
var _selection: Sprite2D
var _last_snapshot: Dictionary = {}
var _cells: Array[Vector2i] = Rules.cells()

func _ready() -> void:
	name = "VillageFarm"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for cell in _cells:
		var point := Vector2(cell * 32) + Vector2(16, 16)
		_soil.append(_sprite(point, Rect2(0, 80, 16, 16), -6))
		_plants.append(_sprite(point, Rect2(0, 0, 16, 16), -3))
	_selection = _sprite(Vector2.ZERO, Rect2(32, 80, 16, 16), -2)
	_sprite(STATION, Rect2(64, 80, 16, 16), -2)
	_sprite(STATION + Vector2(22, 8), Rect2(80, 80, 16, 16), -2)
	_replace_authored_crops()
	panel = FarmPanel.new()
	panel.farm = self
	game.get_node("HUD").add_child(panel)
	panel.hide()
	game.pack.changed.connect(_state_changed)
	_state_changed()

func _sprite(point: Vector2, region: Rect2, depth: int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = ATLAS
	sprite.region_enabled = true
	sprite.region_rect = region
	sprite.position = point
	sprite.scale = Vector2(2, 2)
	sprite.z_index = depth
	add_child(sprite)
	return sprite

func _replace_authored_crops() -> void:
	# Erase only the 44 single-cell decorative crop positions, never fences, roofs
	# or collision. The authored soil and village remain untouched.
	var details := game.world.get_node_or_null("Wildwood/Details") as TileMapLayer
	if details != null:
		for cell in _cells:
			details.erase_cell(cell)

func _state_changed() -> void:
	_last_snapshot = game.pack.snapshot().farm
	var level := int(_last_snapshot.level)
	for i in range(_plants.size()):
		var plot: Dictionary = _last_snapshot.plots[i]
		var locked := i >= Rules.unlocked(level)
		_soil[i].region_rect = Rect2(48 if locked else (16 if plot.watered else 0), 80, 16, 16)
		_plants[i].visible = not locked and plot.crop != ""
		if _plants[i].visible:
			_plants[i].region_rect = Rect2(Rules.stage(plot, level) * 16, int(Rules.CROPS[plot.crop].row) * 16, 16, 16)
	if panel != null and panel.visible:
		panel.refresh()
	queue_redraw()

func _process(delta: float) -> void:
	if game.player.in_dungeon:
		selected_plot = -1
	else:
		selected_plot = nearest_plot()
	_selection.visible = selected_plot >= 0 and not game.player.in_dungeon
	if _selection.visible:
		_selection.position = plot_position(selected_plot)
	# One transaction per active second, not 60 inventory signals per frame.
	_minutes += delta * 2.0
	_refresh += delta
	if _refresh >= 1.0:
		flush_growth()
	queue_redraw()

func flush_growth() -> void:
	if _minutes > 0.0:
		# Chunk an unusually long frame without accepting unbounded public steps.
		while _minutes > 0.0:
			var step := minf(_minutes, 1440.0)
			game.pack.execute("farm_tick", {"minutes": step})
			_minutes -= step
	_refresh = 0.0

func reset_pending_time() -> void:
	_minutes = 0.0
	_refresh = 0.0
	_state_changed()

func plot_position(index: int) -> Vector2:
	return Vector2(_cells[index] * 32) + Vector2(16, 16)

func nearest_plot() -> int:
	if game.player.in_dungeon:
		return -1
	var nearest := -1
	var distance := REACH
	for i in range(_plants.size()):
		var next: float = game.player.position.distance_to(plot_position(i))
		if next < distance:
			distance = next
			nearest = i
	return nearest

func accessible() -> bool:
	if game.player.in_dungeon:
		return false
	return Rect2(144, 1736, 576, 280).has_point(game.player.position)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_H:
		if panel.visible:
			close()
		elif not get_tree().paused and accessible():
			open()
		else:
			return
		get_viewport().set_input_as_handled()

func interact() -> bool:
	if game.player.in_dungeon or get_tree().paused:
		return false
	selected_plot = nearest_plot()
	if selected_plot < 0:
		if game.player.position.distance_to(STATION) < 64.0:
			open()
			return true
		return false
	flush_growth()
	var state: Dictionary = game.pack.snapshot().farm
	var plot: Dictionary = state.plots[selected_plot]
	if selected_plot >= Rules.unlocked(int(state.level)):
		game._show_toast("Закрытая грядка · H — улучшить хозяйство")
	elif plot.crop == "":
		perform("farm_plant", {"plot": selected_plot, "crop": selected_crop})
	elif not plot.watered:
		perform("farm_water", {"plot": selected_plot})
	elif Rules.stage(plot, int(state.level)) == 3:
		perform("farm_harvest", {"plot": selected_plot})
	else:
		game._show_toast("%s · растёт · осталось %d игровых минут" % [Rules.CROPS[plot.crop].name, ceili(Rules.duration(plot.crop, int(state.level)) - float(plot.age))])
	return true

func perform(action: String, args: Dictionary = {}) -> Dictionary:
	if not accessible():
		return {"ok": false, "message": "Подойди к деревенскому хозяйству."}
	if panel.visible == false:
		flush_growth()
	var result: Dictionary = game.pack.execute(action, args)
	game._show_toast(result.message)
	if result.ok:
		game._update_hud()
		game._save_game()
	if panel.visible:
		panel.notice = result.message
		panel.refresh()
	return result

func open() -> void:
	if not accessible() or get_tree().paused:
		return
	flush_growth()
	panel.notice = ""
	panel.show()
	panel.refresh()
	get_tree().paused = true
	game.music.set_paused(true)
	panel.close_button.grab_focus()

func close() -> void:
	panel.hide()
	get_tree().paused = false
	game.music.set_paused(false)
	game._save_game()

func _draw() -> void:
	if game == null or game.player.in_dungeon or _last_snapshot.is_empty():
		return
	var font := ThemeDB.fallback_font
	if accessible():
		draw_string(font, STATION + Vector2(-48, -26), "H · хозяйство", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#ffdf9d"))
	if selected_plot < 0:
		return
	var plot: Dictionary = _last_snapshot.plots[selected_plot]
	var level := int(_last_snapshot.level)
	var text: String = "E · " + str(Rules.CROPS[selected_crop].name)
	if selected_plot >= Rules.unlocked(level):
		text = "H · открыть грядку"
	elif plot.crop != "":
		text = "E · полить" if not plot.watered else ("E · собрать" if Rules.stage(plot, level) == 3 else "Растёт · %d мин" % ceili(Rules.duration(plot.crop, level) - float(plot.age)))
	draw_string(font, plot_position(selected_plot) + Vector2(-28, -21), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#fff1c8"))

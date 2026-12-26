extends Node2D
## Public campaign seam: game + interact + save_to_config + restore_from_config.
## The integration patch adds these calls without replacing any existing system.
const Catalog = preload("res://villagers/catalog.gd")
const Ledger = preload("res://villagers/ledger.gd")
const Navigation = preload("res://villagers/navigation.gd")
const Resident = preload("res://villagers/resident.gd")
const Journal = preload("res://villagers/village_panel.gd")
var game: Node2D
var ledger := Ledger.new()
var navigation: RefCounted
var residents: Dictionary = {}
var panel: Control
var _visit_timer := 0.0
var last_restore_valid := true

func _ready() -> void:
	name = "VillageLife"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	navigation = Navigation.new(game.world, _build_workplaces())
	for id in Catalog.IDS:
		var actor := Resident.new()
		actor.identity = id
		actor.village = self
		var period: Dictionary = Catalog.schedule(id, game.game_minutes)
		actor.position = navigation.nearest(period.point)
		residents[id] = actor
		add_child(actor)
	panel = Journal.new()
	panel.village = self
	game.get_node("HUD").add_child(panel)

func _build_workplaces() -> Array[Vector2]:
	var obstacles: Array[Vector2] = []
	var texture := preload("res://villagers/art/props.png")
	for id in Catalog.IDS:
		var point: Vector2 = game.world.walk_grid.nearest_reachable(Catalog.PEOPLE[id].station + Vector2(32, 0))
		obstacles.append(point)
		var body := StaticBody2D.new()
		body.name = id.capitalize() + "Workplace"
		body.position = point
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 11.0
		shape.shape = circle
		body.add_child(shape)
		var prop := Sprite2D.new()
		prop.texture = texture
		prop.hframes = 8
		prop.frame = {"borey": 1, "leya": 4, "sova": 6}[id]
		prop.position = Vector2(0, -12)
		prop.z_index = 1
		body.add_child(prop)
		add_child(body)
		# Register physical workplaces in the world's authoritative terrain grid too.
		# Otherwise hero save repair and existing grid/physics queries would disagree.
		var cell := Vector2i((point / 16.0).floor())
		for offset: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i.ZERO]:
			game.world.walk_grid.block(cell + offset)
	game.world.walk_grid.flood_from(game.world.get_spawn_point())
	return obstacles

func _process(delta: float) -> void:
	_visit_timer += delta
	if _visit_timer < 0.5 or game.player.in_dungeon:
		return
	_visit_timer = 0.0
	for id in Catalog.LANDMARKS:
		var point: Vector2 = Catalog.LANDMARKS[id].position
		if game.player.position.distance_to(point) < 112.0 and ledger.visit(id):
			game._show_toast("В дневнике: " + str(Catalog.LANDMARKS[id].name) + " · J")
			game._save_game()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_J and not get_tree().paused:
		open("", false)
		get_viewport().set_input_as_handled()

func can_talk(id: String) -> bool:
	return residents.has(id) and not game.player.in_dungeon and game.player.position.distance_to(residents[id].position) < 80.0 and game.world.clear_terrain_between(game.player.position, residents[id].position)

func nearest() -> String:
	var best := 80.0
	var found := ""
	for id in residents:
		var distance: float = game.player.position.distance_to(residents[id].position)
		if distance < best and can_talk(id):
			best = distance
			found = id
	return found

func working(id: String) -> bool:
	return residents.has(id) and residents[id].schedule_key == "work" and residents[id].arrived

func interact() -> bool:
	if game.player.in_dungeon or get_tree().paused:
		return false
	var id := nearest()
	if id.is_empty():
		return false
	game.player.facing = (residents[id].position - game.player.position).normalized()
	game.player.play_interaction("talk")
	open(id, true)
	return true

func open(id := "", conversation := false) -> void:
	if get_tree().paused:
		return
	if conversation and not can_talk(id):
		return
	panel.talking = conversation
	if not id.is_empty():
		panel.selected = id
		residents[id].talking = true
	panel.notice = ""
	panel.topic = "intro"
	panel.show()
	panel.refresh()
	get_tree().paused = true
	game.music.set_paused(true)
	panel.close_button.grab_focus()

func close() -> void:
	panel.hide()
	for actor in residents.values():
		actor.talking = false
	get_tree().paused = false
	game.music.set_paused(false)
	game._save_game()

func perform(id: String, action: String) -> Dictionary:
	if not panel.visible or not panel.talking or not can_talk(id):
		return {"ok": false, "message": "Подойди к жителю и начни беседу клавишей E."}
	# Preserve unrelated crop growth even when this exchange's disk write fails.
	if is_instance_valid(game.farm):
		game.farm.flush_growth()
	var before := ledger.snapshot()
	var inventory: Dictionary = game.pack.snapshot()
	var old_xp: int = game.xp
	var health: int = game.player.health
	var stamina: float = game.player.stamina
	var result := ledger.transact(id, action, game.pack, {
		"day": game.game_day, "working": working(id),
		"health": health, "max_health": game.player.max_health,
		"stamina": stamina, "max_stamina": game.player.max_stamina})
	if result.ok:
		if result.has("xp"):
			game.award_xp(int(result.xp))
		if result.has("heal"):
			game.player.heal(int(result.heal))
		if result.get("rest", false):
			game.player.stamina = game.player.max_stamina
			game.player.stamina_changed.emit(game.player.stamina)
		if not game._save_game():
			ledger.restore(before)
			game.pack.restore(inventory)
			game.xp = old_xp
			game.player.health = health
			game.player.stamina = stamina
			result = {"ok": false, "message": "Не удалось сохранить обмен. Припасы и награды возвращены."}
		game._update_hud()
	return result

func save_to_config(config: ConfigFile) -> void:
	var positions: Dictionary = {}
	for id in residents:
		positions[id] = residents[id].position
	config.set_value("villagers", "ledger", ledger.snapshot())
	config.set_value("villagers", "positions", positions)

func restore_from_config(config: ConfigFile) -> void:
	ledger.reset()
	last_restore_valid = true
	if config.has_section_key("villagers", "ledger"):
		last_restore_valid = ledger.restore(config.get_value("villagers", "ledger"))
		if not last_restore_valid:
			game._show_toast("Запись о жителях повреждена: восстановлен чистый дневник. Рюкзак и кампания сохранены.")
	var saved: Variant = config.get_value("villagers", "positions", {})
	navigation.refresh()
	for id in residents:
		var actor: CharacterBody2D = residents[id]
		var period: Dictionary = Catalog.schedule(id, game.game_minutes)
		var point: Variant = saved.get(id, period.point) if saved is Dictionary else period.point
		if not point is Vector2 or not is_finite(point.x) or not is_finite(point.y) or point.x < 0 or point.y < 0 or point.x > 3200 or point.y > 3200:
			point = period.point
		# Only load repair may relocate; normal schedules always walk.
		actor.position = point if navigation.clear(point) else navigation.nearest(point)
		actor.schedule_key = ""
		actor.talking = false
		actor.stalled = 0.0
		actor.sync_schedule()
	_visit_timer = 0.0
	if panel.visible:
		panel.hide()
		get_tree().paused = false
		game.music.set_paused(false)

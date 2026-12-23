extends Node2D
const WorldScript = preload("res://scripts/world.gd")
const PlayerScript = preload("res://scripts/player.gd")
const ControlsScript = preload("res://scripts/virtual_controls.gd")
const SAVE_PATH := "user://cat_kingdom.save"
var player: KingdomPlayer
var world: KingdomWorld
var hp_label: Label
var stamina_label: Label
var resource_label: Label
var toast_label: Label
var wood := 0
var stone := 0
var berries := 0
var coins := 0
var kills := 0
var xp := 0
var toast_time := 0.0
var enemy_hit_cooldown := 0.0
func _ready() -> void:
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
	_build_hud()
	_load_game()
	_update_hud()
func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(14, 14)
	panel.custom_minimum_size = Vector2(270, 120)
	layer.add_child(panel)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	var title := Label.new()
	title.text = "CAT KINGDOM  ·  WILDWOOD"
	title.add_theme_color_override("font_color", Color("#f3d69a"))
	stack.add_child(title)
	hp_label = Label.new()
	stack.add_child(hp_label)
	stamina_label = Label.new()
	stack.add_child(stamina_label)
	resource_label = Label.new()
	stack.add_child(resource_label)
	var help := Label.new()
	help.text = "WASD / джойстик · F атака · E сбор"
	help.add_theme_font_size_override("font_size", 11)
	stack.add_child(help)
	toast_label = Label.new()
	toast_label.position = Vector2(330, 24)
	toast_label.add_theme_font_size_override("font_size", 20)
	toast_label.add_theme_color_override("font_color", Color("#fff0b8"))
	layer.add_child(toast_label)
	var controls := ControlsScript.new()
	layer.add_child(controls)
func _process(delta: float) -> void:
	toast_time = maxf(0.0, toast_time - delta)
	if toast_time == 0.0:
		toast_label.text = ""
	enemy_hit_cooldown = maxf(0.0, enemy_hit_cooldown - delta)
	if Input.is_action_just_pressed("attack"):
		player.do_attack()
	if Input.is_action_just_pressed("interact"):
		player.gather()
	_update_enemies(delta)
func _on_attack() -> void:
	var target_index := -1
	var best_distance := 72.0
	for i in range(world.enemies.size()):
		var enemy: Dictionary = world.enemies[i]
		if not enemy.alive:
			continue
		var offset: Vector2 = enemy.position - player.position
		var distance := offset.length()
		if distance < best_distance and (distance == 0.0 or player.facing.dot(offset.normalized()) > 0.05):
			target_index = i
			best_distance = distance
	if target_index >= 0:
		var enemy: Dictionary = world.enemies[target_index]
		enemy.hp -= 28
		if enemy.hp <= 0:
			enemy.alive = false
			enemy.respawn = 24.0
			kills += 1
			xp += 18
			coins += 4 if enemy.kind == "slime" else 7
			_show_toast("Победа! +XP и монеты")
		else:
			_show_toast("Попадание!")
		world.queue_redraw()
		_save_game()
	else:
		_show_toast("Удар в воздух")
	_update_hud()
func _on_gather_requested() -> void:
	var target_index := -1
	var best_distance := 64.0
	for i in range(world.resources.size()):
		var node: Dictionary = world.resources[i]
		if not node.alive:
			continue
		var distance: float = player.position.distance_to(node.position)
		if distance < best_distance:
			best_distance = distance
			target_index = i
	if target_index < 0:
		_show_toast("Подойди ближе к дереву, камню или кусту")
		return
	var node: Dictionary = world.resources[target_index]
	node.amount -= 1
	match node.kind:
		"tree":
			wood += 1
			_show_toast("Получено: древесина")
		"rock":
			stone += 1
			_show_toast("Получен: камень")
		"berry":
			berries += 1
			_show_toast("Получены: ягоды")
	if node.amount <= 0:
		node.alive = false
	world.queue_redraw()
	_update_hud()
	_save_game()
func _update_enemies(delta: float) -> void:
	for enemy in world.enemies:
		if not enemy.alive:
			continue
		var offset: Vector2 = player.position - enemy.position
		var distance := offset.length()
		if distance < 240.0 and distance > 34.0:
			enemy.position += offset.normalized() * 38.0 * delta
			world.queue_redraw()
		elif distance <= 34.0 and enemy_hit_cooldown <= 0.0:
			enemy_hit_cooldown = 1.1
			player.take_damage(7)
			_show_toast("Враг ранил тебя!")
			if player.health <= 0:
				player.health = 60
				player.position = world.get_spawn_point()
				coins = maxi(0, coins - 10)
				_show_toast("Ты потерял сознание. -10 монет")
			_save_game()
func _show_toast(message: String) -> void:
	toast_label.text = message
	toast_time = 1.7
func _update_hud(_value = null) -> void:
	if not is_instance_valid(player) or not is_instance_valid(hp_label):
		return
	hp_label.text = "❤ Здоровье: %d / %d" % [player.health, player.MAX_HEALTH]
	stamina_label.text = "⚡ Выносливость: %d / %d" % [roundi(player.stamina), roundi(player.MAX_STAMINA)]
	resource_label.text = "Дерево %d · Камень %d · Ягоды %d · 🪙 %d · Убийства %d" % [wood, stone, berries, coins, kills]
func _save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("player", "position", player.position)
	cfg.set_value("player", "health", player.health)
	cfg.set_value("inventory", "wood", wood)
	cfg.set_value("inventory", "stone", stone)
	cfg.set_value("inventory", "berries", berries)
	cfg.set_value("progress", "coins", coins)
	cfg.set_value("progress", "kills", kills)
	cfg.set_value("progress", "xp", xp)
	cfg.save(SAVE_PATH)
func _load_game() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	player.position = cfg.get_value("player", "position", player.position)
	player.health = int(cfg.get_value("player", "health", 100))
	wood = int(cfg.get_value("inventory", "wood", 0))
	stone = int(cfg.get_value("inventory", "stone", 0))
	berries = int(cfg.get_value("inventory", "berries", 0))
	coins = int(cfg.get_value("progress", "coins", 0))
	kills = int(cfg.get_value("progress", "kills", 0))
	xp = int(cfg.get_value("progress", "xp", 0))

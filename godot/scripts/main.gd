extends Node2D
const WorldScript = preload("res://scripts/world.gd")
const PlayerScript = preload("res://scripts/player.gd")
const ControlsScript = preload("res://scripts/virtual_controls.gd")
var player: KingdomPlayer
var world: KingdomWorld
var hp_label: Label
var stamina_label: Label
var resource_label: Label
var toast_label: Label
var wood := 0
var berries := 0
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
	add_child(player)
	_build_hud()
	_update_hud()
func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(14, 14)
	panel.custom_minimum_size = Vector2(250, 96)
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
	help.text = "WASD / джойстик · F атака · E действие"
	help.add_theme_font_size_override("font_size", 11)
	stack.add_child(help)
	toast_label = Label.new()
	toast_label.position = Vector2(300, 24)
	toast_label.add_theme_font_size_override("font_size", 20)
	toast_label.add_theme_color_override("font_color", Color("#fff0b8"))
	layer.add_child(toast_label)
	var controls := ControlsScript.new()
	layer.add_child(controls)
func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("attack"):
		player.do_attack()
	if Input.is_action_just_pressed("interact"):
		player.gather()
func _on_attack() -> void:
	toast_label.text = "Удар!"
	_update_hud()
func _update_hud(_value = null) -> void:
	if not is_instance_valid(player) or not is_instance_valid(hp_label):
		return
	hp_label.text = "Здоровье: %d / %d" % [player.health, player.MAX_HEALTH]
	stamina_label.text = "Выносливость: %d / %d" % [roundi(player.stamina), roundi(player.MAX_STAMINA)]
	resource_label.text = "Сборы: %d  ·  Ягоды: %d" % [wood, berries]

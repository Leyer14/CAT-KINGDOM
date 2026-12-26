extends PanelContainer
class_name KingdomArsenalStatus
## One compact survival/progression cluster. Informational regions pass clicks through.
const ICONS = preload("res://assets/arsenal/icons.png")
var game: Node
var icon: TextureRect
var level_label: Label
var weapon_label: Label
var experience: ProgressBar
var health: ProgressBar
var stamina: ProgressBar
var health_text: Label
var stamina_text: Label
var coins: Label

func _ready() -> void:
	position = Vector2(14, 14)
	custom_minimum_size = Vector2(256, 110)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#142a30f2")
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	add_theme_stylebox_override("panel", style)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 3)
	add_child(stack)
	var heading := HBoxContainer.new()
	stack.add_child(heading)
	level_label = label(heading, 12, Color("#e9ddbd"))
	level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coins = label(heading, 12, Color("#f0ce83"))
	coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var health_row := HBoxContainer.new()
	stack.add_child(health_row)
	health_text = label(health_row, 11, Color("#fff4db"))
	health_text.custom_minimum_size.x = 130
	health = meter(health_row, Color("#dc786d"), 12)
	health.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	health.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var stamina_row := HBoxContainer.new()
	stack.add_child(stamina_row)
	stamina_text = label(stamina_row, 11, Color("#d2e6d9"))
	stamina_text.custom_minimum_size.x = 130
	stamina = meter(stamina_row, Color("#79bdaf"), 7)
	stamina.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stamina.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	experience = meter(stack, Color("#dfc581"), 3)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	stack.add_child(row)
	icon = TextureRect.new()
	icon.custom_minimum_size = Vector2(22, 22)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(icon)
	weapon_label = label(row, 11, Color("#c3d3c7"))
	ignore_mouse(self)
	refresh()

func label(parent: Node, font_size: int, color: Color) -> Label:
	var result := Label.new()
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	parent.add_child(result)
	return result

func meter(parent: Node, color: Color, height: int) -> ProgressBar:
	var result := ProgressBar.new()
	result.custom_minimum_size.y = height
	result.show_percentage = false
	var back := StyleBoxFlat.new()
	back.bg_color = Color("#081c24")
	result.add_theme_stylebox_override("background", back)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	result.add_theme_stylebox_override("fill", fill)
	parent.add_child(result)
	return result

func ignore_mouse(node: Node) -> void:
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		ignore_mouse(child)

func _process(_delta: float) -> void:
	refresh()

func refresh() -> void:
	if game == null or game.arsenal == null or not is_instance_valid(game.player):
		return
	var arsenal: KingdomArsenal = game.arsenal
	var capped := arsenal.level() == arsenal.MAX_LEVEL
	level_label.text = "Ур. %d  ·  %s" % [arsenal.level(), "МАКС XP" if capped else "XP %d / %d" % [arsenal.xp_in_level(), arsenal.level_cost(arsenal.level())]]
	coins.text = "%d мон." % game.coins
	coins.tooltip_text = "Монеты"
	health.max_value = game.player.max_health
	health.value = game.player.health
	health_text.text = "Здоровье  %d / %d" % [game.player.health, game.player.max_health]
	stamina.max_value = game.player.max_stamina
	stamina.value = game.player.stamina
	stamina_text.text = "Силы  %d / %d" % [roundi(game.player.stamina), roundi(game.player.max_stamina)]
	experience.max_value = 1 if capped else arsenal.level_cost(arsenal.level())
	experience.value = 1 if capped else arsenal.xp_in_level()
	var stats := arsenal.stats()
	weapon_label.text = "%d  %s · Ранг %d" % [arsenal.IDS.find(arsenal.active_id) + 1, stats.name, stats.rank]
	var region := Rect2(arsenal.IDS.find(arsenal.active_id) * 32, 0, 32, 32)
	if icon.texture == null or (icon.texture as AtlasTexture).region != region:
		var cell := AtlasTexture.new()
		cell.atlas = ICONS
		cell.region = region
		icon.texture = cell

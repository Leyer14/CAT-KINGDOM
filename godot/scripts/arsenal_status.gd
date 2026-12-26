extends PanelContainer
class_name KingdomArsenalStatus
## Persistent, non-interactive progression strip; never consumes desktop clicks.
const ICONS = preload("res://assets/arsenal/icons.png")
var game: Node
var icon: TextureRect
var level_label: Label
var weapon_label: Label
var experience: ProgressBar

func _ready() -> void:
	position = Vector2(14, 432)
	custom_minimum_size = Vector2(244, 55)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#162b32ed")
	style.border_color = Color("#a9a17b")
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 7)
	add_child(row)
	icon = TextureRect.new()
	icon.custom_minimum_size = Vector2(32, 32)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 1)
	row.add_child(stack)
	level_label = Label.new()
	level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	level_label.add_theme_font_size_override("font_size", 11)
	level_label.add_theme_color_override("font_color", Color("#a5d9cf"))
	stack.add_child(level_label)
	weapon_label = Label.new()
	weapon_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weapon_label.add_theme_font_size_override("font_size", 11)
	weapon_label.add_theme_color_override("font_color", Color("#f1dfac"))
	stack.add_child(weapon_label)
	experience = ProgressBar.new()
	experience.mouse_filter = Control.MOUSE_FILTER_IGNORE
	experience.custom_minimum_size.y = 3
	experience.show_percentage = false
	var back := StyleBoxFlat.new()
	back.bg_color = Color("#293c46")
	experience.add_theme_stylebox_override("background", back)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#99cbaa")
	experience.add_theme_stylebox_override("fill", fill)
	stack.add_child(experience)
	refresh()

func _process(_delta: float) -> void:
	refresh()

func refresh() -> void:
	if game == null or game.arsenal == null:
		return
	var arsenal: KingdomArsenal = game.arsenal
	var capped := arsenal.level() == arsenal.MAX_LEVEL
	level_label.text = "Ур. %d  ·  %s" % [arsenal.level(), "МАКСИМУМ XP" if capped else "XP %d / %d" % [arsenal.xp_in_level(), arsenal.level_cost(arsenal.level())]]
	var stats := arsenal.stats()
	weapon_label.text = "%d  %s · Ранг %d" % [arsenal.IDS.find(arsenal.active_id) + 1, stats.name, stats.rank]
	experience.max_value = 1 if capped else arsenal.level_cost(arsenal.level())
	experience.value = 1 if capped else arsenal.xp_in_level()
	var region := Rect2(arsenal.IDS.find(arsenal.active_id) * 32, 0, 32, 32)
	# Avoid allocating a new icon texture every frame when the weapon is unchanged.
	if icon.texture == null or (icon.texture as AtlasTexture).region != region:
		var cell := AtlasTexture.new()
		cell.atlas = ICONS
		cell.region = region
		icon.texture = cell

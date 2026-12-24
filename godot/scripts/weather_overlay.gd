extends Control
class_name KingdomWeatherOverlay

var raining := false
var elapsed := 0.0
var drops: Array[Vector2] = []
const DROP_COUNT := 96
const VIEW_SIZE := Vector2(640, 360)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = -1
	var rng := RandomNumberGenerator.new()
	rng.seed = 241226
	for index in range(DROP_COUNT):
		drops.append(Vector2(rng.randf_range(0.0, VIEW_SIZE.x), rng.randf_range(0.0, VIEW_SIZE.y)))
	queue_redraw()

func set_rain_enabled(enabled: bool) -> void:
	raining = enabled
	if not raining:
		elapsed = 0.0
	queue_redraw()

func _process(delta: float) -> void:
	if not raining:
		return
	elapsed = fposmod(elapsed + delta * 215.0, VIEW_SIZE.y)
	queue_redraw()

func _draw() -> void:
	if not raining:
		return
	for drop in drops:
		var y := fposmod(drop.y + elapsed, VIEW_SIZE.y)
		var x := fposmod(drop.x + sin(elapsed * 0.008 + drop.y) * 2.5, VIEW_SIZE.x)
		draw_line(Vector2(x, y), Vector2(x - 2.0, y + 7.0), Color(0.66, 0.82, 0.90, 0.52), 1.0, true)

extends RefCounted
## Original traveller sprite library. Game rules and persistence stay in their
## existing owners; this module only supplies textures, timing and appearance data.
const IDS := ["traveller", "ranger", "herbalist", "explorer", "royal"]
const DIRECTIONS := ["down", "left", "right", "up"]
const STATES := ["idle", "walk", "dodge", "interact", "harvest", "chop", "mine", "hurt", "death", "sword", "axe", "bow", "staff"]
const NAMES := {
	"traveller": "Рыжий путешественник",
	"ranger": "Серый следопыт",
	"herbalist": "Пёстрый травник",
	"explorer": "Ночной исследователь",
	"royal": "Королевский кот"
}
const FPS := [5.0, 12.0, 40.0, 12.0, 14.0, 14.0, 14.0, 32.0, 10.0, 28.0, 16.0, 24.0, 16.0]
const SHEETS := {
	"traveller": preload("res://hero/traveller.png"),
	"ranger": preload("res://hero/ranger.png"),
	"herbalist": preload("res://hero/herbalist.png"),
	"explorer": preload("res://hero/explorer.png"),
	"royal": preload("res://hero/royal.png")
}
const PROPS := preload("res://hero/props.png")
static var _frames: Dictionary = {}

static func direction_name(direction: Vector2) -> String:
	# Four authored cardinal views with eight-way movement. Facing is retained on
	# idle; diagonals use the dominant component rather than a mirrored back.
	if absf(direction.x) > absf(direction.y):
		return "right" if direction.x > 0.0 else "left"
	return "down" if direction.y >= 0.0 else "up"

static func animation_name(state: String, direction: Vector2) -> String:
	return state + "_" + direction_name(direction)

static func frames_for(id: String) -> SpriteFrames:
	if not IDS.has(id):
		id = "traveller"
	if _frames.has(id):
		return _frames[id]
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for state_index in range(STATES.size()):
		var state: String = STATES[state_index]
		for d in range(DIRECTIONS.size()):
			var animation := state + "_" + str(DIRECTIONS[d])
			frames.add_animation(animation)
			frames.set_animation_speed(animation, FPS[state_index])
			frames.set_animation_loop(animation, state in ["idle", "walk"])
			for frame in range(8):
				var texture := AtlasTexture.new()
				texture.atlas = SHEETS[id]
				texture.region = Rect2(frame * 64, (state_index * 4 + d) * 64, 64, 64)
				frames.add_frame(animation, texture)
	# Legacy inspection names remain available for existing smoke/integration
	# consumers. Gameplay below uses the expressive named states.
	frames.add_animation("idle")
	frames.set_animation_speed("idle", FPS[0])
	for frame in range(8):
		frames.add_frame("idle", frames.get_frame_texture("idle_down", frame))
	var legacy_directions := ["up", "up", "right", "down", "down", "down", "left", "up"]
	for index in range(8):
		for prefix in ["walk", "attack"]:
			var alias := "%s_%d" % [prefix, index + 1]
			var source := ("sword" if prefix == "attack" else "walk") + "_" + str(legacy_directions[index])
			frames.add_animation(alias)
			frames.set_animation_speed(alias, frames.get_animation_speed(source))
			frames.set_animation_loop(alias, prefix == "walk")
			for frame in range(8):
				frames.add_frame(alias, frames.get_frame_texture(source, frame))
	_frames[id] = frames
	return frames

static func portrait(id: String) -> AtlasTexture:
	if not IDS.has(id):
		id = "traveller"
	var texture := AtlasTexture.new()
	texture.atlas = SHEETS[id]
	texture.region = Rect2(0, 0, 64, 64)
	return texture

static func choices(royal_unlocked: bool) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in IDS:
		result.append({
			"id": id, "name": NAMES[id], "locked": id == "royal" and not royal_unlocked,
			"portrait": portrait(id),
			"unlock_hint": "Заверши историю Лесного стража" if id == "royal" else ""
		})
	return result

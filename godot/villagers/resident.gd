extends CharacterBody2D
## Feet-positioned authored sprite. No teleport fallback: blocked routes wait and replan.
const Catalog = preload("res://villagers/catalog.gd")
var village: Node2D
var identity := ""
var sprite: AnimatedSprite2D
var tag: Label
var destination := Vector2.ZERO
var schedule_key := ""
var arrived := false
var talking := false
var path := PackedVector2Array()
var travel_distance := 0.0
var stalled := 0.0
var _retry := 0.0
var _facing := "down"
const SPEED := 58.0

func _ready() -> void:
	name = identity.capitalize()
	collision_layer = 2
	collision_mask = 1
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 9.0
	shape.shape = circle
	add_child(shape)
	sprite = AnimatedSprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = Vector2(0, -24)
	sprite.z_index = 1
	sprite.sprite_frames = _frames()
	add_child(sprite)
	sprite.play("idle_down")
	tag = Label.new()
	tag.position = Vector2(-100, -84)
	tag.size = Vector2(200, 32)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 12)
	tag.add_theme_color_override("font_color", Color(Catalog.PEOPLE[identity].color))
	tag.add_theme_color_override("font_shadow_color", Color("#1c242c"))
	tag.add_theme_constant_override("shadow_outline_size", 4)
	add_child(tag)

func _frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var texture := load("res://villagers/art/" + identity + ".png") as Texture2D
	for direction in ["down", "left", "right", "up"]:
		var row := ["down", "left", "right", "up"].find(direction)
		for action in ["idle", "walk", "work"]:
			var animation: String = action + "_" + direction
			frames.add_animation(animation)
			frames.set_animation_speed(animation, 7.0 if action == "walk" else 3.5)
			var columns: Array = [0] if action == "idle" else ([1, 2, 3, 4] if action == "walk" else [5, 6, 7])
			for column in columns:
				var atlas := AtlasTexture.new()
				atlas.atlas = texture
				atlas.region = Rect2(column * 64, row * 64, 64, 64)
				frames.add_frame(animation, atlas)
	return frames

func sync_schedule() -> void:
	var next: Dictionary = Catalog.schedule(identity, village.game.game_minutes)
	if schedule_key == next.key:
		return
	schedule_key = next.key
	destination = village.navigation.nearest(next.point)
	path = village.navigation.route(position, destination)
	arrived = false
	_retry = 0.0

func _physics_process(delta: float) -> void:
	visible = not village.game.player.in_dungeon
	sync_schedule()
	_retry -= delta
	if talking:
		var toward: Vector2 = village.game.player.position - position
		face(toward)
		animate("idle")
		return
	if position.distance_to(destination) < 5:
		arrived = true
		animate("work" if schedule_key == "work" else "idle")
	else:
		arrived = false
		while not path.is_empty() and position.distance_to(path[0]) < 2.0:
			path.remove_at(0)
		if path.is_empty() and _retry <= 0.0:
			path = village.navigation.route(position, destination)
			_retry = 2.0
		if not path.is_empty():
			var motion := (path[0] - position).limit_length(SPEED * delta)
			if village.navigation.clear(position + motion):
				var old := position
				velocity = motion / maxf(delta, 0.001)
				move_and_slide()
				# Physics is the final authority (walls, harvestables and the hero).
				if not village.navigation.clear(position):
					position = old
				var moved := old.distance_to(position)
				travel_distance += moved
				stalled = stalled + delta if moved < 0.05 else 0.0
				face(motion)
				animate("walk" if moved > 0.05 else "idle")
			else:
				stalled += delta
				animate("idle")
			if stalled > 1.5 and _retry <= 0.0:
				path = village.navigation.route(position, destination)
				stalled = 0.0
				_retry = 2.0
		else:
			animate("idle")
	var close: bool = village.game.player.position.distance_to(position) < 230.0
	tag.visible = close
	var state: Dictionary = village.ledger.person(identity)
	tag.text = str(Catalog.PEOPLE[identity].name).to_upper() + ("  · !" if int(state.stage) < 2 else "")
	if close and village.nearest() == identity:
		tag.text += "\nE · поговорить"

func face(direction: Vector2) -> void:
	if direction.length() < 0.01:
		return
	_facing = ("right" if direction.x > 0 else "left") if absf(direction.x) > absf(direction.y) else ("down" if direction.y > 0 else "up")

func animate(action: String) -> void:
	sprite.play(action + "_" + _facing)

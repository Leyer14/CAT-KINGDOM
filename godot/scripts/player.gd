extends CharacterBody2D
class_name KingdomPlayer
signal health_changed(value: int)
signal stamina_changed(value: float)
signal attacked
signal gather_requested
const SPEED := 190.0
const MAX_HEALTH := 100
const MAX_STAMINA := 100.0
var health := MAX_HEALTH
var stamina := MAX_STAMINA
var facing := Vector2.DOWN
var attack_timer := 0.0
var dodge_timer := 0.0
var dodge_cooldown := 0.0
var invulnerable_timer := 0.0
var walk_phase := 0.0
var gathered := 0
var in_dungeon := false
var hero_sprite: AnimatedSprite2D
var camera: Camera2D
var _camera_dungeon_state := false
func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	var shape := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = 10
	capsule.height = 22
	shape.shape = capsule
	add_child(shape)
	_setup_animated_cat()
	camera = Camera2D.new()
	camera.name = "PlayerCamera"
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 10.0
	camera.zoom = Vector2(1.28, 1.28)
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = 3200
	camera.limit_bottom = 3200
	add_child(camera)
func _setup_animated_cat() -> void:
	var sprite_frames := SpriteFrames.new()
	if sprite_frames.has_animation("default"):
		sprite_frames.remove_animation("default")
	sprite_frames.add_animation("idle")
	sprite_frames.set_animation_loop("idle", true)
	sprite_frames.set_animation_speed("idle", 1.0)
	var idle_texture := load("res://assets/vendor/skristi/64x64/top-down/walk_5.png") as Texture2D
	if idle_texture == null:
		push_warning("Top-down cat sprite pack is missing; using the original fallback cat.")
		return
	var idle_frame := AtlasTexture.new()
	idle_frame.atlas = idle_texture
	idle_frame.region = Rect2(0, 0, 64, 64)
	sprite_frames.add_frame("idle", idle_frame)
	for direction_index in range(1, 9):
		var walk_path := "res://assets/vendor/skristi/64x64/top-down/walk_%d.png" % direction_index
		var walk_texture := load(walk_path) as Texture2D
		if walk_texture == null:
			continue
		var walk_name := "walk_%d" % direction_index
		sprite_frames.add_animation(walk_name)
		sprite_frames.set_animation_loop(walk_name, true)
		sprite_frames.set_animation_speed(walk_name, 10.0)
		for frame_index in range(8):
			var frame := AtlasTexture.new()
			frame.atlas = walk_texture
			frame.region = Rect2(frame_index * 64, 0, 64, 64)
			sprite_frames.add_frame(walk_name, frame)
		var attack_path := "res://assets/vendor/skristi/64x64/top-down/attack_%d.png" % direction_index
		var attack_texture := load(attack_path) as Texture2D
		if attack_texture != null:
			var attack_name := "attack_%d" % direction_index
			sprite_frames.add_animation(attack_name)
			sprite_frames.set_animation_loop(attack_name, false)
			sprite_frames.set_animation_speed(attack_name, 14.0)
			for frame_index in range(4):
				var attack_frame := AtlasTexture.new()
				attack_frame.atlas = attack_texture
				attack_frame.region = Rect2(frame_index * 64, 0, 64, 64)
				sprite_frames.add_frame(attack_name, attack_frame)
	hero_sprite = AnimatedSprite2D.new()
	hero_sprite.name = "AnimatedCat"
	hero_sprite.sprite_frames = sprite_frames
	hero_sprite.scale = Vector2(0.74, 0.74)
	hero_sprite.position = Vector2(0, -8)
	hero_sprite.z_index = 1
	hero_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(hero_sprite)
	hero_sprite.play("idle")
func _direction_index(direction: Vector2) -> int:
	var octant := int(round(atan2(direction.y, direction.x) / (PI / 4.0)))
	return posmod(octant + 2, 8) + 1
func _physics_process(delta: float) -> void:
	dodge_cooldown = maxf(0.0, dodge_cooldown - delta)
	invulnerable_timer = maxf(0.0, invulnerable_timer - delta)
	if Input.is_action_just_pressed("dodge"):
		do_dodge()
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var controls := get_tree().get_first_node_in_group("virtual_controls")
	if controls and controls.has_method("get_move_vector"):
		var touch: Vector2 = controls.get_move_vector()
		if touch.length() > 0.12:
			direction = touch
	if direction.length() > 0.12:
		facing = direction.normalized()
		walk_phase += delta * (18.0 if dodge_timer > 0.0 else 11.0)
	if dodge_timer > 0.0:
		velocity = facing * 460.0
		dodge_timer = maxf(0.0, dodge_timer - delta)
	else:
		velocity = direction.normalized() * SPEED
	move_and_slide()
	if in_dungeon:
		position.x = clampf(position.x, 3450, 4070)
		position.y = clampf(position.y, 280, 744)
	else:
		position.x = clampf(position.x, 20, 3180)
		position.y = clampf(position.y, 20, 3180)
	_update_camera_region()
	attack_timer = maxf(0.0, attack_timer - delta)
	stamina = minf(MAX_STAMINA, stamina + delta * 7.0)
	_update_cat_animation(direction)
	queue_redraw()
func _update_camera_region() -> void:
	if camera == null or _camera_dungeon_state == in_dungeon:
		return
	_camera_dungeon_state = in_dungeon
	camera.limit_left = 3200 if in_dungeon else 0
	camera.limit_right = 6400 if in_dungeon else 3200
	camera.limit_top = 0
	camera.limit_bottom = 3200

func face_towards(world_position: Vector2) -> void:
	var aim := world_position - global_position
	if aim.length() > 8.0:
		facing = aim.normalized()
		_update_cat_animation(Vector2.ZERO)

func _update_cat_animation(direction: Vector2) -> void:
	if hero_sprite == null:
		return
	var index := _direction_index(facing)
	if attack_timer > 0.0:
		var attack_name := "attack_%d" % index
		if hero_sprite.sprite_frames.has_animation(attack_name) and not String(hero_sprite.animation).begins_with("attack_"):
			hero_sprite.play(attack_name)
	elif direction.length() > 0.12:
		var walk_name := "walk_%d" % index
		if hero_sprite.sprite_frames.has_animation(walk_name) and hero_sprite.animation != walk_name:
			hero_sprite.play(walk_name)
	else:
		if hero_sprite.animation != "idle":
			hero_sprite.play("idle")
func do_dodge() -> void:
	if dodge_cooldown > 0.0 or stamina < 18.0:
		return
	if velocity.length() > 1.0:
		facing = velocity.normalized()
	stamina -= 18.0
	dodge_timer = 0.2
	dodge_cooldown = 1.0
	invulnerable_timer = 0.34
	stamina_changed.emit(stamina)
	queue_redraw()
func do_attack() -> void:
	if attack_timer > 0.0 or stamina < 12.0:
		return
	attack_timer = 0.42
	stamina -= 12.0
	stamina_changed.emit(stamina)
	attacked.emit()
	if hero_sprite != null:
		var attack_name := "attack_%d" % _direction_index(facing)
		if hero_sprite.sprite_frames.has_animation(attack_name):
			hero_sprite.play(attack_name)
	queue_redraw()
func gather() -> void:
	# Interaction is free until the game confirms that a resource was harvested.
	# This keeps doors, NPCs, fishing and farm actions usable at low stamina.
	gather_requested.emit()

func spend_stamina(amount: float) -> bool:
	if amount <= 0.0:
		return true
	if stamina < amount:
		return false
	stamina = maxf(0.0, stamina - amount)
	stamina_changed.emit(stamina)
	queue_redraw()
	return true
func take_damage(amount: int) -> void:
	health = maxi(0, health - amount)
	health_changed.emit(health)
func heal(amount: int) -> void:
	health = mini(MAX_HEALTH, health + amount)
	health_changed.emit(health)
func _draw() -> void:
	draw_circle(Vector2(0, 11), 13, Color("#263b2b88"))
	if hero_sprite != null:
		return
	var bob := sin(walk_phase) * 2.0 if velocity.length() > 1.0 else 0.0
	draw_rect(Rect2(-11, -5 + bob, 22, 23), Color("#8c512e"))
	draw_rect(Rect2(-9, -8 + bob, 18, 22), Color("#dc914d"))
	draw_colored_polygon(PackedVector2Array([Vector2(-10, -9 + bob), Vector2(-9, -21 + bob), Vector2(-1, -12 + bob)]), Color("#d88947"))
	draw_colored_polygon(PackedVector2Array([Vector2(10, -9 + bob), Vector2(9, -21 + bob), Vector2(1, -12 + bob)]), Color("#d88947"))
	draw_rect(Rect2(-8, -15 + bob, 16, 14), Color("#e9a45d"))
	draw_rect(Rect2(-5, -7 + bob, 10, 5), Color("#f2dfc0"))
	draw_rect(Rect2(-6, -12 + bob, 3, 3), Color("#282326"))
	draw_rect(Rect2(3, -12 + bob, 3, 3), Color("#282326"))
	draw_rect(Rect2(-9, 2 + bob, 18, 4), Color("#456b4b"))
	draw_rect(Rect2(-2, 3 + bob, 4, 3), Color("#e7c47b"))
	draw_arc(Vector2(-11, 7 + bob), 8, -2.4, 1.2, 12, Color("#c8783e"), 4.0)

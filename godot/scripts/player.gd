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
var in_interior := false
var dungeon_floor := 1
var hero_sprite: AnimatedSprite2D
var camera: Camera2D
var _camera_dungeon_state := false
var _camera_interior_state := false
var _last_stamina_display := -1
var is_sprinting := false
var _current_appearance_asset := "res://assets/humanoid_cat.svg"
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
	camera.zoom = Vector2.ONE
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = 3200
	camera.limit_bottom = 3200
	add_child(camera)
func _setup_animated_cat() -> void:
	var sprite_sheet := load(_current_appearance_asset) as Texture2D
	if sprite_sheet == null:
		push_error("Original CAT KINGDOM humanoid cat sprite sheet is missing.")
		return
	hero_sprite = AnimatedSprite2D.new()
	hero_sprite.name = "AnimatedCat"
	hero_sprite.sprite_frames = _create_cat_sprite_frames(sprite_sheet)
	hero_sprite.scale = Vector2.ONE
	hero_sprite.position = Vector2(0, -24)
	hero_sprite.z_index = 1
	hero_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(hero_sprite)
	hero_sprite.play("idle_5")

func _create_cat_sprite_frames(sprite_sheet: Texture2D) -> SpriteFrames:
	var sprite_frames := SpriteFrames.new()
	if sprite_frames.has_animation("default"):
		sprite_frames.remove_animation("default")
	var direction_rows: Array[int] = [2, 2, 1, 0, 0, 0, 3, 2]
	for direction_index in range(1, 9):
		var row: int = direction_rows[direction_index - 1]
		var idle_name := "idle_%d" % direction_index
		sprite_frames.add_animation(idle_name)
		sprite_frames.set_animation_loop(idle_name, true)
		sprite_frames.set_animation_speed(idle_name, 2.2)
		for frame_index in range(4):
			var idle_frame := AtlasTexture.new()
			idle_frame.atlas = sprite_sheet
			idle_frame.region = Rect2(frame_index * 32, row * 48, 32, 48)
			sprite_frames.add_frame(idle_name, idle_frame)

		var walk_name := "walk_%d" % direction_index
		sprite_frames.add_animation(walk_name)
		sprite_frames.set_animation_loop(walk_name, true)
		sprite_frames.set_animation_speed(walk_name, 9.0)

		var run_name := "run_%d" % direction_index
		sprite_frames.add_animation(run_name)
		sprite_frames.set_animation_loop(run_name, true)
		sprite_frames.set_animation_speed(run_name, 13.0)

		var attack_name := "attack_%d" % direction_index
		sprite_frames.add_animation(attack_name)
		sprite_frames.set_animation_loop(attack_name, false)
		sprite_frames.set_animation_speed(attack_name, 15.0)

		for frame_index in range(4):
			var walk_frame := AtlasTexture.new()
			walk_frame.atlas = sprite_sheet
			walk_frame.region = Rect2((frame_index + 4) * 32, row * 48, 32, 48)
			sprite_frames.add_frame(walk_name, walk_frame)

			var run_frame := AtlasTexture.new()
			run_frame.atlas = sprite_sheet
			run_frame.region = Rect2((frame_index + 4) * 32, row * 48, 32, 48)
			sprite_frames.add_frame(run_name, run_frame)

			var attack_frame := AtlasTexture.new()
			attack_frame.atlas = sprite_sheet
			attack_frame.region = Rect2((frame_index + 8) * 32, row * 48, 32, 48)
			sprite_frames.add_frame(attack_name, attack_frame)

	sprite_frames.add_animation("idle")
	sprite_frames.set_animation_loop("idle", true)
	sprite_frames.set_animation_speed("idle", 2.2)
	for frame_index in range(4):
		var default_idle := AtlasTexture.new()
		default_idle.atlas = sprite_sheet
		default_idle.region = Rect2(frame_index * 32, 0, 32, 48)
		sprite_frames.add_frame("idle", default_idle)
	return sprite_frames

func apply_appearance(appearance: Dictionary) -> void:
	if hero_sprite == null:
		return
	var raw_options := FileAccess.get_file_as_string("res://data/character_options.json")
	var parsed: Variant = JSON.parse_string(raw_options)
	if not parsed is Dictionary:
		push_warning("Character appearance data is unavailable; using the default look.")
		return
	var coat := _find_appearance_option(parsed, "coats", String(appearance.get("coat", "ginger")))
	var outfit := _find_appearance_option(parsed, "outfits", String(appearance.get("outfit", "traveler")))
	var eyes := _find_appearance_option(parsed, "eyes", String(appearance.get("eyes", "amber")))
	var pattern := _find_appearance_option(parsed, "patterns", String(appearance.get("pattern", "tabby")))
	var features := _find_appearance_option(parsed, "features", String(appearance.get("features", "classic_long")))
	var appearance_asset := String(features.get("asset", "res://assets/humanoid_cat.svg"))
	if appearance_asset != _current_appearance_asset:
		var variant_sheet := load(appearance_asset) as Texture2D
		if variant_sheet != null:
			hero_sprite.sprite_frames = _create_cat_sprite_frames(variant_sheet)
			_current_appearance_asset = appearance_asset
			hero_sprite.play("idle_5")
	var shader := load("res://assets/shaders/cat_person.gdshader") as Shader
	if shader == null:
		push_error("CAT KINGDOM character shader is missing.")
		return
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("fur_base", Color(String(coat.get("base", "#C9854D"))))
	material.set_shader_parameter("fur_light", Color(String(coat.get("light", "#E0A36A"))))
	material.set_shader_parameter("fur_shadow", Color(String(coat.get("shadow", "#945A38"))))
	material.set_shader_parameter("cloth_base", Color(String(outfit.get("primary", "#2F7774"))))
	material.set_shader_parameter("cloth_light", Color(String(outfit.get("light", "#55A09A"))))
	material.set_shader_parameter("cloth_shadow", Color(String(outfit.get("shadow", "#245B59"))))
	material.set_shader_parameter("eye_tint", Color(String(eyes.get("color", "#D8A34D"))))
	material.set_shader_parameter("pattern_id", float(pattern.get("shader_id", 0)))
	material.set_shader_parameter("feature_id", float(features.get("shader_id", 0)))
	hero_sprite.material = material

func _find_appearance_option(data: Dictionary, group: String, option_id: String) -> Dictionary:
	var values: Variant = data.get(group, [])
	if values is Array:
		for value in values:
			if value is Dictionary and String(value.get("id", "")) == option_id:
				return value
		if not values.is_empty() and values[0] is Dictionary:
			return values[0]
	return {}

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
	var sprinting := Input.is_action_pressed("sprint") and direction.length() > 0.12 and stamina > 0.0 and dodge_timer <= 0.0
	is_sprinting = sprinting
	if dodge_timer > 0.0:
		velocity = facing * 460.0
		dodge_timer = maxf(0.0, dodge_timer - delta)
	else:
		velocity = direction.normalized() * (SPEED * 1.48 if sprinting else SPEED)
	move_and_slide()
	if in_interior:
		position.x = clampf(position.x, 26, 614)
		position.y = clampf(position.y, 28, 330)
	elif in_dungeon:
		position.x = clampf(position.x, 3450, 4850)
		position.y = clampf(position.y, 280, 744)
	else:
		position.x = clampf(position.x, 20, 3180)
		position.y = clampf(position.y, 20, 3180)
	_update_camera_region()
	attack_timer = maxf(0.0, attack_timer - delta)
	if sprinting:
		stamina = maxf(0.0, stamina - delta * 8.0)
	else:
		stamina = minf(MAX_STAMINA, stamina + delta * 7.0)
	var stamina_display := roundi(stamina)
	if stamina_display != _last_stamina_display:
		_last_stamina_display = stamina_display
		stamina_changed.emit(stamina)
	_update_cat_animation(direction)
	queue_redraw()
func _update_camera_region() -> void:
	if camera == null:
		return
	if _camera_dungeon_state == in_dungeon and _camera_interior_state == in_interior:
		return
	_camera_dungeon_state = in_dungeon
	_camera_interior_state = in_interior
	if in_interior:
		camera.limit_left = 0
		camera.limit_top = 0
		camera.limit_right = 640
		camera.limit_bottom = 360
	elif in_dungeon:
		camera.limit_left = 3200
		camera.limit_right = 5056
		camera.limit_top = 0
		camera.limit_bottom = 3200
	else:
		camera.limit_left = 0
		camera.limit_right = 3200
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
		if hero_sprite.sprite_frames.has_animation(attack_name) and hero_sprite.animation != attack_name:
			hero_sprite.play(attack_name)
	elif direction.length() > 0.12:
		var walk_name := "walk_%d" % index
		var run_name := "run_%d" % index
		var desired_animation := run_name if is_sprinting else walk_name
		if hero_sprite.sprite_frames.has_animation(desired_animation) and hero_sprite.animation != desired_animation:
			hero_sprite.play(desired_animation)
	else:
		var idle_name := "idle_%d" % index
		if hero_sprite.sprite_frames.has_animation(idle_name) and hero_sprite.animation != idle_name:
			hero_sprite.play(idle_name)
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

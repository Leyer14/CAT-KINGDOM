extends CharacterBody2D
class_name KingdomPlayer
signal health_changed(value: int)
signal stamina_changed(value: float)
signal attacked
signal gather_requested
signal appearance_changed(id: String)
const HeroArt = preload("res://hero/hero_visuals.gd")
const SPEED := 190.0
const RUN_SPEED := 285.0
var is_sprinting := false
const MAX_HEALTH := 100
const MAX_STAMINA := 100.0
var max_health := MAX_HEALTH
var max_stamina := MAX_STAMINA
var equipment_armor_bonus := 0
var armor := 0
var critical_chance := 0.05
var attack_profile: Dictionary = {}
var pose_timer := 0.0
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
var dungeon_bounds := Rect2(3328, 192, 960, 640)
var hero_sprite: AnimatedSprite2D
var camera: Camera2D
var appearance_id := "traveller"
var royal_unlocked := false
var visual_action := ""
var visual_timer := 0.0
var visual_duration := 0.0
var _prop: Sprite2D

func _ready() -> void:
	# This feature owns its input without changing the project-wide map. Honor
	# an existing/rebound action; register the desktop default only once.
	if not InputMap.has_action("sprint"):
		InputMap.add_action("sprint")
		var shift := InputEventKey.new()
		shift.physical_keycode = KEY_SHIFT
		InputMap.action_add_event("sprint", shift)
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
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 6.0
	camera.limit_top = 0
	camera.limit_bottom = 3200
	add_child(camera)

func _setup_animated_cat() -> void:
	hero_sprite = AnimatedSprite2D.new()
	hero_sprite.name = "AnimatedCat"
	hero_sprite.sprite_frames = HeroArt.frames_for(appearance_id)
	hero_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hero_sprite.position = Vector2(0, -10)
	hero_sprite.z_index = 1
	add_child(hero_sprite)
	hero_sprite.play("idle_down")
	_prop = Sprite2D.new()
	_prop.name = "TravellerProp"
	_prop.texture = HeroArt.PROPS
	_prop.hframes = 4
	_prop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_prop.z_index = 2
	_prop.visible = false
	add_child(_prop)

## No persistence here: the game owns loading, saving and story unlock events.
## An unknown/locked id fails without changing the current look or combat stats.
func set_appearance(id: String) -> bool:
	if not HeroArt.IDS.has(id) or (id == "royal" and not royal_unlocked):
		return false
	appearance_id = id
	if is_instance_valid(hero_sprite):
		var animation := hero_sprite.animation
		var frame := hero_sprite.frame
		var progress := hero_sprite.frame_progress
		hero_sprite.sprite_frames = HeroArt.frames_for(id)
		hero_sprite.play(animation)
		hero_sprite.set_frame_and_progress(frame, progress)
	appearance_changed.emit(id)
	return true

func set_royal_unlocked(value: bool) -> void:
	royal_unlocked = value
	if not value and appearance_id == "royal":
		set_appearance("traveller")

func available_appearances() -> Array[Dictionary]:
	return HeroArt.choices(royal_unlocked)

func appearance_portrait(id: String) -> Texture2D:
	return HeroArt.portrait(id)

## Call after restoring a campaign/checkpoint. This only clears transient art;
## the existing game remains responsible for combat timers and character stats.
func reset_visual_state() -> void:
	is_sprinting = false
	visual_action = ""
	visual_timer = 0.0
	visual_duration = 0.0
	_play_animation("idle", 0.0, true)
	_update_prop()

func _direction_index(direction: Vector2) -> int:
	var octant := int(round(atan2(direction.y, direction.x) / (PI / 4.0)))
	return posmod(octant + 2, 8) + 1

func _physics_process(delta: float) -> void:
	is_sprinting = false
	dodge_cooldown = maxf(0.0, dodge_cooldown - delta)
	invulnerable_timer = maxf(0.0, invulnerable_timer - delta)
	visual_timer = maxf(0.0, visual_timer - delta)
	if visual_timer <= 0.0 and health > 0:
		visual_action = ""
	# The campaign can respawn immediately; the collapse still plays in full.
	# A truly dead player holds its last pose rather than walking in place.
	if health <= 0 or (visual_action == "death" and visual_timer > 0.0):
		velocity = Vector2.ZERO
		attack_timer = maxf(0.0, attack_timer - delta)
		pose_timer = maxf(0.0, pose_timer - delta)
		_update_cat_animation(Vector2.ZERO)
		sync_camera_bounds()
		queue_redraw()
		return
	if Input.is_action_just_pressed("dodge"):
		do_dodge()
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var controls := get_tree().get_first_node_in_group("virtual_controls")
	if controls and controls.has_method("get_move_vector"):
		var touch: Vector2 = controls.get_move_vector()
		if touch.length() > 0.12:
			direction = touch
	if direction.length() > 0.12 and pose_timer <= 0.0 and visual_timer <= 0.0:
		facing = direction.normalized()
		walk_phase += delta * (18.0 if dodge_timer > 0.0 else 11.0)
	if dodge_timer > 0.0:
		velocity = facing * 460.0
		dodge_timer = maxf(0.0, dodge_timer - delta)
	else:
		# Hold, do not toggle: Shift can precede movement and releasing either
		# immediately returns to walk/idle. Combat and tools retain their own
		# authoritative timings, stamina and movement speed.
		is_sprinting = direction.length() > 0.12 and Input.is_action_pressed("sprint") and pose_timer <= 0.0 and visual_timer <= 0.0
		velocity = direction.normalized() * (RUN_SPEED if is_sprinting else SPEED)
	move_and_slide()
	sync_camera_bounds()
	if in_dungeon:
		position.x = clampf(position.x, dungeon_bounds.position.x + 42, dungeon_bounds.end.x - 42)
		position.y = clampf(position.y, dungeon_bounds.position.y + 75, dungeon_bounds.end.y - 42)
	else:
		position.x = clampf(position.x, 20, 3180)
		position.y = clampf(position.y, 20, 3180)
	attack_timer = maxf(0.0, attack_timer - delta)
	pose_timer = maxf(0.0, pose_timer - delta)
	stamina = minf(max_stamina, stamina + delta * 7.0)
	_update_cat_animation(direction)
	queue_redraw()

func sync_camera_bounds() -> void:
	camera.limit_left = int(dungeon_bounds.position.x) if in_dungeon else 0
	camera.limit_right = int(dungeon_bounds.end.x) if in_dungeon else 3200
	camera.limit_top = int(dungeon_bounds.position.y) if in_dungeon else 0
	camera.limit_bottom = int(dungeon_bounds.end.y) if in_dungeon else 3200

func _play_animation(state: String, duration: float = 0.0, restart: bool = false) -> void:
	if hero_sprite == null:
		return
	var animation := HeroArt.animation_name(state, facing)
	hero_sprite.speed_scale = 1.0
	if duration > 0.0:
		hero_sprite.speed_scale = 8.0 / (hero_sprite.sprite_frames.get_animation_speed(animation) * maxf(0.05, duration))
	if restart or hero_sprite.animation != animation:
		hero_sprite.stop()
		hero_sprite.play(animation)

func _update_cat_animation(direction: Vector2) -> void:
	if hero_sprite == null:
		return
	if health <= 0 or (visual_action == "death" and visual_timer > 0.0):
		_play_animation("death", 0.8)
	elif visual_action == "hurt" and visual_timer > 0.0:
		_play_animation("hurt", visual_duration)
	elif dodge_timer > 0.0:
		_play_animation("dodge", 0.2)
	elif pose_timer > 0.0:
		var state := str(attack_profile.get("id", "sword"))
		_play_animation(state if state in ["sword", "axe", "bow", "staff"] else "sword", float(attack_profile.get("duration", 0.28)))
	elif visual_timer > 0.0 and not visual_action.is_empty():
		_play_animation(visual_action, visual_duration)
	elif direction.length() > 0.12:
		_play_animation("run" if is_sprinting else "walk")
	else:
		_play_animation("idle")
	_update_prop()

## Cosmetic-only hook for contextual harvesting, talking, chests and campfires.
## Does not spend stamina, grant loot, emit gather_requested or alter attack timing.
func play_interaction(kind: String = "interact", duration: float = 0.55) -> void:
	if health <= 0 or visual_action == "death":
		return
	var aliases := {"tree": "chop", "rock": "mine", "crystal": "mine", "berry": "harvest", "herb": "harvest", "talk": "interact", "chest": "interact", "campfire": "interact"}
	var state := str(aliases.get(kind, kind))
	if state not in ["interact", "harvest", "chop", "mine"]:
		state = "interact"
	_begin_visual(state, duration)

func _begin_visual(state: String, duration: float) -> void:
	visual_action = state
	visual_duration = maxf(0.05, duration)
	visual_timer = visual_duration
	_play_animation(state, visual_duration, true)
	_update_prop()

func _update_prop() -> void:
	if _prop == null:
		return
	_prop.visible = visual_timer > 0.0 and visual_action in ["interact", "harvest", "chop", "mine"] and dodge_timer <= 0.0 and pose_timer <= 0.0
	if not _prop.visible:
		return
	var progress := clampf(1.0 - visual_timer / visual_duration, 0.0, 1.0)
	_prop.frame = {"chop": 0, "mine": 1, "harvest": 2, "interact": 3}.get(visual_action, 3)
	_prop.position = Vector2(0, -8) + facing * 17
	_prop.rotation = facing.angle() + (-1.4 + sin(progress * PI) * 2.2 if visual_action in ["chop", "mine"] else -0.4)
	_prop.z_index = 0 if facing.y < -0.2 else 2
	if visual_action in ["harvest", "interact"]:
		_prop.position.y -= sin(progress * PI) * 7
		_prop.rotation = 0

func do_dodge() -> void:
	if health <= 0 or visual_action == "death" or dodge_cooldown > 0.0 or stamina < 18.0:
		return
	if velocity.length() > 1.0:
		facing = velocity.normalized()
	stamina -= 18.0
	dodge_timer = 0.2
	dodge_cooldown = 1.0
	invulnerable_timer = 0.34
	visual_action = ""
	visual_timer = 0.0
	_play_animation("dodge", 0.2, true)
	_update_prop()
	stamina_changed.emit(stamina)
	queue_redraw()

func do_attack() -> void:
	if get_tree().paused or health <= 0 or visual_action == "death" or attack_timer > 0.0 or dodge_timer > 0.0 or stamina < float(attack_profile.get("stamina", 12.0)):
		return
	attack_timer = float(attack_profile.get("cooldown", 0.42))
	pose_timer = float(attack_profile.get("duration", 0.28))
	stamina -= float(attack_profile.get("stamina", 12.0))
	visual_action = ""
	visual_timer = 0.0
	var state := str(attack_profile.get("id", "sword"))
	_play_animation(state if state in ["sword", "axe", "bow", "staff"] else "sword", pose_timer, true)
	_update_prop()
	stamina_changed.emit(stamina)
	attacked.emit()
	queue_redraw()

func gather() -> void:
	if health <= 0 or visual_action == "death" or stamina < 8.0:
		return
	stamina -= 8.0
	play_interaction()
	stamina_changed.emit(stamina)
	gather_requested.emit()

func take_damage(amount: int) -> void:
	health = maxi(0, health - maxi(1, amount - armor))
	_begin_visual("death" if health <= 0 else "hurt", 0.8 if health <= 0 else 0.25)
	health_changed.emit(health)

func heal(amount: int) -> void:
	health = mini(max_health, health + amount)
	health_changed.emit(health)

func _draw() -> void:
	# Shadow only. The hero and every action are always textured pixel art.
	draw_circle(Vector2(0, 11), 13, Color("#263b2b88"))

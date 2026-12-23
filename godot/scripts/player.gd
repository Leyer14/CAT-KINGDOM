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
var walk_phase := 0.0
var gathered := 0
func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	var shape := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = 10
	capsule.height = 22
	shape.shape = capsule
	add_child(shape)
	var camera := Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 6.0
	add_child(camera)
func _physics_process(delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var controls := get_tree().get_first_node_in_group("virtual_controls")
	if controls and controls.has_method("get_move_vector"):
		var touch: Vector2 = controls.get_move_vector()
		if touch.length() > 0.12:
			direction = touch
	velocity = direction.normalized() * SPEED
	if direction.length() > 0.12:
		facing = direction.normalized()
		walk_phase += delta * 11.0
	else:
		walk_phase = move_toward(walk_phase, 0.0, delta * 8.0)
	move_and_slide()
	position.x = clampf(position.x, 20, 3180)
	position.y = clampf(position.y, 20, 2380)
	attack_timer = maxf(0.0, attack_timer - delta)
	stamina = minf(MAX_STAMINA, stamina + delta * 7.0)
	queue_redraw()
func do_attack() -> void:
	if attack_timer > 0.0 or stamina < 12.0:
		return
	attack_timer = 0.42
	stamina -= 12.0
	stamina_changed.emit(stamina)
	attacked.emit()
	queue_redraw()
func gather() -> void:
	if stamina < 8.0:
		return
	stamina -= 8.0
	stamina_changed.emit(stamina)
	gather_requested.emit()
func take_damage(amount: int) -> void:
	health = maxi(0, health - amount)
	health_changed.emit(health)
func heal(amount: int) -> void:
	health = mini(MAX_HEALTH, health + amount)
	health_changed.emit(health)
func _draw() -> void:
	var bob := sin(walk_phase) * 2.0 if velocity.length() > 1.0 else 0.0
	draw_circle(Vector2(0, 11), 13, Color("#263b2b88"))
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
	if attack_timer > 0.22:
		var tip := facing.rotated(-0.65) * 42
		draw_line(facing * 12, tip, Color("#fff0b0"), 5.0)
		draw_line(facing * 12, tip, Color("#f0c66f"), 2.0)

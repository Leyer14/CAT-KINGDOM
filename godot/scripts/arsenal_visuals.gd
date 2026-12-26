extends Node2D
class_name KingdomArsenalVisuals
## Only textured nearest-neighbour pixel sprites; gameplay remains in combat.gd.
const ICONS = preload("res://assets/arsenal/icons.png")
const WEAPONS = preload("res://assets/arsenal/weapon_frames.png")
const EFFECTS = preload("res://assets/arsenal/effects.png")
const SHOTS = preload("res://assets/arsenal/projectiles.png")
var game: Node
var phase := 0.0

func _ready() -> void:
	z_index = 6
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _process(delta: float) -> void:
	phase += delta
	queue_redraw()

func _weapon(id: String, point: Vector2, angle: float, frame: int, scale_factor: float = 1.1) -> void:
	var row: int = game.arsenal.IDS.find(id)
	if row < 0:
		return
	draw_set_transform(point, angle, Vector2.ONE * scale_factor)
	draw_texture_rect_region(WEAPONS, Rect2(-15, -16, 32, 32), Rect2(clampi(frame, 0, 7) * 32, row * 32, 32, 32))
	draw_set_transform(Vector2.ZERO)

func _effect(row: int, point: Vector2, angle: float, frame: int, size: float = 128.0) -> void:
	draw_set_transform(point, angle)
	draw_texture_rect_region(EFFECTS, Rect2(-size/2, -size/2, size, size), Rect2(clampi(frame, 0, 7) * 64, row * 64, 64, 64))
	draw_set_transform(Vector2.ZERO)

func held_weapon_visible() -> bool:
	var player: KingdomPlayer = game.player
	return player.health > 0 and not (player.visual_timer > 0.0 and player.visual_action in ["interact", "harvest", "chop", "mine", "hurt", "death"])

func _draw() -> void:
	if game == null or game.player == null or game.combat == null:
		return
	var player: KingdomPlayer = game.player
	var combat: KingdomCombat = game.combat
	var aim := player.facing.angle()
	var hand := player.position + Vector2(0, -8) + player.facing * 15.0
	var id: String = game.arsenal.active_id
	var pose := clampf(1.0 - player.pose_timer / maxf(0.01, float(player.attack_profile.duration)), 0.0, 1.0)
	var frame := mini(7, int(pose * 8.0)) if player.pose_timer > 0 else 0
	var has_swing := false
	for swing in combat.swings:
		if swing.room != combat.context():
			continue
		has_swing = true
		var stats: Dictionary = swing.stats
		var progress := clampf(float(swing.time) / float(stats.duration), 0.0, 1.0)
		var angle: float = swing.direction.angle()
		var turn: float
		if stats.id == "axe":
			# Deliberate raised head, committed heavy chop, then low recovery.
			turn = lerpf(-1.6, -1.9, progress / 0.36) if progress < 0.36 else lerpf(-1.9, 1.0, minf(1.0, (progress-0.36)/0.34))
		else:
			turn = lerpf(-1.3, 1.6, progress)
		var grip: Vector2 = player.position + Vector2(0, -8) + swing.direction * 16
		if held_weapon_visible():
			_weapon(stats.id, grip, angle + turn, mini(7, int(progress*8)), 1.25 if stats.id == "axe" else 1.15)
		if stats.id == "sword" or progress > 0.34:
			_effect(0 if stats.id == "sword" else 1, swing.position, angle, mini(7, int(progress*8)), float(stats.reach)*2.05)
	if not has_swing and held_weapon_visible():
		var rest_angle := aim
		if id == "axe":
			rest_angle += 0.75
		elif id == "staff":
			rest_angle -= 0.6 if player.pose_timer <= 0 else 0.6 - sin(pose*PI)*0.8
		elif id == "bow":
			rest_angle -= 0.08 * sin(pose * PI) if player.pose_timer > 0 else 0.0
		else:
			rest_angle += 0.4
		_weapon(id, hand, rest_angle, frame if id == "bow" else int(phase * 8) % 8)
		if player.pose_timer > 0 and id == "staff":
			_effect(3, hand + player.facing * 18, 0.0, frame, 70)
		elif player.pose_timer > 0 and id == "bow":
			_effect(2, hand + player.facing * 22, aim, frame, 64)
	for shot in combat.projectiles:
		if shot.room != combat.context():
			continue
		var magic: bool = shot.stats.kind == "magic"
		var source := Rect2((int(phase*12) % 4)*32, 16 if magic else 0, 32, 16)
		draw_set_transform(shot.position + Vector2(0, -8), shot.direction.angle())
		draw_texture_rect_region(SHOTS, Rect2(-24, -12, 48, 24), source)
		draw_set_transform(Vector2.ZERO)
	for impact in combat.impacts:
		var impact_frame := mini(7, int(float(impact.time)/0.45*8))
		if impact.magic:
			_effect(3, impact.position, 0, impact_frame, float(impact.get("radius", 38.0))*2)
		else:
			_effect(1, impact.position + Vector2(0, -10), -1.0, impact_frame, 42)

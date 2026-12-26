extends RefCounted
class_name KingdomCreatureArt
## One source of truth for frame timing, anchors and authored poses.
const KINDS := ["slime", "wolf", "boar", "wraith", "boss"]
var metadata: Dictionary = {}
var textures: Dictionary = {}

func _init() -> void:
	for kind in KINDS:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/%s.json" % kind))
		metadata[kind] = data
		textures[kind] = load("res://assets/enemies/%s" % data.image)

func prepare(enemy: Dictionary) -> void:
	if not enemy.has("av_anim"):
		reset(enemy)

func reset(enemy: Dictionary) -> void:
	enemy.av_anim = "idle" if enemy.alive else "death"
	enemy.av_time = 0.0 if enemy.alive else duration(enemy, "death")
	enemy.av_facing = 1.0
	enemy.av_cooldown = 0.0
	enemy.av_hit_done = false

func pose(enemy: Dictionary, animation: String, restart: bool = false) -> void:
	prepare(enemy)
	if restart or enemy.av_anim != animation:
		enemy.av_anim = animation
		enemy.av_time = 0.0
		enemy.av_hit_done = false

func spec(enemy: Dictionary, animation: String = "") -> Dictionary:
	return metadata[enemy.kind].animations[animation if not animation.is_empty() else str(enemy.get("av_anim", "idle"))]

func duration(enemy: Dictionary, animation: String = "") -> float:
	var data := spec(enemy, animation)
	return float(data.frames) / float(data.fps)

func hit_time(enemy: Dictionary) -> float:
	var data := spec(enemy, "attack")
	return float(data.hit_frame) / float(data.fps)

func tick(enemy: Dictionary, delta: float) -> void:
	prepare(enemy)
	# The guardian's longer warning is synchronized explicitly to its hit pose.
	if enemy.get("mode", "") != "slam":
		enemy.av_time += delta

func frame(enemy: Dictionary) -> int:
	var data := spec(enemy)
	var index := int(float(enemy.get("av_time", 0.0)) * float(data.fps) + 0.00001)
	return posmod(index, int(data.frames)) if data.loop else mini(index, int(data.frames)-1)

func finished(enemy: Dictionary) -> bool:
	return float(enemy.get("av_time", 0.0)) >= duration(enemy)

func face(enemy: Dictionary, offset: Vector2) -> void:
	if absf(offset.x) > 0.01:
		enemy.av_facing = signf(offset.x)

func hurt(enemy: Dictionary) -> void:
	if not enemy.alive:
		enemy.erase("mode")
		pose(enemy, "death", true)
	elif enemy.kind != "boss" or enemy.get("mode", "") != "slam":
		pose(enemy, "hurt", true)

func draw(world: Node2D, enemy: Dictionary) -> void:
	prepare(enemy)
	if not enemy.alive and finished(enemy):
		return
	var data: Dictionary = metadata[enemy.kind]
	var cell := Vector2(data.cell[0], data.cell[1])
	var anchor := Vector2(data.anchor[0], data.anchor[1])
	var scale_factor := float(data.scale)
	var destination := Rect2(-anchor, cell)
	var animation := spec(enemy)
	# Flip the full anchored coordinate system, not just the image rectangle.
	world.draw_set_transform(enemy.position, 0.0, Vector2(float(enemy.av_facing) * scale_factor, scale_factor))
	var alpha := 1.0
	if not enemy.alive:
		alpha = 1.0 - clampf(float(enemy.av_time) / duration(enemy), 0.0, 1.0)
	world.draw_texture_rect_region(textures[enemy.kind], destination, Rect2(Vector2(data.shadow.column, data.shadow.row) * cell, cell), Color(1, 1, 1, alpha))
	world.draw_texture_rect_region(textures[enemy.kind], destination, Rect2(Vector2(frame(enemy), animation.row) * cell, cell))
	world.draw_set_transform(Vector2.ZERO)
	if enemy.alive and (enemy.hp < enemy.max_hp or enemy.kind == "boss") and not (enemy.kind == "boss" and enemy.get("ruins", false)):
		# Above the complete authored silhouette, never across the guardian's face.
		var width := 112.0 if enemy.kind == "boss" else 54.0
		var bar := Rect2(enemy.position + Vector2(-width * 0.5, -anchor.y * scale_factor - 8), Vector2(width, 7))
		world.draw_rect(bar.grow(2), Color("#14232a"))
		world.draw_rect(bar, Color("#513c42"))
		bar.size.x *= clampf(float(enemy.hp) / float(enemy.max_hp), 0.0, 1.0)
		world.draw_rect(bar, Color("#e98b68"))

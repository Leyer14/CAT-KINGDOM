extends Node2D
## Gameplay VFX are deliberately drawn above large creature silhouettes.
func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var game := get_tree().get_first_node_in_group("game_root")
	if game == null or game.player == null:
		return
	for enemy in game.world.enemies:
		if not enemy.alive or enemy.get("ruins", false) != game.player.in_dungeon:
			continue
		if enemy.get("ruins", false) and enemy.get("room", -1) != game.world.ruins.current_room:
			continue
		if enemy.get("mode", "") == "slam":
			var duration := float(enemy.get("windup_duration", 1.05))
			var progress := 1.0-clampf(float(enemy.windup)/duration, 0.0, 1.0)
			draw_arc(enemy.position, 116, 0, TAU, 80, Color("#17232d"), 8.0)
			draw_arc(enemy.position, 116, 0, TAU, 80, Color("#ffd184"), 3.0)
			draw_arc(enemy.position, 108, -PI/2, -PI/2+TAU*progress, 80, Color("#ff846a"), 4.0)
		elif enemy.get("av_anim", "") == "attack" and not enemy.get("av_hit_done", false):
			var aim: Vector2 = enemy.get("av_aim", Vector2.RIGHT)
			var angle := aim.angle()
			draw_arc(enemy.position, 72, angle-1.3, angle+1.3, 24, Color("#17232d"), 6.0)
			draw_arc(enemy.position, 72, angle-1.3, angle+1.3, 24, Color("#ffd184"), 2.0)

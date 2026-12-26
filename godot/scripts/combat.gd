extends Node2D
class_name KingdomCombat
## Stateful attacks stay in their originating room; a load/transition cancels them.
var game: Node
var projectiles: Array[Dictionary] = []
var swings: Array[Dictionary] = []
var impacts: Array[Dictionary] = []
var damage_numbers: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	z_index = 5
	rng.randomize()

func reset() -> void:
	projectiles.clear()
	swings.clear()
	impacts.clear()
	damage_numbers.clear()
	queue_redraw()

func context() -> int:
	return game.world.ruins.current_room if game.player.in_dungeon else -1

func valid_enemy(enemy: Dictionary, room: int) -> bool:
	return enemy.get("alive", false) and enemy.get("ruins", false) == (room >= 0) and (room < 0 or int(enemy.get("room", -1)) == room)

func attack(profile: Dictionary) -> void:
	var attack_state := {"stats": profile.duplicate(true), "position": game.player.position, "direction": game.player.facing.normalized(), "room": context(), "time": 0.0, "hit": false}
	if profile.kind == "melee" or profile.kind == "cleave":
		swings.append(attack_state)
		# Sword keeps the immediate, responsive contact of the original controls.
		if profile.kind == "melee":
			_melee(attack_state)
			attack_state.hit = true
	else:
		attack_state.travelled = 0.0
		attack_state.hit_targets = []
		projectiles.append(attack_state)

func _melee(state: Dictionary) -> void:
	var candidates: Array[Dictionary] = []
	var stats: Dictionary = state.stats
	var direction: Vector2 = state.direction.normalized()
	# Creature bodies have width: evaluate contact at their near edge, not at
	# the invisible centre point used by the old narrow hit test.
	var half_arc := minf(2.15, float(stats.arc) + 0.45)
	var minimum_dot := cos(half_arc)
	for enemy in game.world.enemies:
		if not valid_enemy(enemy, int(state.room)):
			continue
		var offset: Vector2 = enemy.position - state.position
		var distance := offset.length()
		var body_radius := 30.0 if enemy.kind == "boss" else 19.0
		if distance - body_radius > float(stats.reach):
			continue
		if distance > 0.1 and direction.dot(offset / distance) < minimum_dot:
			continue
		var contact_point: Vector2 = enemy.position - offset.normalized() * minf(body_radius * 0.65, distance) if distance > 0.1 else enemy.position
		if game.world.clear_terrain_between(state.position, contact_point):
			candidates.append(enemy)
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return state.position.distance_squared_to(a.position) < state.position.distance_squared_to(b.position)
	)
	for index in range(mini(candidates.size(), int(stats.targets))):
		hit_enemy(candidates[index], stats, direction)
	if not candidates.is_empty():
		game._save_game()

func hit_enemy(enemy: Dictionary, stats: Dictionary, direction: Vector2) -> void:
	if not enemy.alive:
		return
	var critical := rng.randf() < float(stats.crit)
	var amount := int(round(float(stats.damage) * (float(stats.critical_multiplier) if critical else 1.0)))
	enemy.hp -= amount
	damage_numbers.append({"position": enemy.position + Vector2(0, -30), "text": ("КРИТ! " if critical else "") + str(amount), "critical": critical, "time": 0.0})
	impacts.append({"position": enemy.position, "time": 0.0, "magic": stats.id == "staff"})
	if stats.id == "staff":
		enemy.arsenal_slow = float(stats.get("slow", 0.35))
		enemy.arsenal_slow_time = 2.0
	if enemy.kind != "boss":
		game.world.move_enemy(enemy, direction * float(stats.knockback))
	game._play_sfx("impactPunch_medium_000.ogg", true)
	if enemy.hp <= 0:
		enemy.alive = false
		game.spawn_enemy_loot(enemy)
		enemy.respawn = 24.0
		game.kills += 1
		var boss: bool = enemy.kind == "boss"
		var reward := 100 if boss else 18
		game.coins += 25 if boss else (4 if enemy.kind == "slime" else 7)
		if boss and not enemy.get("ruins", false):
			game.boss_defeated = true
		if enemy.get("ruins", false):
			game.world.ruins.enemy_defeated(enemy)
		game.award_xp(reward)
		if boss:
			game._show_toast("Страж повержен! +100 опыта")
	game.world.creatures.hurt(enemy)
	game.world.queue_redraw()
	game._update_hud()

func _explode(state: Dictionary, direct: Dictionary) -> void:
	var stats: Dictionary = state.stats
	impacts.append({"position": state.position, "time": 0.0, "magic": true, "radius": stats.splash})
	for enemy in game.world.enemies:
		if not valid_enemy(enemy, int(state.room)):
			continue
		if enemy == direct or (enemy.position.distance_to(state.position) <= float(stats.splash) and game.world.clear_terrain_between(state.position, enemy.position)):
			hit_enemy(enemy, stats, state.direction)

func tick(delta: float) -> void:
	for index in range(swings.size() - 1, -1, -1):
		var state := swings[index]
		state.time += delta
		if state.room != context():
			swings.remove_at(index)
			continue
		if not state.hit and state.time >= 0.20:
			_melee(state)
			state.hit = true
		if state.time >= float(state.stats.duration):
			swings.remove_at(index)
	for index in range(projectiles.size() - 1, -1, -1):
		var state := projectiles[index]
		if state.room != context():
			projectiles.remove_at(index)
			continue
		var stats: Dictionary = state.stats
		var remaining := minf(float(stats.speed) * delta, float(stats.reach) - float(state.travelled))
		var stopped := false
		# Four-pixel swept steps prevent tunnelling even under a long frame.
		while remaining > 0.001 and not stopped:
			var step := minf(4.0, remaining)
			var next: Vector2 = state.position + state.direction * step
			if not game.world.is_walkable(next) or not game.world.clear_terrain_between(state.position, next):
				stopped = true
				break
			state.position = next
			state.travelled += step
			remaining -= step
			for enemy in game.world.enemies:
				if not valid_enemy(enemy, int(state.room)) or state.hit_targets.has(enemy):
					continue
				var radius := 26.0 if enemy.kind == "boss" else 16.0
				if enemy.position.distance_to(next) > radius:
					continue
				state.hit_targets.append(enemy)
				if stats.kind == "magic":
					_explode(state, enemy)
					stopped = true
				else:
					hit_enemy(enemy, stats, state.direction)
					stopped = state.hit_targets.size() >= int(stats.pierce)
				game._save_game()
				break
		if stopped or float(state.travelled) >= float(stats.reach) - 0.01:
			projectiles.remove_at(index)
	for collection in [impacts, damage_numbers]:
		for index in range(collection.size() - 1, -1, -1):
			collection[index].time += delta
			if collection[index].time > (0.45 if collection == impacts else 0.85):
				collection.remove_at(index)
	queue_redraw()

func _process(delta: float) -> void:
	tick(delta)

func _draw() -> void:
	# The authored pixel-art renderer is installed by the art integration. Floating
	# combat text stays here so it uses the exact resolved hit and critical result.
	var font := ThemeDB.fallback_font
	for number in damage_numbers:
		var alpha := 1.0 - float(number.time) / 0.85
		var color := Color("#ffdb78") if number.critical else Color("#f6f0d5")
		color.a = alpha
		var point: Vector2 = number.position - Vector2(0, float(number.time) * 28.0)
		draw_string(font, point + Vector2(1, 1), number.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.05, 0.09, 0.10, alpha))
		draw_string(font, point, number.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, color)

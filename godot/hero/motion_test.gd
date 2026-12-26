extends SceneTree
## Motion seam: real mapped keyboard events -> player velocity and sprite.
const Player = preload("res://scripts/player.gd")
const Art = preload("res://hero/hero_visuals.gd")
const VECTORS := [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.UP,
	Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1)]
const CODES := [[KEY_S], [KEY_A], [KEY_D], [KEY_W],
	[KEY_S, KEY_A], [KEY_S, KEY_D], [KEY_W, KEY_A], [KEY_W, KEY_D]]
var checks := 0
var failures := 0
var player: KingdomPlayer

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("MOTION FAILED: " + message)

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func step() -> void:
	player.position = Vector2(1600, 1600)
	player._physics_process(1.0 / 60.0)

func clear_actions() -> void:
	for code in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SHIFT]:
		key(code, false)
	player.health = player.max_health
	player.visual_action = ""
	player.visual_timer = 0
	player.dodge_timer = 0
	player.dodge_cooldown = 0
	player.pose_timer = 0
	player.attack_timer = 0
	player.stamina = player.max_stamina
	player.reset_visual_state()

func run() -> void:
	player = Player.new()
	root.add_child(player)
	player.set_physics_process(false)
	await process_frame
	check(InputMap.has_action("sprint"), "player installs sprint without project edits")
	check(InputMap.action_get_events("sprint").size() == 1, "one default binding")
	var second = Player.new()
	root.add_child(second)
	second.set_physics_process(false)
	check(InputMap.action_get_events("sprint").size() == 1, "second player cannot duplicate Shift binding")
	second.queue_free()
	check(Art.direction_name(Vector2.ZERO) == "down", "zero direction has stable default")
	for d in range(8):
		var direction: Vector2 = VECTORS[d].normalized()
		check(Art.direction_name(direction) == Art.DIRECTIONS[d], "exact octant " + Art.DIRECTIONS[d])
		for offset in [-0.38, 0.38]:
			check(Art.direction_name(direction.rotated(offset)) == Art.DIRECTIONS[d], "45-degree sector " + Art.DIRECTIONS[d])
	player.set_royal_unlocked(true)
	for id in Art.IDS:
		check(player.set_appearance(id), "select " + id)
		var frames := player.hero_sprite.sprite_frames
		for d in range(8):
			clear_actions()
			var label: String = id + "/" + Art.DIRECTIONS[d]
			key(KEY_SHIFT, true)
			step()
			check(not player.is_sprinting and player.velocity.is_zero_approx(), label + " Shift alone stays idle")
			for code in CODES[d]:
				key(code, true)
			step()
			check(player.is_sprinting and is_equal_approx(player.velocity.length(), Player.RUN_SPEED), label + " held Shift starts normalized run")
			check(player.hero_sprite.animation == "run_" + Art.DIRECTIONS[d], label + " authored running view")
			check(frames.get_animation_loop(player.hero_sprite.animation), label + " run loops")
			check(player.stamina == player.max_stamina, label + " no new stamina price")
			key(KEY_SHIFT, false)
			step()
			check(not player.is_sprinting and is_equal_approx(player.velocity.length(), Player.SPEED), label + " releasing Shift returns walk immediately")
			check(player.hero_sprite.animation == "walk_" + Art.DIRECTIONS[d], label + " walk pose resumes")
			key(KEY_SHIFT, true)
			step()
			check(player.is_sprinting, label + " press again does not toggle off")
			player.hero_sprite.set_frame_and_progress(4, 0.375)
			player.set_appearance("ranger" if id != "ranger" else "traveller")
			check(player.hero_sprite.animation == "run_" + Art.DIRECTIONS[d] and player.hero_sprite.frame == 4 and is_equal_approx(player.hero_sprite.frame_progress, 0.375), label + " changing outfit preserves run phase")
			player.set_appearance(id)
			for code in CODES[d]:
				key(code, false)
			step()
			check(not player.is_sprinting and player.velocity.is_zero_approx(), label + " releasing movement stops with Shift held")
			check(player.hero_sprite.animation == "idle_" + Art.DIRECTIONS[d], label + " diagonal idle retained")
			check(frames.get_frame_texture("walk_%d" % player._direction_index(VECTORS[d]), 3) == frames.get_frame_texture("walk_" + Art.DIRECTIONS[d], 3), label + " legacy movement index uses true diagonal")
			# Exercise the actual combat/tool hooks with Shift still held.
			for code in CODES[d]:
				key(code, true)
			step()
			check(player.is_sprinting, label + " run resumes without repressing Shift")
			for weapon in ["sword", "axe", "bow", "staff"]:
				player.facing = VECTORS[d].normalized()
				player.attack_profile = {"id": weapon, "duration": 0.35, "cooldown": 0.6, "stamina": 12.0}
				player.attack_timer = 0
				player.pose_timer = 0
				player.stamina = 100
				player.do_attack()
				step()
				check(not player.is_sprinting and player.hero_sprite.animation == weapon + "_" + Art.DIRECTIONS[d] and is_equal_approx(player.velocity.length(), Player.SPEED), label + "/" + weapon + " has priority over Shift without changing combat movement")
				var seconds := 8.0 / (frames.get_animation_speed(player.hero_sprite.animation) * player.hero_sprite.speed_scale)
				check(is_equal_approx(seconds, 0.35) and player.stamina < 89 and player.attack_timer > 0, label + "/" + weapon + " combat timing/price preserved")
			player.pose_timer = 0
			player.attack_timer = 0
			for tool in ["chop", "mine", "harvest", "interact"]:
				player.play_interaction(tool, 0.55)
				step()
				check(not player.is_sprinting and player.hero_sprite.animation == tool + "_" + Art.DIRECTIONS[d] and player.get_node("TravellerProp").visible and is_equal_approx(player.velocity.length(), Player.SPEED), label + "/" + tool + " textured prop takes priority without changing movement")
			player.visual_timer = 0
			player.visual_action = ""
			step()
			check(player.is_sprinting and player.hero_sprite.animation == "run_" + Art.DIRECTIONS[d], label + " run resumes when interaction completes")
			player.stamina = 100
			player.velocity = VECTORS[d].normalized() * Player.RUN_SPEED
			player.do_dodge()
			step()
			check(not player.is_sprinting and is_equal_approx(player.velocity.length(), 460.0) and player.hero_sprite.animation == "dodge_" + Art.DIRECTIONS[d], label + " dodge speed and priority preserved")
			check(player.stamina < 83 and player.dodge_cooldown > 0.9 and player.invulnerable_timer > 0.3, label + " dodge price/cooldown/invulnerability preserved")
			player.dodge_timer = 0
			player.take_damage(5)
			step()
			check(not player.is_sprinting and player.hero_sprite.animation == "hurt_" + Art.DIRECTIONS[d], label + " hurt overrides run")
			player.health = 0
			step()
			check(not player.is_sprinting and player.velocity.is_zero_approx() and player.hero_sprite.animation == "death_" + Art.DIRECTIONS[d], label + " dead hero cannot sprint")
	clear_actions()
	# Reversal while Shift remains held, and opposing keys cancel naturally.
	key(KEY_SHIFT, true)
	key(KEY_D, true)
	step()
	key(KEY_A, true)
	step()
	check(player.velocity.is_zero_approx() and not player.is_sprinting, "opposite movement keys cancel while Shift held")
	key(KEY_D, false)
	step()
	check(player.hero_sprite.animation == "run_left" and player.velocity.x == -Player.RUN_SPEED, "reversal resumes run without repressing Shift")
	player.reset_visual_state()
	check(not player.is_sprinting and player.hero_sprite.animation == "idle_left", "checkpoint clears transient run state")
	clear_actions()
	player.queue_free()
	await process_frame
	# A project-defined/rebound sprint must not be overwritten by the default.
	InputMap.erase_action("sprint")
	InputMap.add_action("sprint")
	var rebound := InputEventKey.new()
	rebound.physical_keycode = KEY_CTRL
	InputMap.action_add_event("sprint", rebound)
	var configured = Player.new()
	root.add_child(configured)
	configured.set_physics_process(false)
	check(InputMap.action_get_events("sprint").size() == 1 and InputMap.action_get_events("sprint")[0].physical_keycode == KEY_CTRL, "existing sprint binding is honored instead of adding Shift")
	configured.queue_free()
	await process_frame
	print("MOTION RESULT: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)

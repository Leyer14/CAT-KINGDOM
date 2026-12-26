extends SceneTree
## Real campaign/player tests; run --headless --path godot --script hero/hero_test.gd.
const Art = preload("res://hero/hero_visuals.gd")
var failures := 0
var checks := 0
var game: Node

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("HERO FAILED: " + text)
	else:
		print("HERO OK: " + text)

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://hero_test.save"
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path + suffix))
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.world.set_process(false)
	var player: KingdomPlayer = game.player
	player.set_physics_process(false)
	check(player.hero_sprite != null and player.hero_sprite.animation in ["idle", "idle_down"], "original hero is the campaign default")
	check(player.hero_sprite.scale == Vector2.ONE and player.hero_sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "native pixel scale and nearest filtering")
	var choices := player.available_appearances()
	check(choices.size() == 5 and choices[4].locked, "five distinct choices, royal locked by default")
	check(not player.set_appearance("royal") and player.appearance_id == "traveller", "locked royal cannot be selected")
	check(not player.set_appearance("../../unexpected") and player.appearance_id == "traveller", "unknown id is rejected atomically")
	var health := player.health
	var stamina := player.stamina
	var armor := player.armor
	player.set_royal_unlocked(true)
	for id in Art.IDS:
		check(player.set_appearance(id) and player.appearance_id == id, id + " selectable when permitted")
		check(player.appearance_portrait(id) != null, id + " supplies a real portrait")
		var frames := player.hero_sprite.sprite_frames
		check(frames == Art.frames_for(id), id + " shares the cached immutable frame library")
		var texture: Texture2D = Art.SHEETS[id]
		check(texture.get_width() == 512 and texture.get_height() == Art.STATES.size() * Art.DIRECTIONS.size() * 64, id + " atlas has the complete 14 × 8 × 8 layout")
		for state in Art.STATES:
			for d in Art.DIRECTIONS:
				var name: String = state + "_" + d
				check(frames.has_animation(name) and frames.get_frame_count(name) == 8, id + "/" + name + " eight authored poses")
				check(frames.get_animation_loop(name) == (state in ["idle", "walk", "run"]), id + "/" + name + " correct loop/hold policy")
	check(player.health == health and player.stamina == stamina and player.armor == armor, "cosmetics never alter campaign stats")
	player.set_royal_unlocked(false)
	check(player.appearance_id == "traveller" and player.available_appearances()[4].locked, "revoked unlock cannot leave royal equipped")
	player.hero_sprite.play("walk_right")
	player.hero_sprite.set_frame_and_progress(3, 0.5)
	player.set_appearance("ranger")
	check(player.hero_sprite.animation == "walk_right" and player.hero_sprite.frame == 3 and is_equal_approx(player.hero_sprite.frame_progress, 0.5), "appearance switching retains the current directional pose and phase")
	check(Art.direction_name(Vector2.UP) == "up" and Art.direction_name(Vector2.LEFT) == "left" and Art.direction_name(Vector2.RIGHT) == "right", "cardinal views resolve correctly")
	for direction in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		player.facing = direction
		player._update_cat_animation(direction)
		check(player.hero_sprite.animation == Art.animation_name("walk", direction), "walk follows direction " + str(direction))
		player._update_cat_animation(Vector2.ZERO)
		check(player.hero_sprite.animation == Art.animation_name("idle", direction), "idle retains direction " + str(direction))
	for kind in ["tree", "rock", "berry", "herb", "crystal", "talk", "chest", "campfire"]:
		player.pose_timer = 0
		player.play_interaction(kind)
		var expected: String = {"tree": "chop", "rock": "mine", "berry": "harvest", "herb": "harvest", "crystal": "mine"}.get(kind, "interact")
		check(player.visual_action == expected and String(player.hero_sprite.animation).begins_with(expected + "_"), kind + " uses contextual animation")
		check(player.get_node("TravellerProp").visible, kind + " has a textured prop")
	check(player.stamina == stamina and player.health == health, "cosmetic interaction cannot grant loot or spend resources")
	player.visual_timer = 0
	player.visual_action = ""
	player.facing = Vector2.RIGHT
	for id in game.arsenal.IDS:
		player.attack_profile = game.arsenal.stats(id)
		player.stamina = 100
		player.attack_timer = 0
		player.pose_timer = 0
		player.do_attack()
		check(player.hero_sprite.animation == id + "_right", id + " actual attack uses distinct body action")
		var animation := player.hero_sprite.animation
		var seconds := 8.0 / (player.hero_sprite.sprite_frames.get_animation_speed(animation) * player.hero_sprite.speed_scale)
		check(is_equal_approx(seconds, float(player.attack_profile.duration)), id + " eight poses fit authoritative combat duration")
		check(is_equal_approx(player.attack_timer, float(player.attack_profile.cooldown)), id + " preserves shared recovery")
		game.combat.reset()
	player.pose_timer = 0
	player.attack_timer = 0
	player.stamina = 100
	player.do_dodge()
	check(player.hero_sprite.animation == "dodge_right" and player.dodge_timer == 0.2, "dodge has authored roll without changing gameplay duration")
	player.dodge_timer = 0
	player.take_damage(5)
	check(player.visual_action == "hurt" and player.hero_sprite.animation == "hurt_right", "damage starts expressive hurt animation")
	player.health = 1
	player.take_damage(500)
	check(player.health == 0 and player.visual_action == "death", "lethal hit starts collapse")
	var death_stamina := player.stamina
	player.attack_timer = 0
	player.do_attack()
	player.gather()
	check(player.stamina == death_stamina and player.attack_timer == 0, "dead hero cannot attack or harvest")
	player.hero_sprite.set_frame_and_progress(7, 0)
	player.visual_timer = 0
	player._update_cat_animation(Vector2.ZERO)
	check(player.hero_sprite.animation == "death_right" and not player.hero_sprite.sprite_frames.get_animation_loop("death_right"), "death holds its final pose while health is zero")
	player.health = 60
	player._physics_process(0.02)
	check(String(player.hero_sprite.animation).begins_with("idle_") and player.visual_action.is_empty(), "respawn exits collapse without a stale visual lock")
	player.play_interaction("tree")
	player.reset_visual_state()
	check(player.visual_action.is_empty() and player.visual_timer == 0 and not player.get_node("TravellerProp").visible, "checkpoint restore hook clears transient cosmetics and props")
	for voice in game.music.voices:
		voice.stop()
		voice.stream = null
	game.sfx_player.stop()
	game.sfx_player.stream = null
	game.impact_player.stop()
	game.impact_player.stream = null
	await create_timer(0.15).timeout
	game.queue_free()
	await process_frame
	await create_timer(0.15).timeout
	print("HERO RESULT: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)

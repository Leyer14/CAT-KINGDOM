extends SceneTree
## Deterministic frame/attack tests plus real Ogg playback across the loop boundary.
const SAVE := "user://av_test.save"
var game: Node
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("AV FAILED: " + text)
	else:
		print("AV OK: " + text)

func fixture(kind: String) -> Dictionary:
	return {"kind": kind, "position": game.player.position+Vector2(40, 0), "hp": 100, "max_hp": 100, "alive": true, "respawn": 0.0}

func run() -> void:
	DirAccess.remove_absolute(SAVE)
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = SAVE
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.world.set_process(false)
	game.player.set_physics_process(false)
	game.music.set_process(false)
	game.world.enemies.clear()
	game.player.position = game.world.FOREST_PORTAL-Vector2(100, 0)
	var art = game.world.creatures
	for kind in art.KINDS:
		var enemy := fixture(kind)
		art.prepare(enemy)
		var meta: Dictionary = art.metadata[kind]
		var texture: Texture2D = art.textures[kind]
		check(texture.get_width() == meta.columns*meta.cell[0] and texture.get_height() == meta.cell[1]*6, kind+": sheet dimensions agree with metadata")
		for animation in ["idle", "move", "attack", "hurt", "death"]:
			art.pose(enemy, animation, true)
			var spec: Dictionary = art.spec(enemy)
			art.tick(enemy, 1.0/float(spec.fps)+0.00001)
			check(art.frame(enemy) == 1, kind+"/"+animation+": advances at authored FPS")
			art.tick(enemy, art.duration(enemy)*3)
			check(art.frame(enemy) < spec.frames and (spec.loop or art.frame(enemy) == spec.frames-1), kind+"/"+animation+": loops or holds final frame correctly")
		enemy.alive = true
		art.reset(enemy)
		art.face(enemy, Vector2.LEFT)
		check(enemy.av_facing == -1.0, kind+": facing flips around the authored ground anchor")
		game.world.enemies.assign([enemy])
		game.player.health = 100
		game.player.invulnerable_timer = 0
		game.enemy_hit_cooldown = 0
		game._update_enemies(0.01)
		check(enemy.av_anim == "attack" and game.player.health == 100, kind+": visible wind-up starts without contact damage")
		art.tick(enemy, art.hit_time(enemy)-0.0001)
		game._update_enemies(0)
		check(game.player.health == 100 and art.frame(enemy) == art.spec(enemy).hit_frame-1, kind+": no damage before declared hit frame")
		art.tick(enemy, 0.0002)
		game._update_enemies(0)
		var damage := 15 if kind == "boss" else (9 if kind == "wraith" else 7)
		check(game.player.health == 100-damage and art.frame(enemy) == art.spec(enemy).hit_frame, kind+": damage lands on declared hit frame")
		game.enemy_hit_cooldown = 0
		game._update_enemies(0)
		check(game.player.health == 100-damage, kind+": a swing cannot hit twice")
		art.reset(enemy)
		game.player.health = 100
		game._update_enemies(0)
		game.player.invulnerable_timer = 0.34
		art.tick(enemy, art.hit_time(enemy))
		game._update_enemies(0)
		check(game.player.health == 100, kind+": dodge avoids the impact")
		game.player.invulnerable_timer = 0
		art.reset(enemy)
		game._update_enemies(0)
		game.player.position -= Vector2(100, 0)
		art.tick(enemy, art.hit_time(enemy))
		game._update_enemies(0)
		check(game.player.health == 100, kind+": leaving the telegraph avoids the impact")
		game.player.position += Vector2(100, 0)
		art.pose(enemy, "attack", true)
		enemy.ruins = true
		enemy.room = 1
		game._update_enemies(0.01)
		check(enemy.av_anim == "idle", kind+": leaving the active region cancels an unfinished swing")
		enemy.erase("ruins")
		enemy.erase("room")
		art.hurt(enemy)
		check(enemy.av_anim == "hurt" and enemy.av_time == 0.0, kind+": surviving a player hit starts the authored hurt pose")
		enemy.mode = "slam"
		enemy.alive = false
		art.hurt(enemy)
		art.tick(enemy, art.duration(enemy, "death"))
		check(enemy.av_anim == "death" and art.finished(enemy) and not enemy.has("mode"), kind+": death plays once, including a kill during wind-up")
		enemy.hp = 0
		enemy.respawn = 0.01
		game.world._process(0.02)
		check(enemy.alive and enemy.hp == enemy.max_hp and enemy.av_anim == "idle", kind+": respawn restores HP and resets the death animation")

	game.world.enemies.clear()
	game.world.ruins.ensure_enemies(game.world)
	game.world.ruins.enter(game, 4, Vector2i(18, 10))
	var guardian: Dictionary
	for enemy in game.world.enemies:
		if enemy.kind == "boss":
			guardian = enemy
	guardian.cooldown = 0
	game.world.ruins._tick_guardian(game, guardian, 0.001)
	check(guardian.mode == "slam" and art.frame(guardian) == 0, "guardian warning begins at first attack pose")
	game.world.ruins._tick_guardian(game, guardian, float(guardian.windup)-0.001)
	check(art.frame(guardian) < art.spec(guardian).hit_frame and game.player.health == 100, "long guardian warning holds the pre-impact poses")
	game.world.ruins._tick_guardian(game, guardian, 0.002)
	check(art.frame(guardian) == art.spec(guardian).hit_frame and game.player.health == 77, "guardian impact and attack hit frame are synchronized")
	game._update_ruins_hud()
	check(game.boss_health.visible and game.boss_health.value == guardian.hp and game.boss_health.position.y >= 440, "tall guardian has a separate unobstructed HUD health bar")

	check(game.music_context() == "boss", "living nearby guardian overrides ruins music")
	guardian.alive = false
	check(game.music_context() == "ruins", "victory restores exploration music")
	game.world.ruins.enter(game, 0)
	check(game.music_context() == "ruins", "other dungeon rooms keep ruins music")
	game.player.in_dungeon = false
	game.player.position = game.world.get_spawn_point()
	game.game_minutes = 480
	check(game.music_context() == "village", "village has its daytime theme")
	game.player.position = game.world.FOREST_PORTAL
	check(game.music_context() == "forest", "wilderness has its daytime theme")
	game.game_minutes = 1260
	check(game.music_context() == "night", "night overrides daytime outdoors")
	game.player.position = game.world.get_spawn_point()
	check(game.music_context() == "night", "night theme also covers the sleeping village")
	game.world.ruins.enter(game, 0)
	check(game.music_context() == "ruins", "indoor music overrides time of day")

	var music = game.music
	music.request("forest", true)
	music.request("ruins")
	music._process(music.FADE_SECONDS*0.5)
	check(music.voices[0].playing and music.voices[1].playing and is_equal_approx(music.gains[0], 0.5) and is_equal_approx(music.gains[1], 0.5), "crossfade overlaps both loops at a continuous midpoint")
	music.request("forest")
	music._process(music.FADE_SECONDS)
	check(music.gains[music.incoming] == 1.0 and not music.voices[1-music.incoming].playing, "reversing a transition preserves the voice and retires the old one")
	music.request("ruins")
	music._process(0.3)
	music.request("boss")
	music._process(music.FADE_SECONDS)
	check(music.voices[music.incoming].stream == music.streams.boss and music.gains[music.incoming] == 1.0, "rapid third-context transition reaches boss theme without a silent reset")
	music.set_enabled(false)
	check(music.voices[music.incoming].stream_paused, "sound setting mutes music playback")
	music.set_enabled(true)
	game._toggle_pause()
	var frozen: float = music.elapsed
	music._process(1.0)
	check(paused and music.voices[music.incoming].stream_paused and music.elapsed == frozen, "pause freezes music voices and fade progress")
	game._toggle_pause()
	check(not paused and not music.voices[music.incoming].stream_paused, "resume restores music without restarting it")
	for id in music.TRACKS:
		music.request(id, true)
		var voice: AudioStreamPlayer = music.voices[music.incoming]
		var stream: AudioStreamOggVorbis = voice.stream
		check(stream.loop and stream.get_length() > 50 and voice.bus == "Music", id+": looping Ogg uses the Music bus")
		voice.seek(stream.get_length()-0.18)
		await create_timer(0.45).timeout
		check(voice.playing and voice.get_playback_position() < 1.0, id+": actual playback crosses the loop boundary")
		var position := voice.get_playback_position()
		music.request(id)
		await create_timer(0.1).timeout
		check(voice.get_playback_position() >= position, id+": repeated context does not restart playback")

	game.sound_enabled = false
	game._apply_audio_settings()
	game.world.ruins.enter(game, 2, Vector2i(12, 12))
	game._save_game()
	game.sound_enabled = true
	game.player.in_dungeon = false
	game._load_game()
	check(not game.sound_enabled and not music.enabled and music.context == "ruins" and music.voices[music.incoming].stream_paused, "load restores muted audio and correct indoor context immediately")
	for enemy in game.world.enemies:
		if enemy.alive:
			check(enemy.av_anim == "idle" and not enemy.has("mode"), "load discards transient attack/pose state")
	game.queue_free()
	await create_timer(0.3).timeout
	DirAccess.remove_absolute(SAVE)
	print("CAT KINGDOM AV: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)

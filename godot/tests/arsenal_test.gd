extends SceneTree
## Deterministic integration tests use public equip/attack/save paths and real input.
const SAVE := "user://arsenal_test.save"
var game: Node
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, text: String) -> void:
	checks += 1
	if ok:
		print("ARSENAL OK: " + text)
	else:
		failures += 1
		printerr("ARSENAL FAILED: " + text)

func fixture(offset: Vector2, hp: int = 500, kind: String = "wraith") -> Dictionary:
	var enemy := {"uid": "arsenal_%d" % game.world.enemies.size(), "position": game.player.position + offset, "kind": kind, "hp": hp, "max_hp": hp, "alive": true, "respawn": 0.0, "ruins": true, "room": 0}
	game.world.enemies.append(enemy)
	return enemy

func prepare(id: String) -> void:
	game.world.enemies.clear()
	game.combat.reset()
	game.world.ruins.current_room = 0
	game.player.position = game.world.ruins.point(0, Vector2i(7, 12))
	game.player.facing = Vector2.RIGHT
	game.player.stamina = game.player.max_stamina
	game.player.attack_timer = 0
	game.player.pose_timer = 0
	game.player.dodge_timer = 0
	game.player.dodge_cooldown = 0
	game.equip_weapon(id)

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame

func click(point: Vector2) -> void:
	# Input.parse_input_event takes window coordinates, whereas the canvas returns
	# logical viewport coordinates. Account for stretch/DPI even in headless mode.
	point = root.get_screen_transform() * point
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	Input.parse_input_event(motion)
	await process_frame
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.global_position = point
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.global_position = point
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame

func run() -> void:
	DirAccess.remove_absolute(SAVE)
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = SAVE
	root.add_child(game)
	await physics_frame
	game.set_process(false)
	game.combat.set_process(false)
	game.player.set_physics_process(false)
	game.world.ruins.enter(game, 0, Vector2i(7, 12))
	var arsenal: KingdomArsenal = game.arsenal
	check(game.get_node_or_null("ArsenalVisuals") != null, "authored arsenal renderer is integrated into actual main scene")
	var status := game.get_node_or_null("HUD/ArsenalStatus") as KingdomArsenalStatus
	check(status != null and status.visible and status.mouse_filter == Control.MOUSE_FILTER_IGNORE, "persistent progression HUD is visible without intercepting mouse input")
	status.refresh()
	check("Ур. 1" in status.level_label.text and "XP 0 / 60" in status.level_label.text, "HUD shows real level and XP threshold")
	for asset in [["icons", Vector2(128, 32)], ["weapon_frames", Vector2(256, 128)], ["effects", Vector2(512, 256)], ["projectiles", Vector2(128, 32)]]:
		var texture := load("res://assets/arsenal/%s.png" % asset[0]) as Texture2D
		check(texture != null and texture.get_size() == asset[1], "original pixel sheet loads: " + asset[0])
	check(arsenal.level() == 1 and arsenal.xp_to_next() == 60, "fresh hero has level 1 and explicit XP threshold")
	var damages := {}
	var speeds := {}
	for id in arsenal.IDS:
		check(game.equip_weapon(id), id + " can be equipped")
		var stats: Dictionary = arsenal.stats()
		damages[stats.damage] = true
		speeds[stats.cooldown] = true
		check(game.player.attack_profile.id == id and game.weapon_level == 1, id + " profile reaches actual player attack")
	check(damages.size() == 4 and speeds.size() == 4, "all four weapons have distinct damage and attack speeds")
	prepare("sword")
	var behind := fixture(Vector2(-40, 0))
	var near := fixture(Vector2(42, 0), 28)
	var far := fixture(Vector2(105, 0))
	var kills_before: int = game.kills
	game.player.do_attack()
	check(not near.alive and behind.hp == 500 and far.hp == 500, "sword hits only forward nearest target inside melee range")
	check(game.kills == kills_before + 1 and game.coins >= 7 and game.xp == 18, "kill grants XP and coins exactly once")
	var stamina: float = game.player.stamina
	game.player.do_attack()
	check(game.player.stamina == stamina, "cooldown rejects repeat attack without spending stamina")
	var cooldown: float = game.player.attack_timer
	game.equip_weapon("bow")
	game.player.do_attack()
	check(game.player.attack_timer == cooldown and game.combat.projectiles.is_empty(), "weapon switching cannot bypass shared attack recovery")
	prepare("axe")
	near = fixture(Vector2(62, -18))
	far = fixture(Vector2(65, 22))
	behind = fixture(Vector2(-50, 0))
	game.player.do_attack()
	check(near.hp == 500 and far.hp == 500, "axe has committed windup, not instant sword damage")
	game.combat.tick(0.21)
	check(near.hp < 500 and far.hp < 500 and behind.hp == 500, "axe cleaves multiple targets in its wide forward arc")
	var hp: int = near.hp
	game.combat.tick(0.2)
	check(near.hp == hp, "axe cannot damage the same target twice per swing")
	prepare("bow")
	near = fixture(Vector2(230, 0))
	behind = fixture(Vector2(260, 0))
	game.player.do_attack()
	check(near.hp == 500 and game.combat.projectiles.size() == 1, "bow launches a real travelling arrow, not remote instant damage")
	game.combat.tick(0.10)
	check(near.hp == 500, "arrow obeys travel time")
	game.combat.tick(0.5)
	check(near.hp < 500 and behind.hp == 500 and game.combat.projectiles.is_empty(), "arrow swept collision hits first enemy and stops")
	prepare("bow")
	near = fixture(Vector2(620, 0))
	game.player.do_attack()
	game.combat.tick(2.0)
	check(near.hp == 500 and game.combat.projectiles.is_empty(), "arrow expires at its real range")
	prepare("bow")
	game.arsenal.ranks.bow = 3
	game._sync_progression(false)
	near = fixture(Vector2(180, 0))
	far = fixture(Vector2(250, 0))
	game.player.do_attack()
	game.combat.tick(0.5)
	check(near.hp < 500 and far.hp < 500, "rank-three bow upgrade unlocks meaningful two-target piercing")
	prepare("staff")
	near = fixture(Vector2(180, 0))
	far = fixture(Vector2(195, 35))
	behind = fixture(Vector2(195, 100))
	game.player.do_attack()
	check(near.hp == 500 and game.combat.projectiles.size() == 1, "staff launches a travelling magical bolt")
	game.combat.tick(0.7)
	check(near.hp < 500 and far.hp < 500 and behind.hp == 500, "magic explodes with local splash, not whole-room damage")
	check(near.arsenal_slow_time == 2.0 and near.arsenal_slow > 0.0, "magic applies its distinct temporary slow")
	# Measure actual movement, not just the status field.
	prepare("staff")
	near = fixture(Vector2(120, 0))
	game.world.creatures.prepare(near)
	var origin: Vector2 = near.position
	near.arsenal_slow = 0.5
	near.arsenal_slow_time = 2.0
	game._update_enemies(0.25)
	var slow_distance: float = near.position.distance_to(origin)
	near.position = origin
	near.arsenal_slow_time = 0.0
	game._update_enemies(0.25)
	check(slow_distance > 0 and near.position.distance_to(origin) > slow_distance, "magical slow reduces real enemy movement and expires")
	var stats: Dictionary = arsenal.stats()
	stats.crit = 1.0
	near = fixture(Vector2(40, 0))
	game.combat.hit_enemy(near, stats, Vector2.RIGHT)
	check(near.hp == 500 - roundi(stats.damage * stats.critical_multiplier), "critical chance resolves actual amplified damage")
	check(game.combat.damage_numbers.back().critical, "critical feedback uses the same resolved hit")
	# A pillar separates adjacent floor cells in room four.
	prepare("bow")
	game.world.ruins.current_room = 4
	game.player.position = game.world.ruins.point(4, Vector2i(6, 5))
	near = fixture(game.world.ruins.point(4, Vector2i(8, 5)) - game.player.position)
	near.room = 4
	game.player.do_attack()
	game.combat.tick(0.5)
	check(near.hp == 500 and game.combat.projectiles.is_empty(), "arrows are blocked by real dungeon pillars even in a long frame")
	prepare("axe")
	game.world.ruins.current_room = 4
	game.player.position = game.world.ruins.point(4, Vector2i(6, 5))
	near = fixture(Vector2(64, 0))
	near.room = 4
	game.player.do_attack()
	game.combat.tick(0.21)
	check(near.hp == 500, "axe cannot cleave through a solid pillar")
	prepare("staff")
	game.world.ruins.current_room = 4
	game.player.position = game.world.ruins.point(4, Vector2i(6, 5))
	game.arsenal.ranks.staff = 2
	game._sync_progression(false)
	near = fixture(Vector2(12, 0))
	near.room = 4
	far = fixture(Vector2(64, 0))
	far.room = 4
	game.player.do_attack()
	game.combat.tick(0.1)
	check(near.hp < 500 and far.hp == 500, "magical splash respects intervening walls")
	prepare("staff")
	game.world.ruins.current_room = 0
	game.player.do_attack()
	game.world.ruins.current_room = 1
	game.combat.tick(0.1)
	check(game.combat.projectiles.is_empty(), "room transition cancels old projectiles")
	game.world.ruins.current_room = 0
	prepare("bow")
	near = fixture(Vector2(100, 0))
	near.room = 1
	game.player.do_attack()
	game.combat.tick(0.7)
	check(near.hp == 500, "projectile cannot damage enemies in another room")
	prepare("sword")
	game.player.stamina = 5
	game.player.do_attack()
	check(game.player.attack_timer == 0 and game.combat.swings.is_empty() and game.player.stamina == 5, "low stamina rejects attacks atomically")
	game.player.stamina = 100
	game.player.do_dodge()
	game.player.do_attack()
	check(game.combat.swings.is_empty(), "cannot attack during dodge")
	game.player.dodge_timer = 0
	game.xp = 0
	game.player.health = 70
	game.award_xp(60)
	status.refresh()
	check("Ур. 2" in status.level_label.text and "Ранг 1" in status.weapon_label.text, "HUD follows real progression and equipped rank")
	check(arsenal.level() == 2 and game.player.max_health == 110 and game.player.health == 80, "XP level grants health growth without a free full heal")
	check(game.player.max_stamina == 103.0 and game.player.armor == 1 and arsenal.stats().damage == 30, "level increases stamina armor and attack")
	game.player.equipment_armor_bonus = 4
	game._sync_progression(false)
	check(game.player.armor == 5, "equipment armor bonus composes with level defense")
	game.player.equipment_armor_bonus = 0
	game._sync_progression(false)
	game.player.take_damage(10)
	check(game.player.health == 71, "armor reduces actual incoming damage")
	game.xp += 100
	check(arsenal.level() == 3 and game.player.max_health == 120, "legacy dungeon XP assignments also level the hero")
	game.award_xp(1000000)
	check(arsenal.level() == 20 and arsenal.xp_to_next() == 0, "large XP grants are bounded at the explicit level cap")
	prepare("axe")
	game.wood = 0
	game.stone = 0
	game.coins = 0
	game.upgrade_weapon()
	check(game.weapon_level == 1, "unaffordable upgrade leaves rank unchanged")
	game.wood = 1000
	game.stone = 1000
	game.coins = 1000
	var base: Dictionary = arsenal.stats()
	game.upgrade_weapon()
	check(game.weapon_level == 2 and arsenal.ranks.sword == 1, "upgrade affects only equipped weapon")
	check(arsenal.stats().damage > base.damage and arsenal.stats().cooldown < base.cooldown and arsenal.stats().reach > base.reach, "upgrades improve damage speed and reach")
	for count in range(3):
		game.upgrade_weapon()
	var wood_before: int = game.wood
	game.upgrade_weapon()
	check(game.weapon_level == 5 and game.wood == wood_before, "max rank rejects extra upgrades without charging resources")
	game._save_game()
	var saved_stamina: float = game.player.stamina
	game.combat.attack(arsenal.stats("bow"))
	game.xp = 0
	arsenal.ranks.axe = 1
	game._load_game()
	check(game.arsenal.active_id == "axe" and game.weapon_level == 5 and game.arsenal.ranks.bow == 3, "active weapon and independent ranks persist")
	check(arsenal.level() == 20 and game.player.max_health == 290 and game.player.armor == 19, "XP-derived hero stats are restored")
	check(game.player.stamina == saved_stamina, "remaining stamina also persists across save/load")
	check(game.combat.projectiles.is_empty() and game.combat.swings.is_empty(), "loading discards transient attacks instead of duplicating damage")
	# Recreate the scene, not just load into its existing references.
	game.queue_free()
	await process_frame
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = SAVE
	root.add_child(game)
	await physics_frame
	game.set_process(false)
	game.combat.set_process(false)
	game.player.set_physics_process(false)
	check(game.arsenal.active_id == "axe" and game.weapon_level == 5 and game.arsenal.level() == 20, "progression survives a real fresh scene restart")
	for pair in [[KEY_1, "sword"], [KEY_2, "axe"], [KEY_3, "bow"], [KEY_4, "staff"]]:
		await key(pair[0])
		check(game.arsenal.active_id == pair[1], "real keyboard event equips " + pair[1])
	game.player.camera.position_smoothing_enabled = false
	for id in ["bow", "staff"]:
		prepare(id)
		game.player.camera.reset_smoothing()
		near = fixture(Vector2(230, 0))
		await process_frame
		var screen: Vector2 = game.world.get_global_transform_with_canvas() * near.position
		await click(screen)
		check(game.combat.projectiles.size() == 1 and near.hp == 500, "real desktop click launches aimed " + id + " without HUD interception")
		check(game.player.facing.dot(Vector2.RIGHT) > 0.999, "mouse aim is exact after viewport/window coordinate scaling for " + id)
		game.combat.tick(0.9)
		check(near.hp < 500, "mouse-aimed " + id + " projectile reaches the clicked enemy")
	prepare("bow")
	near = fixture(Vector2(160, 0))
	game.set_process(true)
	await key(KEY_F)
	game.set_process(false)
	check(game.combat.projectiles.size() == 1, "real F key launches the equipped ranged weapon")
	game.combat.tick(0.5)
	check(near.hp < 500, "keyboard ranged attack resolves collision and damage")
	game.equip_weapon("staff")
	game._toggle_pause()
	await key(KEY_1)
	game.player.attack_timer = 0
	game.player.do_attack()
	check(game.arsenal.active_id == "staff" and game.player.attack_timer == 0, "paused desktop input cannot equip or attack")
	game._toggle_pause()
	# Legacy save migration keeps existing sword rank and derives levels from old XP.
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "weapon_level", 3)
	cfg.set_value("progress", "xp", 160)
	cfg.set_value("player", "health", 95)
	cfg.save(SAVE)
	game._load_game()
	check(game.arsenal.active_id == "sword" and game.weapon_level == 3 and game.arsenal.ranks.staff == 1, "legacy save migrates sword only; other weapons start at rank one")
	check(game.arsenal.level() == 3 and game.player.health == 95 and game.player.max_health == 120, "legacy XP restores levels without altering saved health")
	var broken := {"active_id": "unknown", "ranks": {"sword": -5, "axe": 200}}
	game.arsenal.restore(broken)
	check(game.arsenal.active_id == "sword" and game.arsenal.ranks.sword == 1 and game.arsenal.ranks.axe == 5, "unknown IDs and invalid ranks are safely bounded")
	DirAccess.remove_absolute(SAVE)
	game.queue_free()
	await create_timer(0.3).timeout
	print("CAT KINGDOM ARSENAL: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)

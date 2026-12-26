extends SceneTree
## Runs against temporary integration.patch, using the public player/combat/save path.
const SAVE := "user://bog_shrine_test.save"
var game: Node
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		printerr("BOG FAILED: " + text)
		quit(1)
		assert(ok,text)
	print("BOG OK: " + text)

func use_at(room: int, cell: Vector2i) -> void:
	game.world.bog.enter(game,room,cell)
	game.player.stamina = game.player.max_stamina
	game.player.gather()

func reload_game() -> void:
	if game != null:
		game.queue_free()
		await process_frame
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = SAVE
	root.add_child(game)
	await physics_frame
	game.set_process(false)
	game.player.set_physics_process(false)

func _run() -> void:
	DirAccess.remove_absolute(SAVE)
	DirAccess.remove_absolute(SAVE + ".bak")
	await reload_game()
	var bog: KingdomBogShrine = game.world.bog
	check(bog.rooms.size()==4 and bog.boss_texture.get_width()==384, "four authored tile rooms and original phased guardian sprites load")
	check(not bog.active and not bog.reward_claimed, "new shrine does not alter existing ruins or grant early reward")
	check_routes(bog)
	await physics_frame
	check_physics(bog)
	await check_movement(bog)
	game.player.in_dungeon = false
	bog.active = false
	game.player.position = game.world.walk_grid.nearest_reachable(bog.ENTRY)
	check(game.player.position.distance_to(bog.ENTRY) < 88, "sunken marsh gate is reachable on existing overworld walk grid")
	game.player.stamina = 100
	game.player.gather()
	check(bog.active and bog.current_room==0, "normal E gather enters shrine at real marsh gate")
	var old_berries: int = game.berries
	var old_coins: int = game.coins
	use_at(0,Vector2i(5,15))
	use_at(0,Vector2i(5,15))
	check(game.berries == old_berries+5 and game.coins==old_coins+16, "supply chest grants healing exactly once")
	use_at(0,Vector2i(15,6))
	check("Два затвора" in game.toast_label.text and "южными" in game.toast_label.text, "Russian inscription explains progression and secret")
	use_at(0,Vector2i(15,17))
	check(bog.secret_open and bog.current_room==0, "root clue reveals secret before transition")
	use_at(0,Vector2i(15,17))
	check(bog.current_room==3, "revealed root passage enters optional fourth room")
	use_at(3,Vector2i(24,10))
	var secret_coins: int = game.coins
	use_at(3,Vector2i(24,10))
	check(bog.secret_claimed and game.coins==secret_coins, "secret loot cannot duplicate")
	use_at(3,Vector2i(2,10))
	check(bog.current_room==0, "secret route returns to correct authored room")
	use_at(0,Vector2i(27,10))
	check(bog.current_room==1, "E room door enters the sluice hall")
	use_at(1,Vector2i(27,10))
	check(bog.current_room==1, "arena door blocks bypassing the two valves")
	use_at(1,Vector2i(5,5))
	use_at(1,Vector2i(5,5))
	check(bog.valves.size()==1, "western valve cannot count twice")
	await reload_game()
	bog=game.world.bog
	check(bog.active and bog.current_room==1 and bog.valves==["west"], "partial valve progress and active room survive scene recreation")
	check(bog.secret_claimed and bog.supply_claimed and game.coins==secret_coins, "loot and secret survive real ConfigFile reload")
	use_at(1,Vector2i(25,15))
	check(bog.valves.size()==2, "both reachable valves release arena")
	use_at(1,Vector2i(27,10))
	check(bog.current_room==2 and game.combat.context()==102, "arena has isolated combat context distinct from ancient ruins")
	use_at(2,Vector2i(15,4))
	check(not bog.reward_claimed, "living Bog Guardian protects unique charm")
	var boss: Dictionary = bog.guardian()
	check(not boss.is_empty() and boss.alive and boss.kind=="boss", "one stable-ID boss uses normal combat target seam")
	# Ring warning -> escape -> no damage. These are declared fixtures, not gameplay proof.
	game.player.health=100
	game.player.invulnerable_timer=0
	bog.cancel_attacks()
	bog.cooldown=0
	bog.attack_index=0
	game.player.position=boss.position+Vector2(120,0)
	bog.tick(game,0.01)
	check(bog.attack_name=="ring" and bog.attack_clock>1.1 and game.player.health==100, "phase one clearly warns before annular impact")
	game.player.position=boss.position+Vector2(40,0)
	bog.tick(game,1.3)
	check(game.player.health==100 and bog.recovery>1.8, "ring centre is safe and impact opens a long punish window")
	bog.cancel_attacks()
	bog.cooldown=0
	bog.attack_index=0
	game.player.position=boss.position+Vector2(120,0)
	bog.tick(game,0.01)
	bog.tick(game,1.3)
	check(game.player.health==100-maxi(1,26-game.player.armor), "staying in declared ring annulus deals combat damage")
	var health: int = game.player.health
	bog.cancel_attacks()
	bog.cooldown=0
	bog.attack_index=0
	bog.tick(game,0.01)
	game.player.invulnerable_timer=1
	bog.tick(game,1.3)
	check(game.player.health==health, "dodge invulnerability avoids ring impact")
	game.player.invulnerable_timer=0
	game.player.health=1
	bog.cancel_attacks()
	bog.cooldown=0
	bog.attack_index=0
	bog.tick(game,0.01)
	bog.tick(game,1.3)
	check(bog.current_room==0 and game.player.health==60 and bog.attack_name=="" and bog.pulses.is_empty() and bog.recovery==0, "lethal telegraphed impact respawns safely without recreating a cancelled threat")
	bog.enter(game,2)
	game.player.health=health
	game.player.invulnerable_timer=0
	# Seeds lock the original target; moving after warning is meaningful.
	bog.cancel_attacks()
	bog.cooldown=0
	bog.attack_index=1
	game.player.position=bog.point(2,Vector2i(10,10))
	bog.tick(game,0.01)
	var locked: Vector2 = bog.marks[0]
	game.player.position+=Vector2(0,100)
	bog.tick(game,1.3)
	check(bog.pulses[-1].marks[0]==locked and game.player.health==health, "seed marks lock at telegraph start and can be escaped")
	boss.hp=260
	bog.cancel_attacks()
	bog.cooldown=0
	bog.attack_index=1
	bog.tick(game,0.01)
	check(bog.phase==2 and bog.marks.size()==3 and bog.attack_clock<1.1, "phase two adds three locked seeds and quicker warnings")
	bog.cancel_attacks()
	bog.cooldown=0
	bog.attack_index=2
	game.player.position=boss.position+Vector2(80,80)
	bog.tick(game,0.01)
	check(bog.attack_name=="roots", "phase two introduces a genuinely different cross-root attack")
	bog.tick(game,1.2)
	check(game.player.health==health, "cross-root diagonals are safe")
	boss.hp=110
	bog.cancel_attacks()
	bog.cooldown=0
	bog.attack_index=2
	bog.tick(game,0.01)
	check(bog.phase==3 and bog.attack_clock>=0.85 and bog.attack_clock<0.9, "final phase retains readable minimum warning while tightening pace")
	game.player.position=boss.position+Vector2(100,0)
	bog.tick(game,1.0)
	check(game.player.health==health-maxi(1,29-game.player.armor), "remaining in cross lane is punished")
	# Real player attacks go through shared KingdomCombat, not direct hp assignment.
	bog.cancel_attacks()
	boss.hp=420
	game.player.position=boss.position+Vector2(0,45)
	game.player.facing=Vector2.UP
	game.player.attack_timer=0
	game.player.stamina=100
	game.combat.rng.seed=919
	var hp: int=boss.hp
	game.player.do_attack()
	var shield_damage: int=hp-boss.hp
	check(shield_damage>0 and shield_damage<game.weapon_profile().damage, "normal player attack respects armoured carapace")
	bog.recovery=2
	game.player.attack_timer=0
	game.player.stamina=100
	hp=boss.hp
	game.player.do_attack()
	check(hp-boss.hp>shield_damage, "normal attack does more damage during exposed recovery")
	var attacks:=0
	while boss.alive and attacks<80:
		game.player.attack_timer=0
		game.player.stamina=100
		game.player.do_attack()
		attacks+=1
	check(not boss.alive and bog.boss_defeated and not game.boss_defeated, "normal combat defeat persists without completing ancient ruins story")
	check(bog.attack_name=="" and bog.pulses.is_empty(), "boss death cancels all pending threats")
	use_at(2,Vector2i(15,4))
	var reward_coins: int=game.coins
	var reward_xp: int=game.xp
	use_at(2,Vector2i(15,4))
	check(bog.reward_claimed and game.coins==reward_coins and game.xp==reward_xp, "unique charm and completion rewards are exactly once")
	game.player.stamina=100
	game.player.dodge_cooldown=0
	bog.previous_dodge=false
	game.player.do_dodge()
	bog.tick(game,0.01)
	var refund: float=game.player.stamina
	bog.tick(game,0.01)
	check(is_equal_approx(refund,88) and game.player.stamina==refund, "charm refunds exactly six stamina per real dodge, not every tick")
	game.player.dodge_timer=0
	bog.tick(game,0)
	game._save_game()
	await reload_game()
	bog=game.world.bog
	boss=bog.guardian()
	check(bog.reward_claimed and bog.boss_defeated and not boss.alive and game.coins==reward_coins, "unique reward and defeated boss survive real reload with no regrant")
	game.player.stamina=100
	game.player.dodge_cooldown=0
	game.player.do_dodge()
	bog.tick(game,0)
	check(game.player.stamina==88, "saved charm still modifies actual dodge after reload")
	game.player.invulnerable_timer=0
	game._damage_player(1000,"fixture")
	check(bog.active and bog.current_room==0 and game.player.health==60, "shrine death returns to its own safe checkpoint, not ruins")
	check(bog.reward_claimed and bog.valves.size()==2, "death preserves valves, secret and unique charm")
	check(game.player.visual_action == "death", "integrated hero preserves its full collapse after checkpoint transition")
	# The fixture freezes physics. Let the actual hero's intentional collapse
	# finish before attempting another gameplay action; do not erase its pose.
	game.player.set_physics_process(true)
	for frame in range(60):
		await physics_frame
	game.player.set_physics_process(false)
	check(game.player.visual_action != "death", "actual physics ends collapse and re-enables normal controls")
	use_at(0,Vector2i(2,10))
	check(not bog.active and not game.player.in_dungeon and game.player.position.x<3200, "normal shrine exit restores overworld movement and camera")
	game.player.dodge_timer=0
	bog.tick(game,0)
	game.player.stamina=100
	game.player.dodge_cooldown=0
	game.player.do_dodge()
	bog.tick(game,0)
	check(game.player.stamina==88, "unique reward also works outside the expansion")
	game.world.ruins.enter(game,0)
	check(not bog.active and game.combat.context()==0 and game.world.ruins.rooms.size()==6, "existing ancient ruins remain separate and playable")
	print("CAT KINGDOM BOG: %d checks passed" % checks)
	DirAccess.remove_absolute(SAVE)
	DirAccess.remove_absolute(SAVE+".bak")
	game.queue_free()
	await create_timer(0.3).timeout
	quit()

func check_routes(bog: KingdomBogShrine) -> void:
	for room in range(4):
		var start:=Vector2i(4,10)
		var queue: Array[Vector2i]=[start]
		var reached: Dictionary={start:true}
		var head:=0
		while head<queue.size():
			var c:=queue[head]
			head+=1
			for step: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var next:=c+step
				if not reached.has(next) and bog.is_walkable(bog.point(room,next)):
					reached[next]=true
					queue.append(next)
		var accessible:=true
		for obj in bog.objects(room):
			accessible=accessible and reached.has(obj.cell)
		check(reached.size()>300 and accessible,"room %d: every authored exit, valve, secret and reward reachable" % room)

func check_physics(bog: KingdomBogShrine) -> void:
	var query:=PhysicsShapeQueryParameters2D.new()
	var shape:=CapsuleShape2D.new()
	shape.radius=9.5
	shape.height=21
	query.shape=shape
	query.collision_mask=1
	query.exclude=[game.player.get_rid()]
	var space=game.world.get_world_2d().direct_space_state
	var conflicts:=0
	var open_cells:=0
	var barriers:=0
	for room in range(4):
		for y in range(20):
			for x in range(30):
				var p:=bog.point(room,Vector2i(x,y))
				query.transform=Transform2D(0,p)
				var hit: bool=not space.intersect_shape(query,1).is_empty()
				if bog.is_walkable(p):
					open_cells+=1
					if hit:
						conflicts+=1
				elif hit:
					barriers+=1
	check(conflicts==0 and open_cells>1500 and barriers>500,"actual TileMap physics agrees with %d open cells and %d barriers" % [open_cells,barriers])

func check_movement(bog: KingdomBogShrine) -> void:
	bog.enter(game,1,Vector2i(6,10))
	game.player.set_physics_process(true)
	Input.action_press("move_right")
	for frame in range(120):
		await physics_frame
	Input.action_release("move_right")
	check(game.player.position.x>bog.point(1,Vector2i(15,10)).x,"actual WASD crosses authored bridge between flooded channels")
	bog.enter(game,1,Vector2i(7,6))
	Input.action_press("move_right")
	for frame in range(35):
		await physics_frame
	Input.action_release("move_right")
	check(game.player.position.x<bog.point(1,Vector2i(8,6)).x,"actual WASD cannot walk through flooded channel")
	game.player.facing=Vector2.RIGHT
	game.player.stamina=100
	game.player.dodge_cooldown=0
	game.player.do_dodge()
	for frame in range(20):
		await physics_frame
	check(game.player.position.x<bog.point(1,Vector2i(8,6)).x,"actual dodge cannot tunnel through channel collision")
	game.player.set_physics_process(false)

extends SceneTree
## One initial fixture at the marsh gate. Thereafter only parsed WASD/E/F/Space/R
## keyboard events drive a normal unpaused game. No hp, loot, boss or flag edits.
var game: Node
var output := "/tmp/bog-proof"
var held: Dictionary = {}
var actions := 0
var walked_frames := 0
var shots: Dictionary = {}

func _initialize() -> void:
	call_deferred("_run")

func ensure(ok: bool, text: String) -> bool:
	print(("BOG WALK OK: " if ok else "BOG WALK FAILED: ") + text)
	if not ok:
		quit(1)
	return ok

func event(code: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	Input.parse_input_event(e)

func key(code: int) -> void:
	event(code,true)
	actions+=1
	await create_timer(0.06).timeout
	event(code,false)
	await create_timer(0.06).timeout

func move(v: Vector2) -> void:
	var wanted: Dictionary={KEY_D:v.x>0.2,KEY_A:v.x < -0.2,KEY_S:v.y>0.2,KEY_W:v.y < -0.2}
	for code in wanted:
		if bool(wanted[code])!=bool(held.get(code,false)):
			event(code,wanted[code])
			held[code]=wanted[code]

func capture(title: String) -> void:
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_png(output.path_join(title+".png"))
	print("BOG CAPTURE ",title," hp=",game.player.health," stamina=",game.player.stamina)

func walk(room: int, cell: Vector2i) -> bool:
	var bog: KingdomBogShrine=game.world.bog
	if not ensure(bog.active and bog.current_room==room,"navigate room %d to %s" % [room,cell]):
		return false
	var grid:=AStarGrid2D.new()
	grid.region=Rect2i(0,0,30,20)
	grid.cell_size=Vector2(32,32)
	grid.offset=bog.ORIGINS[room]+Vector2(16,16)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	for y in range(20):
		for x in range(30):
			grid.set_point_solid(Vector2i(x,y),not bog.is_walkable(grid.get_point_position(Vector2i(x,y))))
	var start:=Vector2i(((game.player.position-bog.ORIGINS[room])/32).floor())
	var path:=grid.get_point_path(start,cell)
	if not ensure(not path.is_empty(),"real route available"):
		return false
	for waypoint in path:
		var frames:=0
		while game.player.position.distance_to(waypoint)>3.5:
			move((waypoint-game.player.position).normalized())
			await physics_frame
			walked_frames+=1
			frames+=1
			if frames>120:
				move(Vector2.ZERO)
				return ensure(false,"keyboard path stalled at %s toward %s" % [game.player.position,waypoint])
	move(Vector2.ZERO)
	await physics_frame
	return true

func use(room: int, cell: Vector2i) -> bool:
	if not await walk(room,cell):
		return false
	await key(KEY_E)
	return true

func fight() -> bool:
	var bog: KingdomBogShrine=game.world.bog
	var boss:=bog.guardian()
	var ticks:=0
	while boss.alive:
		ticks+=1
		if not bog.active or bog.current_room!=2:
			return ensure(false,"arena no longer active")
		if ticks>18000:
			return ensure(false,"boss battle time limit")
		if game.player.health<65 and game.berries>0:
			move(Vector2.ZERO)
			await key(KEY_R)
		var p: Vector2=game.player.position
		var centre: Vector2=boss.position
		var desired: Vector2=centre+Vector2(0,48)
		if bog.attack_name=="seeds":
			var unsafe:=false
			for mark in bog.marks:
				if p.distance_to(mark)<78:
					unsafe=true
			if unsafe:
				desired=centre+Vector2(-100,92)
				for mark in bog.marks:
					if desired.distance_to(mark)<82:
						desired=centre+Vector2(100,-92)
			else:
				desired=p
		elif bog.attack_name=="roots":
			desired=centre+Vector2(-50,50)
		var delta: Vector2=desired-p
		if delta.length()>6:
			move(delta.normalized())
		else:
			move(Vector2.ZERO)
		if bog.attack_name=="ring" and bog.attack_clock<0.2 and p.distance_to(centre)>65 and p.distance_to(centre)<190 and game.player.dodge_cooldown<=0 and game.player.stamina>=18:
			await key(KEY_SPACE)
		var tag: String="phase-%d-%s" % [bog.phase,bog.attack_name]
		if bog.attack_name!="" and not shots.has(tag) and bog.attack_clock<0.65:
			shots[tag]=true
			await capture(tag)
		var want_more_proof: bool=bog.phase==3 and not shots.has("phase-3-roots")
		if bog.recovery>0.15 and not want_more_proof and p.distance_to(centre)<70 and game.player.attack_timer<=0 and game.player.stamina>=12:
			move((centre-game.player.position).normalized())
			await physics_frame
			move(Vector2.ZERO)
			await key(KEY_F)
		if bog.current_room!=2:
			return ensure(false,"player died during unmodified keyboard battle")
		await physics_frame
	move(Vector2.ZERO)
	return ensure(bog.boss_defeated,"keyboard combat defeats three-phase Bog Guardian")

func _run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty():
		output=args[0]
	DirAccess.make_dir_recursive_absolute(output)
	game=load("res://scenes/main.tscn").instantiate()
	game.save_path="user://bog_keyboard_proof.save"
	DirAccess.remove_absolute(game.save_path)
	DirAccess.remove_absolute(game.save_path+".bak")
	root.add_child(game)
	await create_timer(0.2).timeout
	# Sole scenario fixture: walking proof begins at the existing sunken gate.
	game.player.position=game.world.walk_grid.nearest_reachable(game.world.bog.ENTRY)
	game.player.camera.reset_smoothing()
	await create_timer(0.2).timeout
	await capture("00-marsh-gate")
	await key(KEY_E)
	if not ensure(game.world.bog.active,"E enters shrine from existing marsh"):
		return
	await capture("01-shrine-entry")
	if not await use(0,Vector2i(5,15)):
		return
	if not await use(0,Vector2i(15,6)):
		return
	await capture("02-inscription")
	if not await use(0,Vector2i(15,17)):
		return
	await key(KEY_E)
	if not await use(3,Vector2i(24,10)):
		return
	if not ensure(game.world.bog.secret_claimed,"keyboard finds and loots optional secret"):
		return
	await capture("03-secret")
	if not await use(3,Vector2i(2,10)):
		return
	if not await use(0,Vector2i(27,10)):
		return
	if not await use(1,Vector2i(5,5)):
		return
	if not await walk(1,Vector2i(15,10)):
		return
	await capture("04-sluice-bridge")
	if not await use(1,Vector2i(25,15)):
		return
	await capture("05-valves-open")
	if not await use(1,Vector2i(27,10)):
		return
	if not await fight():
		return
	await capture("06-guardian-fallen")
	if not await use(2,Vector2i(15,4)):
		return
	if not ensure(game.world.bog.reward_claimed,"keyboard retrieves unique coal charm"):
		return
	await capture("07-charm-earned")
	var coins_before: int=game.coins
	# Recreate a fresh game scene from the auto-save, not a restore fixture.
	game.queue_free()
	await process_frame
	game=load("res://scenes/main.tscn").instantiate()
	game.save_path="user://bog_keyboard_proof.save"
	root.add_child(game)
	await create_timer(0.3).timeout
	if not ensure(game.world.bog.reward_claimed and not game.world.bog.guardian().alive and game.coins==coins_before,"fresh game scene loads unique charm and dead guardian without duplicate loot"):
		return
	await key(KEY_E)
	if not ensure(game.coins==coins_before,"normal repeated E cannot grant completion reward twice"):
		return
	await capture("08-saved-charm")
	if not await use(2,Vector2i(2,10)):
		return
	if not await use(1,Vector2i(2,10)):
		return
	if not await use(0,Vector2i(2,10)):
		return
	if not ensure(not game.player.in_dungeon and not game.world.bog.active,"keyboard path returns to existing overworld"):
		return
	await key(KEY_SPACE)
	await capture("09-return-with-charm")
	print("BOG KEYBOARD PROOF PASSED: actions=%d walked_physics_frames=%d health=%d coins=%d xp=%d" % [actions,walked_frames,game.player.health,game.coins,game.xp])
	game.queue_free()
	await create_timer(0.4).timeout
	quit()

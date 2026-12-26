extends Node2D
class_name KingdomBogShrine
## Authored Ember Marsh side-dungeon. Room IDs 100..103 cannot collide with ruins.
## Caller owns input, common combat and saves; all shrine rules live here.
const CELL := 32
const SIZE := Vector2i(30, 20)
const ENTRY := Vector2(2992, 2848)
const ORIGINS := [Vector2(7008, 256), Vector2(8064, 256), Vector2(9120, 256), Vector2(10176, 256)]
const TITLES := ["Пристань углей", "Зал двух затворов", "Сердце трясины", "Сад забытых огней"]
const BOSS_ID := "ember_bog_guardian"
const BASE := "res://bog/assets/"
var active := false
var current_room := 0
var visited: Array[int] = []
var valves: Array[String] = []
var secret_open := false
var secret_claimed := false
var boss_defeated := false
var reward_claimed := false
var supply_claimed := false
var rooms: Array[Dictionary] = []
var layers: Array[TileMapLayer] = []
var hint := ""
var clock := 0.0
var cooldown := 1.2
var attack_clock := 0.0
var attack_name := ""
var attack_index := 0
var recovery := 0.0
var phase := 1
var marks: Array[Vector2] = []
var pulses: Array[Dictionary] = []
var hazard_cooldown := 0.0
var previous_dodge := false
var boss_texture: Texture2D
var props: Texture2D
var ring_texture: Texture2D
var mark_texture: Texture2D
var root_texture: Texture2D
var game: Node

func _ready() -> void:
	name = "BogShrine"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	boss_texture = load(BASE + "bog_guardian.png")
	props = load(BASE + "shrine_props.png")
	ring_texture = load(BASE + "warning_ring.png")
	mark_texture = load(BASE + "root_mark.png")
	root_texture = load(BASE + "root_lane.png")
	var tile_set := _tiles()
	for room in range(4):
		_build_room(room, tile_set)

func point(room: int, cell: Vector2i) -> Vector2:
	return ORIGINS[room] + Vector2(cell) * CELL + Vector2.ONE * 16

func bounds(room: int) -> Rect2:
	return Rect2(ORIGINS[clampi(room, 0, 3)], Vector2(SIZE * CELL))

func contains(p: Vector2) -> bool:
	for room in range(4):
		if bounds(room).has_point(p):
			return true
	return false

func _tiles() -> TileSet:
	var tiles := TileSet.new()
	tiles.tile_size = Vector2i(16, 16)
	tiles.add_physics_layer()
	tiles.set_physics_layer_collision_layer(0, 1)
	tiles.set_physics_layer_collision_mask(0, 0)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = load(BASE + "shrine_tiles.png")
	atlas.texture_region_size = Vector2i(16, 16)
	tiles.add_source(atlas, 0)
	for x in range(16):
		var c := Vector2i(x, 0)
		atlas.create_tile(c)
		if x in [8, 9, 10, 11]:
			var data := atlas.get_tile_data(c, 0)
			data.add_collision_polygon(0)
			data.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-8,-8), Vector2(8,-8), Vector2(8,8), Vector2(-8,8)]))
	return tiles

func _fill(solid: Dictionary, rect: Rect2i, tile: int) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			solid[Vector2i(x,y)] = tile

func _build_room(room: int, tile_set: TileSet) -> void:
	var solid := {}
	for y in range(SIZE.y):
		for x in range(SIZE.x):
			if x == 0 or x == 29 or y < 2 or y == 19:
				solid[Vector2i(x,y)] = 10 if y < 2 else 11
	if room == 0:
		_fill(solid, Rect2i(8, 4, 4, 5), 8)
		_fill(solid, Rect2i(8, 13, 4, 4), 8)
		_fill(solid, Rect2i(19, 4, 4, 5), 8)
		_fill(solid, Rect2i(19, 13, 4, 4), 8)
	elif room == 1:
		_fill(solid, Rect2i(8, 2, 3, 17), 9)
		_fill(solid, Rect2i(19, 2, 3, 17), 9)
		for x in range(8, 22):
			for y in range(9, 12):
				solid.erase(Vector2i(x,y))
	elif room == 2:
		_fill(solid, Rect2i(3, 4, 4, 3), 8)
		_fill(solid, Rect2i(23, 4, 4, 3), 8)
		_fill(solid, Rect2i(3, 15, 4, 2), 8)
		_fill(solid, Rect2i(23, 15, 4, 2), 8)
	else:
		_fill(solid, Rect2i(10, 5, 10, 3), 8)
		_fill(solid, Rect2i(10, 14, 10, 3), 8)
	rooms.append({"solid": solid})
	var layer := TileMapLayer.new()
	layer.name = "BogRoom%d" % room
	layer.tile_set = tile_set
	layer.position = ORIGINS[room]
	layer.scale = Vector2(2,2)
	layer.z_index = -7
	for y in range(SIZE.y):
		for x in range(SIZE.x):
			var c := Vector2i(x,y)
			var tile := int(solid.get(c, posmod(x * 7 + y * 13 + room * 3, 4)))
			if not solid.has(c):
				if y in [9,10,11]:
					tile = 4 + posmod(x+y, 2)
				if room == 2 and c.distance_to(Vector2i(15,10)) < 5:
					tile = 12 + posmod(x+y, 4)
			layer.set_cell(c, 0, Vector2i(tile,0))
	add_child(layer)
	layers.append(layer)

func is_walkable(p: Vector2) -> bool:
	for room in range(4):
		if bounds(room).has_point(p):
			return not rooms[room].solid.has(Vector2i(((p - ORIGINS[room])/CELL).floor()))
	return false

func safe_position(p: Vector2) -> Vector2:
	return p if bounds(current_room).has_point(p) and is_walkable(p) else point(current_room, Vector2i(4,10))

func ensure_enemies(world: Node) -> void:
	if not 2 in visited and not boss_defeated:
		return
	for e in world.enemies:
		if e.get("uid", "") == BOSS_ID:
			if boss_defeated:
				e.alive = false
				e.hp = 0
			return
	world.enemies.append({"uid": BOSS_ID, "bog": true, "ruins": true, "room": 102, "kind": "boss",
		"position": point(2,Vector2i(19,10)), "hp": 420 if not boss_defeated else 0,
		"max_hp": 420, "alive": not boss_defeated, "respawn": 0.0})

func guardian() -> Dictionary:
	if game == null:
		return {}
	for e in game.world.enemies:
		if e.get("uid", "") == BOSS_ID:
			return e
	return {}

func cancel_attacks() -> void:
	attack_name = ""
	attack_clock = 0.0
	cooldown = 1.2
	recovery = 0.0
	marks.clear()
	pulses.clear()

func enter(host: Node, room: int = 0, cell := Vector2i(4,10)) -> void:
	game = host
	active = true
	current_room = clampi(room,0,3)
	if not current_room in visited:
		visited.append(current_room)
	ensure_enemies(game.world)
	cancel_attacks()
	game.combat.reset()
	game.player.in_dungeon = true
	game.player.dungeon_bounds = bounds(current_room)
	game.player.position = safe_position(point(current_room,cell))
	game.player.sync_camera_bounds()
	game.player.camera.reset_smoothing()
	game._update_hud()

func leave() -> void:
	cancel_attacks()
	game.combat.reset()
	active = false
	game.player.in_dungeon = false
	game.player.position = game.world.walk_grid.nearest_reachable(ENTRY + Vector2(-64,0))
	game.player.sync_camera_bounds()
	game.player.camera.reset_smoothing()
	game._show_toast("Пепельное болото · святилище осталось позади")

func objects(room: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if room == 0:
		result = [
			{"id":"out","cell":Vector2i(2,10),"prop":0,"label":"Вернуться в Пепельное болото"},
			{"id":"rest","cell":Vector2i(5,6),"prop":1,"label":"Отдохнуть у угольного огня"},
			{"id":"supplies","cell":Vector2i(5,15),"prop":2,"label":"Открыть припасы смотрителя"},
			{"id":"clue","cell":Vector2i(15,6),"prop":3,"label":"Прочитать летопись затворов"},
			{"id":"sluice","cell":Vector2i(27,10),"prop":0,"label":"Войти в зал двух затворов"},
			{"id":"secret","cell":Vector2i(15,17),"prop":4,"label":"Осмотреть огонь за корнями"}]
	elif room == 1:
		result = [
			{"id":"entry","cell":Vector2i(2,10),"prop":0,"label":"Вернуться к пристани"},
			{"id":"west","cell":Vector2i(5,5),"prop":5,"label":"Повернуть западный затвор"},
			{"id":"east","cell":Vector2i(25,15),"prop":5,"label":"Повернуть восточный затвор"},
			{"id":"arena","cell":Vector2i(27,10),"prop":0,"label":"Открыть врата стража"}]
	elif room == 2:
		result = [
			{"id":"retreat","cell":Vector2i(2,10),"prop":0,"label":"Отступить к затворам"},
			{"id":"reward","cell":Vector2i(15,4),"prop":6,"label":"Угольный оберег уже с тобой" if reward_claimed else "Забрать Угольный оберег"}]
	else:
		result = [
			{"id":"return","cell":Vector2i(2,10),"prop":0,"label":"Вернуться к пристани"},
			{"id":"secret_reward","cell":Vector2i(24,10),"prop":2,"label":"Открыть тайник огней"}]
	return result

func nearest(p: Vector2) -> Dictionary:
	var result := {}
	var distance := 70.0
	for obj in objects(current_room):
		var d := p.distance_to(point(current_room,obj.cell))
		if d < distance:
			result = obj
			distance = d
	return result

func interact(host: Node) -> bool:
	game = host
	if not active:
		if not game.player.in_dungeon and game.player.position.distance_to(ENTRY) < 88:
			enter(game)
			game._show_toast("Святилище трясины · затворы спят за мостами")
			game._save_game()
			return true
		return false
	var obj := nearest(game.player.position)
	if obj.is_empty():
		game._show_toast("Подойди к огню, затвору или вратам · E")
		return true
	match str(obj.id):
		"out": leave()
		"entry", "return": enter(game,0,Vector2i(24,10) if obj.id == "entry" else Vector2i(15,15))
		"sluice": enter(game,1)
		"retreat": enter(game,1,Vector2i(25,10))
		"arena":
			if valves.size() == 2:
				enter(game,2)
				game._show_toast("Страж трясины · кольцо перепрыгни, от меток отойди; бей после удара")
			else:
				game._show_toast("Врата скованы водой. Открой западный и восточный затворы")
		"west", "east":
			if not obj.id in valves:
				valves.append(obj.id)
				game._show_toast("Затвор открыт · %d / 2. Мосты остаются проходимыми" % valves.size())
			else:
				game._show_toast("Этот затвор уже открыт")
		"rest":
			game.player.heal(game.player.max_health)
			game.player.stamina = game.player.max_stamina
			game._show_toast("Угольный огонь восстановил силы")
		"clue":
			game._show_toast("«Два затвора усмирят воду. Огонь за южными корнями хранит тайник». Страж открыт после удара")
		"secret":
			if not secret_open:
				secret_open = true
				game._show_toast("За корнями открылся сад огней · E войти")
			else:
				enter(game,3)
		"supplies":
			if not supply_claimed:
				supply_claimed = true
				game.berries += 5
				game.coins += 16
				game._show_toast("Припасы: 5 ягод [R] и 16 монет")
			else:
				game._show_toast("Припасы уже забраны")
		"secret_reward":
			if not secret_claimed:
				secret_claimed = true
				game.coins += 55
				game.award_xp(40)
				game.berries += 3
				game._show_toast("Тайник забытых огней: 55 монет, 40 опыта и 3 ягоды")
			else:
				game._show_toast("Тайник уже открыт")
		"reward":
			if not boss_defeated:
				game._show_toast("Угольный оберег удерживает страж")
			elif not reward_claimed:
				reward_claimed = true
				game.coins += 60
				game.award_xp(120)
				game._show_toast("УГОЛЬНЫЙ ОБЕРЕГ · каждый рывок возвращает 6 сил · +60 монет, +120 опыта")
			else:
				game._show_toast("Угольный оберег с тобой · рывок возвращает 6 сил")
	var nearby := nearest(game.player.position)
	hint = "[E] " + str(nearby.label) if active and not nearby.is_empty() else ""
	game._update_hud()
	game._save_game()
	queue_redraw()
	return true

func enemy_defeated(_enemy: Dictionary) -> void:
	boss_defeated = true
	cancel_attacks()

func damage_multiplier(enemy: Dictionary) -> float:
	if not enemy.get("bog",false):
		return 1.0
	# The carapace is readable on the HUD and glowing boss sprite.
	return 1.0 if recovery > 0.0 else 0.45

func objective() -> String:
	if reward_claimed:
		return "Угольный оберег получен · каждый рывок возвращает 6 сил"
	if boss_defeated:
		return "Страж повержен · забери оберег у северного алтаря"
	if current_room == 2:
		return "Кольцо: внутрь/рывок · метки: отойди · корни: диагонали · бей после удара"
	if valves.size() < 2:
		return "Открой два затвора за мостами · E осмотреть · огонь и припасы на пристани"
	return "Врата открыты · в зале затворов иди на восток"

func boss_caption() -> String:
	var names := {"ring":"ОГНЕННОЕ КОЛЬЦО · шагни внутрь или рывок", "seeds":"ТОПЬ ПОМЕЧЕНА · отойди от огней", "roots":"КРЕСТ КОРНЕЙ · уйди с линий"}
	if attack_name != "":
		return names.get(attack_name,"")
	return "ПАНЦИРЬ ОТКРЫТ · атакуй!" if recovery > 0 else "ПАНЦИРЬ ЗАКРЫТ · жди удара"

func tick(host: Node, delta: float) -> void:
	game = host
	clock += delta
	var dodging: bool = game.player.dodge_timer > 0.0
	if reward_claimed and dodging and not previous_dodge:
		game.player.stamina = minf(game.player.max_stamina, game.player.stamina + 6.0)
		game.player.stamina_changed.emit(game.player.stamina)
	previous_dodge = dodging
	hazard_cooldown = maxf(0,hazard_cooldown-delta)
	for index in range(pulses.size()-1,-1,-1):
		pulses[index].time += delta
		if pulses[index].time > 0.45:
			pulses.remove_at(index)
	if not active:
		queue_redraw()
		return
	var obj := nearest(game.player.position)
	hint = "[E] " + str(obj.label) if not obj.is_empty() else "WASD движение · F / ЛКМ удар · Space рывок · R ягода"
	var e := guardian()
	if current_room == 2 and not e.is_empty() and e.alive:
		_tick_boss(e,delta)
	queue_redraw()

func _hurt(amount: int, text: String) -> void:
	if hazard_cooldown <= 0 and game.player.invulnerable_timer <= 0:
		hazard_cooldown = 0.65
		game._damage_player(amount,text)

func _start_attack(e: Dictionary) -> void:
	var sequence := ["ring","seeds"] if phase == 1 else ["ring","seeds","roots","seeds"]
	attack_name = sequence[attack_index % sequence.size()]
	attack_index += 1
	attack_clock = 1.25 if phase == 1 else (1.05 if phase == 2 else 0.88)
	marks.clear()
	if attack_name == "seeds":
		var p: Vector2 = game.player.position
		# Lock positions at the START of the warning, never track during impact.
		marks.append(p)
		if phase >= 2:
			for offset in [Vector2(-88,0),Vector2(88,0)]:
				var spot: Vector2 = p + offset
				if is_walkable(spot):
					marks.append(spot)
	elif attack_name == "roots":
		marks.append(e.position)

func _tick_boss(e: Dictionary, delta: float) -> void:
	phase = 1 if e.hp > e.max_hp * 0.66 else (2 if e.hp > e.max_hp * 0.33 else 3)
	if attack_name != "":
		attack_clock -= delta
		if attack_clock <= 0:
			var p: Vector2 = game.player.position
			var origin: Vector2 = e.position
			if attack_name == "ring":
				var d := p.distance_to(origin)
				if d >= 68 and d <= 178:
					_hurt(26,"Огненное кольцо! Внутри кольца безопасно · Space рывок")
			elif attack_name == "seeds":
				for mark in marks:
					if p.distance_to(mark) < 52:
						_hurt(23,"Удар топи! Уходи с помеченных огней")
			elif attack_name == "roots":
				if absf(p.x-origin.x) < 35 or absf(p.y-origin.y) < 35:
					_hurt(29,"Крест корней! Безопасны диагонали")
			# Damage can synchronously respawn at the landing. Do not recreate
			# the impact/recovery that enter() just cancelled in that call.
			if not active or current_room != 2:
				return
			pulses.append({"kind":attack_name,"marks":marks.duplicate(),"origin":origin,"time":0.0})
			attack_name = ""
			marks.clear()
			recovery = 1.85 if phase == 1 else (1.45 if phase == 2 else 1.15)
			cooldown = recovery + 0.35
	elif recovery > 0:
		recovery = maxf(0,recovery-delta)
		cooldown = maxf(0,cooldown-delta)
	else:
		cooldown = maxf(0,cooldown-delta)
		if cooldown <= 0:
			_start_attack(e)
		else:
			var offset: Vector2 = game.player.position-e.position
			if offset.length() > 82:
				game.world.move_enemy(e,offset.normalized() * delta * (44+phase*7))

func save_state() -> Dictionary:
	return {"version":1,"active":active,"room":current_room,"visited":visited.duplicate(),"valves":valves.duplicate(),
		"secret_open":secret_open,"secret_claimed":secret_claimed,"boss_defeated":boss_defeated,
		"reward_claimed":reward_claimed,"supply_claimed":supply_claimed}

func restore(data: Dictionary) -> void:
	active = bool(data.get("active",false))
	current_room = clampi(int(data.get("room",0)),0,3)
	visited.clear()
	for id in data.get("visited",[]):
		if id is int and id >= 0 and id < 4 and not id in visited:
			visited.append(id)
	valves.clear()
	for id in data.get("valves",[]):
		if id in ["west","east"] and not id in valves:
			valves.append(id)
	secret_open = bool(data.get("secret_open",false))
	secret_claimed = bool(data.get("secret_claimed",false))
	boss_defeated = bool(data.get("boss_defeated",false))
	reward_claimed = boss_defeated and bool(data.get("reward_claimed",false))
	supply_claimed = bool(data.get("supply_claimed",false))
	previous_dodge = false
	cancel_attacks()

func _prop(p: Vector2, column: int, tint := Color.WHITE) -> void:
	draw_texture_rect_region(props,Rect2(p-Vector2(32,72),Vector2(64,96)),Rect2(column*32,0,32,48),tint)

func _ring(p: Vector2, size: float, tint: Color) -> void:
	draw_texture_rect(ring_texture,Rect2(p-Vector2.ONE*size/2,Vector2.ONE*size),false,tint)

func _mark(p: Vector2, tint: Color) -> void:
	draw_texture_rect(mark_texture,Rect2(p-Vector2(52,52),Vector2(104,104)),false,tint)

func _warning(kind: String, origin: Vector2, points: Array, tint: Color) -> void:
	if kind == "ring":
		_ring(origin,356,tint)
	elif kind == "seeds":
		for p: Vector2 in points:
			_mark(p,tint)
	elif kind == "roots":
		for n in range(-30,31):
			var a := origin + Vector2(n*32,0)
			var b := origin + Vector2(0,n*32)
			if bounds(2).has_point(a) and is_walkable(a):
				draw_set_transform(a,PI/2)
				draw_texture_rect(root_texture,Rect2(-32,-32,64,64),false,tint)
				draw_set_transform(Vector2.ZERO)
			if bounds(2).has_point(b) and is_walkable(b):
				draw_texture_rect(root_texture,Rect2(b-Vector2(32,32),Vector2(64,64)),false,tint)

func draw_minimap(canvas: Control, rect: Rect2, player_position: Vector2) -> void:
	canvas.draw_string(canvas.get_theme_default_font(),Vector2(8,14),"СВЯТИЛИЩЕ ТРЯСИНЫ",HORIZONTAL_ALIGNMENT_LEFT,-1,9,Color("#e6d3aa"))
	var slots := [Vector2(0,0),Vector2(1,0),Vector2(2,0),Vector2(0,1)]
	var step := rect.size/Vector2(3,2)
	for link: Vector2i in [Vector2i(0,1),Vector2i(1,2),Vector2i(0,3)]:
		if link.y==3 and not secret_open:
			continue
		canvas.draw_line(rect.position+(slots[link.x]+Vector2(0.5,0.5))*step,rect.position+(slots[link.y]+Vector2(0.5,0.5))*step,Color("#788782"),2)
	for room in range(4):
		if room==3 and not secret_open:
			continue
		var box := Rect2(rect.position+slots[room]*step+Vector2(3,4),step-Vector2(7,9))
		canvas.draw_rect(box,Color("#66786a") if room in visited else Color("#25343e"))
		canvas.draw_rect(box,Color("#e3ad65") if room==current_room else Color("#516666"),false,1)
		if room in visited:
			canvas.draw_string(canvas.get_theme_default_font(),box.position+Vector2(4,12),str(room+1),HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("#e6d3aa"))
		if room==current_room:
			var fraction: Vector2 = (player_position-ORIGINS[room])/Vector2(SIZE*CELL)
			canvas.draw_circle(box.position+fraction*box.size,2,Color("#90e5d4"))

func _draw() -> void:
	if props == null:
		return
	# An original gate marker is also visible in the existing marsh.
	_prop(ENTRY,0)
	for room in range(4):
		for obj in objects(room):
			var col: int = obj.prop
			if obj.id in valves:
				col = 7
			if (obj.id == "supplies" and supply_claimed) or (obj.id == "secret_reward" and secret_claimed):
				col = 8
			if obj.id == "reward" and reward_claimed:
				col = 9
			_prop(point(room,obj.cell),col)
		for c in [Vector2i(2,3),Vector2i(27,3),Vector2i(2,17),Vector2i(27,17)]:
			_prop(point(room,c),10)
		for c in [Vector2i(13,3),Vector2i(17,3),Vector2i(13,18),Vector2i(17,18)]:
			_prop(point(room,c),11)
	var e := guardian()
	if e.is_empty():
		return
	if e.alive:
		var frame := int(clock*3) % 4
		var row := 0
		if attack_name != "":
			row = 1
		elif recovery > 0:
			row = 2
		draw_texture_rect_region(boss_texture,Rect2(e.position-Vector2(96,152),Vector2(192,192)),Rect2(frame*96,row*96,96,96))
		if active and current_room == 2:
			if attack_name != "":
				_warning(attack_name,e.position,marks,Color(1,0.78,0.48,0.7+0.3*sin(clock*18)))
			for pulse in pulses:
				_warning(pulse.kind,pulse.origin,pulse.marks,Color(1,0.34,0.12,1.0-float(pulse.time)/0.45))
	else:
		draw_texture_rect_region(boss_texture,Rect2(e.position-Vector2(96,152),Vector2(192,192)),Rect2(0,288,96,96),Color(1,1,1,0.7))

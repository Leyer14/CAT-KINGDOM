extends Control
class_name KingdomMiniMap
const VillageCatalog = preload("res://villagers/catalog.gd")
func _ready() -> void:
	custom_minimum_size = Vector2(180, 122)
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_left = -194
	offset_right = -14
	offset_top = 14
	offset_bottom = 136
	if DisplayServer.is_touchscreen_available():
		custom_minimum_size = Vector2(140, 96)
		anchor_left = 0.0
		anchor_right = 0.0
		offset_left = 8
		offset_right = 148
		offset_top = 270
		offset_bottom = 366
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
func _process(_delta: float) -> void:
	queue_redraw()
func _draw() -> void:
	var game := get_tree().get_first_node_in_group("game_root")
	if game == null or game.player == null or game.world == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("#10251fdd"), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color("#d9c18c"), false, 2.0)
	var map_rect := Rect2(8, 20, size.x - 16, size.y - 38)
	if game.player.in_dungeon:
		map_rect = Rect2(8, 20, size.x - 16, size.y - 28)
		draw_string(get_theme_default_font(), Vector2(8, 14), "ДРЕВНИЕ РУИНЫ", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#e6d3aa"))
		var slots := [Vector2(0, 0), Vector2(1, 0), Vector2(2, 0), Vector2(1, 1), Vector2(2, 1), Vector2(0, 1)]
		var dungeon: KingdomRuins = game.world.ruins
		var step := map_rect.size / Vector2(3, 2)
		for link: Vector2i in [Vector2i(0, 1), Vector2i(1, 2), Vector2i(1, 3), Vector2i(3, 4), Vector2i(0, 5)]:
			if link.y == 5 and not dungeon.secret_open:
				continue
			draw_line(map_rect.position + (slots[link.x]+Vector2(0.5, 0.5))*step, map_rect.position + (slots[link.y]+Vector2(0.5, 0.5))*step, Color("#788782"), 2)
		for id in range(6):
			var box := Rect2(map_rect.position + slots[id]*step + Vector2(3, 4), step-Vector2(7, 9))
			var known: bool = id in dungeon.visited
			var color := Color("#6b756d") if known else Color("#25343e")
			draw_rect(box, color)
			draw_rect(box, Color("#d8c391") if id == dungeon.current_room else Color("#516666"), false, 1)
			if known:
				draw_string(get_theme_default_font(), box.position+Vector2(4, 12), str(id+1), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#e6d3aa"))
			if id == dungeon.current_room:
				var fraction: Vector2 = (game.player.position-dungeon.ORIGINS[id]) / dungeon.ROOM_SIZE
				draw_circle(box.position+fraction*box.size, 3, Color("#90e5d4"))
	else:
		var region_title: String = game.current_biome.title if game.current_biome != null else ("ДЕРЕВНЯ" if game.world.is_village_safe(game.player.position) else "ДИКИЙ ЛЕС")
		draw_string(get_theme_default_font(), Vector2(8, 14), region_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#e6d3aa"))
		draw_rect(map_rect, Color("#2d573b"), true)
		if game.world.wildwood != null:
			draw_texture_rect(game.world.wildwood.map_texture, map_rect, false)
		for biome: KingdomBiome in game.world.biomes:
			var area := biome.bounds()
			var corner := _forest_point(area.position, map_rect)
			draw_texture_rect(biome.map_texture, Rect2(corner, _forest_point(area.end, map_rect) - corner), false)
		for i in range(1, 4):
			draw_line(Vector2(map_rect.position.x + map_rect.size.x * i / 4.0, map_rect.position.y), Vector2(map_rect.position.x + map_rect.size.x * i / 4.0, map_rect.end.y), Color("#8eb17a44"), 1.0)
			draw_line(Vector2(map_rect.position.x, map_rect.position.y + map_rect.size.y * i / 4.0), Vector2(map_rect.end.x, map_rect.position.y + map_rect.size.y * i / 4.0), Color("#8eb17a44"), 1.0)
		var trader_point := _forest_point(game.trader.position, map_rect) if game.trader != null else Vector2.ZERO
		draw_circle(trader_point, 3, Color("#f2d18a"))
		var portal_point := _forest_point(game.world.FOREST_PORTAL, map_rect)
		draw_circle(portal_point, 4, Color("#bd9aff"))
		for enemy in game.world.enemies:
			if enemy.alive and not enemy.get("ruins", false):
				draw_circle(_forest_point(enemy.position, map_rect), 2, Color("#e36c60"))
		_draw_resident_markers(game, map_rect)
		var player_point := _forest_point(game.player.position, map_rect)
		draw_circle(player_point, 4, Color("#83e4db"))
		_draw_resident_legend()
func _forest_point(world_position: Vector2, map_rect: Rect2) -> Vector2:
	return Vector2(map_rect.position.x + world_position.x / 3200.0 * map_rect.size.x, map_rect.position.y + world_position.y / 3200.0 * map_rect.size.y)


## Public residents are shown on the overworld map in the same colors as their name tags.
func resident_marker_data(game) -> Array[Dictionary]:
	var markers: Array[Dictionary] = []
	if game == null or game.player == null or game.player.in_dungeon or game.village == null:
		return markers
	for id in VillageCatalog.IDS:
		if not game.village.residents.has(id):
			continue
		var resident: Node2D = game.village.residents[id]
		if not is_instance_valid(resident) or not resident.visible:
			continue
		var person: Dictionary = VillageCatalog.PEOPLE[id]
		markers.append({"id": id, "position": resident.position, "color": Color(person.color)})
	return markers

func _draw_resident_markers(game, map_rect: Rect2) -> void:
	for marker: Dictionary in resident_marker_data(game):
		var point: Vector2 = _forest_point(marker.position, map_rect)
		draw_circle(point, 2.5, Color("#10251f"))
		draw_circle(point, 1.6, marker.color)

func _draw_resident_legend() -> void:
	var font := get_theme_default_font()
	if font == null:
		return
	draw_string(font, Vector2(8, size.y - 4), "ЖИТЕЛИ", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color("#b9c8b7"))
	for index in range(VillageCatalog.IDS.size()):
		var id: String = VillageCatalog.IDS[index]
		var person: Dictionary = VillageCatalog.PEOPLE[id]
		var tint := Color(person.color)
		var point := Vector2(48 + index * 23, size.y - 7)
		draw_circle(point, 2.5, Color("#10251f"))
		draw_circle(point, 1.6, tint)
		draw_string(font, point + Vector2(4, 3), str(person.name).substr(0, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 7, tint)

extends Control
class_name KingdomMiniMap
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
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
func _process(_delta: float) -> void:
	queue_redraw()
func _draw() -> void:
	var game := get_tree().get_first_node_in_group("game_root")
	if game == null or game.player == null or game.world == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("#10251fdd"), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color("#d9c18c"), false, 2.0)
	var map_rect := Rect2(8, 20, size.x - 16, size.y - 28)
	if game.player.in_dungeon:
		draw_string(get_theme_default_font(), Vector2(8, 14), "ДРЕВНИЕ РУИНЫ", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#e6d3aa"))
		draw_rect(map_rect, Color("#343d3d"), true)
		draw_rect(map_rect, Color("#8d9990"), false, 1.0)
		var room := Rect2(map_rect.position + Vector2(10, 8), map_rect.size - Vector2(20, 16))
		draw_rect(room, Color("#66665b"), true)
		var portal_point := Vector2(room.position.x + 5, room.position.y + room.size.y * 0.5)
		var boss_point := Vector2(room.position.x + room.size.x * 0.83, room.position.y + room.size.y * 0.5)
		draw_circle(portal_point, 4, Color("#bd9aff"))
		draw_circle(boss_point, 4, Color("#e35b55"))
		var p: Vector2 = game.player.position
		var player_point := Vector2(room.position.x + (p.x - 3450.0) / 620.0 * room.size.x, room.position.y + (p.y - 280.0) / 464.0 * room.size.y)
		draw_circle(player_point, 4, Color("#83e4db"))
	else:
		var region_title: String = game.current_biome.title if game.current_biome != null else "ДИКИЙ ЛЕС"
		draw_string(get_theme_default_font(), Vector2(8, 14), region_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#e6d3aa"))
		draw_rect(map_rect, Color("#2d573b"), true)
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
			if enemy.alive and enemy.kind != "boss":
				draw_circle(_forest_point(enemy.position, map_rect), 2, Color("#e36c60"))
		var player_point := _forest_point(game.player.position, map_rect)
		draw_circle(player_point, 4, Color("#83e4db"))
func _forest_point(world_position: Vector2, map_rect: Rect2) -> Vector2:
	return Vector2(map_rect.position.x + world_position.x / 3200.0 * map_rect.size.x, map_rect.position.y + world_position.y / 3200.0 * map_rect.size.y)

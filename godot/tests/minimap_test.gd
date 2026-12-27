extends SceneTree
## Regression coverage for live village residents on the overworld minimap.
const Catalog = preload("res://villagers/catalog.gd")
const MiniMap = preload("res://scripts/minimap.gd")
var checks := 0
var failures := 0

func check(value: bool, description: String) -> void:
	checks += 1
	if value:
		print("MINIMAP OK: " + description)
	else:
		failures += 1
		printerr("MINIMAP FAIL: " + description)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game: Node2D = load("res://scenes/main.tscn").instantiate()
	game.save_path = "user://minimap-residents-test.save"
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path + suffix))
	root.add_child(game)
	await process_frame
	await physics_frame
	await process_frame

	var map := MiniMap.new()
	map.size = Vector2(180, 122)
	root.add_child(map)
	await process_frame
	check(game.village != null and game.village.residents.size() == 3, "production village module owns all three residents")
	var markers: Array[Dictionary] = map.resident_marker_data(game)
	check(markers.size() == Catalog.IDS.size(), "overworld minimap returns one marker per visible resident")
	var seen: Dictionary = {}
	var colors: Dictionary = {}
	var positions_match := true
	for marker: Dictionary in markers:
		var id: String = marker.id
		seen[id] = true
		colors[id] = marker.color
		var actor: Node2D = game.village.residents[id]
		positions_match = positions_match and marker.position.distance_to(actor.position) < 0.001
		check(marker.color == Color(Catalog.PEOPLE[id].color), id + " marker uses the resident's name-tag color")
	check(positions_match, "map markers use live actor coordinates rather than static schedule targets")
	for id in Catalog.IDS:
		check(seen.has(id), id + " is represented on the map")
	check(colors.borey != colors.leya and colors.leya != colors.sova and colors.borey != colors.sova,
		"resident identities remain visually distinguishable")

	game.game_minutes = 13.0 * 60.0
	for id in Catalog.IDS:
		game.village.residents[id].sync_schedule()
		check(game.village.residents[id].schedule_key == "lunch", id + " updates its live lunch destination")
	var lunch_markers: Array[Dictionary] = map.resident_marker_data(game)
	var lunch_positions_match := lunch_markers.size() == 3
	for marker: Dictionary in lunch_markers:
		lunch_positions_match = lunch_positions_match and marker.position.distance_to(game.village.residents[marker.id].position) < 0.001
	check(lunch_positions_match, "markers track residents after a schedule transition")

	game.player.in_dungeon = true
	check(map.resident_marker_data(game).is_empty(), "overworld residents are hidden from the dungeon minimap")
	game.player.in_dungeon = false
	var returned: Array[Dictionary] = map.resident_marker_data(game)
	check(returned.size() == 3, "resident markers return when the player leaves the dungeon")

	map.queue_redraw()
	await process_frame
	map.queue_free()
	# Release streaming music before destroying the game scene, then let the
	# audio thread drain just like the other integration suites.
	for voice in game.music.voices:
		voice.stop()
		voice.stream = null
	game.music.streams.clear()
	OS.delay_msec(100)
	game.queue_free()
	await process_frame
	await create_timer(0.3).timeout
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path))
	print("MINIMAP TEST: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)

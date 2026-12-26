extends SceneTree
## Standalone resource test. Does not create or change gameplay audio players.

func _initialize() -> void:
	var manifest: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://assets/audio/music/manifest.json"))
	var failures := 0
	for track: Dictionary in manifest["tracks"]:
		var path := "res://assets/audio/music/loops/%s.ogg" % track["id"]
		var stream := load(path) as AudioStreamOggVorbis
		if stream == null:
			push_error("Music import failed: " + path)
			failures += 1
			continue
		if not stream.loop or not is_zero_approx(stream.loop_offset):
			push_error("Music must loop from frame zero: " + path)
			failures += 1
		if absf(stream.get_length() - float(track["duration_seconds"])) > 0.002:
			push_error("Unexpected music duration: " + path)
			failures += 1
		if not is_equal_approx(stream.bpm, float(track["bpm"])):
			push_error("Unexpected music tempo: " + path)
			failures += 1
		# Exercise the actual Godot Vorbis decoder across the loop boundary.
		var playback := stream.instantiate_playback()
		if playback == null:
			push_error("Music decoder could not be instantiated: " + path)
			failures += 1
			continue
		playback.start(maxf(0, stream.get_length() - 0.05))
		var decoded := playback.mix_audio(1.0, 8820)
		if decoded.size() != 8820 or playback.get_loop_count() < 1:
			push_error("Music decoder did not wrap: " + path)
			failures += 1
		playback.stop()
		print("MUSIC IMPORT: ", track["id"], " length=", stream.get_length(),
			" loop=", stream.loop, " bpm=", stream.bpm,
			" decoded_frames=", decoded.size())
	print("MUSIC IMPORT RESULT: ", "PASS" if failures == 0 else "FAIL")
	quit(1 if failures else 0)

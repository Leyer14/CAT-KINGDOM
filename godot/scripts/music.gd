extends Node
class_name KingdomMusic
## Two continuously looping voices. Repeated context checks never restart a loop.
const TRACKS := ["forest", "village", "ruins", "boss", "night"]
const FADE_SECONDS := 1.6
const LEVEL_DB := -10.0
var voices: Array[AudioStreamPlayer] = []
var gains: Array[float] = [0.0, 0.0]
var starts: Array[float] = [0.0, 0.0]
var streams: Dictionary = {}
var context := ""
var incoming := 0
var elapsed := FADE_SECONDS
var enabled := true
var paused := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index("Music") == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count-1, "Music")
	for id in TRACKS:
		var stream := load("res://assets/audio/music/loops/%s.ogg" % id) as AudioStreamOggVorbis
		stream.loop = true
		streams[id] = stream
	for index in range(2):
		var voice := AudioStreamPlayer.new()
		voice.name = "MusicVoice%d" % index
		voice.bus = "Music"
		voice.volume_db = -80.0
		add_child(voice)
		voices.append(voice)

func request(id: String, immediate: bool = false) -> void:
	if not streams.has(id) or id == context:
		return
	var was_empty := context.is_empty()
	context = id
	# Reversing a transition keeps both playback cursors. A third context replaces
	# only the quieter voice, preserving the currently audible music.
	var reuse := -1
	for index in range(2):
		if voices[index].stream == streams[id] and voices[index].playing:
			reuse = index
	incoming = reuse if reuse >= 0 else (0 if gains[0] <= gains[1] else 1)
	if reuse < 0:
		voices[incoming].stream = streams[id]
		gains[incoming] = 0.0
		voices[incoming].play()
	starts = gains.duplicate()
	elapsed = FADE_SECONDS if immediate or was_empty else 0.0
	_update_mix()
	_apply_pause()

func _process(delta: float) -> void:
	if paused or not enabled:
		return
	elapsed = minf(FADE_SECONDS, elapsed + delta)
	_update_mix()

func _update_mix() -> void:
	var amount := smoothstep(0.0, 1.0, elapsed / FADE_SECONDS)
	for index in range(2):
		gains[index] = lerpf(starts[index], 1.0 if index == incoming else 0.0, amount)
		voices[index].volume_db = LEVEL_DB + linear_to_db(maxf(gains[index], 0.0001))
		if amount >= 1.0 and index != incoming:
			voices[index].stop()

func set_enabled(value: bool) -> void:
	enabled = value
	_apply_pause()

func set_paused(value: bool) -> void:
	paused = value
	_apply_pause()

func _apply_pause() -> void:
	for voice in voices:
		voice.stream_paused = paused or not enabled

func _exit_tree() -> void:
	for voice in voices:
		voice.stop()
		voice.stream = null
	streams.clear()

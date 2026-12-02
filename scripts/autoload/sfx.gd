extends Node
## Sound effects pool + music player. Creates the Music / SFX audio buses.

const POOL_SIZE := 20
const LOOPED := ["jetpack", "music_menu", "music_stage", "music_boss"]

var _players: Array[AudioStreamPlayer] = []
var _cache := {}
var _last_play := {}
var _music: AudioStreamPlayer
var _music_name := ""
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)
	Meta.apply_settings()


func get_stream(sound: String) -> AudioStream:
	if _cache.has(sound):
		return _cache[sound]
	var path := "res://assets/audio/%s.wav" % sound
	if not ResourceLoader.exists(path):
		_cache[sound] = null
		return null
	var s: AudioStream = load(path)
	if s is AudioStreamWAV and sound in LOOPED:
		var w := s as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
	_cache[sound] = s
	return s


## Plays a one-shot. min_gap throttles very frequent sounds (hits, xp).
func play(sound: String, volume_db := 0.0, pitch_jitter := 0.08, min_gap := 0.03) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_play.get(sound, -10.0)) < min_gap:
		return
	_last_play[sound] = now
	var s := get_stream(sound)
	if s == null:
		return
	var p := _players[_next]
	_next = (_next + 1) % POOL_SIZE
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()


func music(track: String, fade := 0.8) -> void:
	if track == _music_name and _music.playing:
		return
	_music_name = track
	var s := get_stream(track)
	var tw := create_tween()
	if _music.playing:
		tw.tween_property(_music, "volume_db", -40.0, fade * 0.5)
	tw.tween_callback(func():
		_music.stream = s
		_music.volume_db = -40.0
		if s:
			_music.play()
	)
	tw.tween_property(_music, "volume_db", 0.0, fade * 0.5)


func stop_music(fade := 0.6) -> void:
	_music_name = ""
	var tw := create_tween()
	tw.tween_property(_music, "volume_db", -40.0, fade)
	tw.tween_callback(_music.stop)

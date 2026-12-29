## Pooled one-shots, positional players, and a two-player music crossfade.
extends Node

const BUS_MUSIC := "Music"
const BUS_SFX := "Sfx"
const BUS_VOICE := "Voice"
const POOL_2D := 16
const POOL_3D := 12

var _pool: Array[AudioStreamPlayer] = []
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _current: AudioStreamPlayer
var _incoming: AudioStreamPlayer
var _outgoing: AudioStreamPlayer
var _streams: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _fading := false
var _fade_t := 0.0
var _fade_dur := 2.0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_ensure_bus(BUS_MUSIC)
	_ensure_bus(BUS_SFX)
	_ensure_bus(BUS_VOICE)
	for _i in POOL_2D:
		var player := AudioStreamPlayer.new()
		player.bus = BUS_SFX
		add_child(player)
		_pool.append(player)
	for _j in POOL_3D:
		var spatial := AudioStreamPlayer3D.new()
		spatial.bus = BUS_SFX
		spatial.max_distance = 28.0
		spatial.unit_size = 4.0
		add_child(spatial)
		_pool_3d.append(spatial)
	_music_a = _make_music("MusicA")
	_music_b = _make_music("MusicB")
	_current = _music_a


func _process(delta: float) -> void:
	if not _fading:
		return
	var real := delta
	if is_instance_valid(TimeFx):
		real = TimeFx.real_delta(delta)
	_fade_t += real
	var k := clampf(_fade_t / _fade_dur, 0.0, 1.0)
	if _incoming != null:
		_incoming.volume_db = _db(k)
	if _outgoing != null:
		_outgoing.volume_db = _db(1.0 - k)
	if k >= 1.0:
		_fading = false
		if _outgoing != null:
			_outgoing.stop()
			_outgoing.volume_db = 0.0
			_outgoing = null


func play(stream_name: String, at: Variant = null, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var stream := _resolve(stream_name)
	if stream == null:
		return
	if at is Vector3:
		var spatial := _take_3d()
		spatial.global_position = at
		_start(spatial, stream, volume_db, pitch)
	elif at is Node3D:
		var follow := _take_3d()
		follow.global_position = (at as Node3D).global_position
		_start(follow, stream, volume_db, pitch)
	else:
		_start(_take_2d(), stream, volume_db, pitch)


func loop(stream_name: String, volume_db: float = 0.0) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = BUS_SFX
	player.volume_db = volume_db
	add_child(player)
	var stream := _resolve(stream_name)
	if stream != null:
		var looping := stream.duplicate() as AudioStream
		_enable_loop(looping)
		player.stream = looping
		player.play()
	return player


func music(stream_name: String, fade: float = 2.0) -> void:
	var stream := _resolve(stream_name)
	if stream == null:
		_begin_fade(null, fade)
		return
	if _current != null and _current.playing and _current.stream == stream and not _fading:
		return
	var incoming := _music_b if _current == _music_a else _music_a
	incoming.stream = stream
	incoming.volume_db = -80.0
	incoming.play()
	_begin_fade(incoming, fade)


## Lowers whatever music is playing, so a voice can be heard over it. 0 brings it back.
func duck(db: float, seconds := 0.5) -> void:
	if _current != null and _current.playing and not _fading:
		create_tween().tween_property(_current, "volume_db", db, seconds)


## A recorded line, from someone in the world or, without a place, from the player.
func voice(stream_name: String, from: Node3D = null, volume_db := 0.0) -> void:
	var stream := _resolve(stream_name)
	if stream == null:
		return
	var p: Node
	if from:
		var near := AudioStreamPlayer3D.new()
		near.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		near.panning_strength = 0.55
		p = near
	else:
		p = AudioStreamPlayer.new()
	p.set("bus", BUS_VOICE)
	p.set("volume_db", volume_db)
	p.set("stream", stream)
	(from if from else self).add_child(p)
	p.connect("finished", p.queue_free)
	p.call("play")


func apply_settings(settings: Dictionary) -> void:
	_bus_volume("Master", float(settings.get("master", 1.0)))
	_bus_volume(BUS_MUSIC, float(settings.get("music", 1.0)))
	_bus_volume(BUS_SFX, float(settings.get("sfx", 1.0)))
	_bus_volume(BUS_VOICE, 1.0)


func _begin_fade(incoming: AudioStreamPlayer, fade: float) -> void:
	_outgoing = _current if _current != null and _current.playing else null
	_incoming = incoming
	_current = incoming if incoming != null else _current
	_fade_dur = maxf(fade, 0.01)
	_fade_t = 0.0
	_fading = _incoming != null or _outgoing != null
	if not _fading and _outgoing != null:
		_outgoing.stop()


func _start(player: Node, stream: AudioStream, volume_db: float, pitch: float) -> void:
	player.set("stream", stream)
	player.set("volume_db", volume_db)
	player.set("pitch_scale", maxf(pitch, 0.01))
	player.call("play")


func _take_2d() -> AudioStreamPlayer:
	for player in _pool:
		if not player.playing:
			return player
	var oldest := _pool[0]
	_pool.remove_at(0)
	_pool.append(oldest)
	oldest.stop()
	return oldest


func _take_3d() -> AudioStreamPlayer3D:
	for player in _pool_3d:
		if not player.playing:
			return player
	var oldest := _pool_3d[0]
	_pool_3d.remove_at(0)
	_pool_3d.append(oldest)
	oldest.stop()
	return oldest


func _resolve(stream_name: String) -> AudioStream:
	if stream_name == "":
		return null
	var paths: Array[String] = []
	for ext in ["ogg", "wav"]:
		var base := "res://assets/audio/%s.%s" % [stream_name, ext]
		if ResourceLoader.exists(base):
			paths.append(base)
		var index := 1
		while index <= 16:
			var variant := "res://assets/audio/%s_%d.%s" % [stream_name, index, ext]
			if not ResourceLoader.exists(variant):
				break
			paths.append(variant)
			index += 1
	if paths.is_empty():
		return null
	var pick: String = paths[_rng.randi() % paths.size()]
	if _streams.has(pick):
		return _streams[pick] as AudioStream
	var loaded := load(pick) as AudioStream
	_streams[pick] = loaded
	return loaded


func _enable_loop(stream: AudioStream) -> void:
	if stream == null:
		return
	if stream is AudioStreamWAV:
		var w := stream as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		if w.loop_end <= 0:
			w.loop_end = int(w.get_length() * w.mix_rate)
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true


func _make_music(node_name: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = node_name
	player.bus = BUS_MUSIC
	add_child(player)
	return player


func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")


func _bus_volume(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, _db(linear))


func _db(linear: float) -> float:
	if linear <= 0.001:
		return -80.0
	return linear_to_db(clampf(linear, 0.0, 1.0))

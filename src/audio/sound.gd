## Plays the synthesized sounds on two buses, Music and SFX, under Master. Volumes come from the
## settings as linear 0..1 and are applied in decibels; 0 mutes the bus. The music loop is rendered
## on a worker thread at start so the boot screen does not wait for it.
class_name Sound
extends Node

const VOICES := 6

## 16-bit PCM of every rendered sound, shared by every Sound node of the process (the tests make
## several). Plain byte arrays, so nothing outlives the nodes that use them.
static var _pcm: Dictionary = {}

var _streams: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer = null
var _music_task := -1
var _want_music := false
var _last_key_ms := -1000


func _ready() -> void:
	_bus("Music")
	_bus("SFX")
	for n in Synth.NAMES:
		if not _pcm.has(n):
			_pcm[n] = pcm16(Synth.render(n))
		_streams[n] = stream_from_pcm(_pcm[n], Synth.RATE, false)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_voices.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)
	if _pcm.has("music"):
		_music.stream = stream_from_pcm(_pcm["music"], Synth.MUSIC_RATE, true)
	else:
		_music_task = WorkerThreadPool.add_task(_render_music, false, "music loop")


func _exit_tree() -> void:
	if _music_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_music_task)
		_music_task = -1
	for p in _voices:
		p.stop()
	if _music != null:
		_music.stop()


func _render_music() -> void:
	var bytes := pcm16(Synth.music_loop())
	_music_ready.call_deferred(bytes)


func _music_ready(bytes: PackedByteArray) -> void:
	if _music_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_music_task)
		_music_task = -1
	if not _pcm.has("music"):
		_pcm["music"] = bytes
	_music.stream = stream_from_pcm(_pcm["music"], Synth.MUSIC_RATE, true)
	if _want_music:
		_music.play()


## Float samples to 16-bit little-endian PCM (clamped).
static func pcm16(samples: PackedFloat32Array) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, clampi(int(round(samples[i] * 32767.0)), -32768, 32767))
	return bytes


static func stream_from_pcm(bytes: PackedByteArray, rate: int, loop: bool) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = bytes.size() / 2
	return w


static func to_stream(samples: PackedFloat32Array, rate: int, loop: bool) -> AudioStreamWAV:
	return stream_from_pcm(pcm16(samples), rate, loop)


static func _bus(bus_name: String) -> int:
	var i := AudioServer.get_bus_index(bus_name)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus_name)
		AudioServer.set_bus_send(i, "Master")
	return i


static func _set_bus(bus_name: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus_name)
	if i < 0:
		return
	AudioServer.set_bus_mute(i, v <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))


func set_volumes(master: float, music_volume: float, sfx: float) -> void:
	_set_bus("Master", master)
	_set_bus("Music", music_volume)
	_set_bus("SFX", sfx)


func play(sound_name: String) -> void:
	if not _streams.has(sound_name) or _voices.is_empty():
		return
	if sound_name == "key":
		var now := Time.get_ticks_msec()
		if now - _last_key_ms < 25:
			return
		_last_key_ms = now
	var pick: AudioStreamPlayer = _voices[0]
	for v in _voices:
		if not v.playing:
			pick = v
			break
	pick.stream = _streams[sound_name]
	pick.play()


func music(on: bool) -> void:
	_want_music = on
	if _music == null or _music.stream == null:
		return
	if on and not _music.playing:
		_music.play()
	elif not on and _music.playing:
		_music.stop()


func music_ready() -> bool:
	return _music != null and _music.stream != null

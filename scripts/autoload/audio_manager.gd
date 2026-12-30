extends Node

## Self-contained procedural AudioStreamWAV SFX player (WebGL 2 & desktop safe).
## Zero external .ogg dependencies; unlocks cleanly on first user pointer/key gesture.

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 6

var _players: Array[AudioStreamPlayer] = []
var _pool_index: int = 0
var _streams: Dictionary = {}
var _unlocked: bool = false


func _ready() -> void:
	for i in range(POOL_SIZE):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.volume_db = -10.0
		add_child(p)
		_players.append(p)

	_streams[&"chop"] = _synth_tone(180.0, 95.0, 0.08, 0.55)
	_streams[&"debark"] = _synth_tone(320.0, 210.0, 0.07, 0.25)
	_streams[&"saw"] = _synth_tone(260.0, 310.0, 0.09, 0.22)
	_streams[&"craft"] = _synth_tone(440.0, 620.0, 0.11, 0.3)
	_streams[&"coin"] = _synth_chime(880.0, 1175.0, 0.16, 0.35)
	_streams[&"boost"] = _synth_chime(420.0, 740.0, 0.22, 0.35)
	_streams[&"upgrade"] = _synth_chime(523.0, 784.0, 0.2, 0.38)
	_streams[&"level_up"] = _synth_chime(587.0, 1046.0, 0.28, 0.42)
	_streams[&"achievement"] = _synth_chime(659.0, 1318.0, 0.26, 0.4)
	_streams[&"click"] = _synth_tone(640.0, 520.0, 0.04, 0.2)

	EventBus.play_sfx.connect(play_sfx)


func _input(event: InputEvent) -> void:
	if _unlocked:
		return
	if event is InputEventMouseButton or event is InputEventKey or event is InputEventScreenTouch:
		_unlocked = true


func play_sfx(sfx_id: StringName) -> void:
	if not _unlocked or GameState.muted:
		return
	var stream: AudioStream = _streams.get(sfx_id) as AudioStream
	if not stream:
		return
	var player: AudioStreamPlayer = _players[_pool_index]
	_pool_index = (_pool_index + 1) % _players.size()
	player.stream = stream
	player.play()


func toggle_mute() -> bool:
	GameState.muted = not GameState.muted
	return GameState.muted


func _synth_tone(freq_start: float, freq_end: float, duration: float, amp: float) -> AudioStreamWAV:
	var count: int = maxi(1, int(round(duration * float(SAMPLE_RATE))))
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(count * 2)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		var freq: float = lerpf(freq_start, freq_end, t)
		phase += (TAU * freq) / float(SAMPLE_RATE)
		var env: float = (1.0 - t) * (1.0 - t)
		var sample_f: float = sin(phase) * env * amp
		var sample_i: int = clampi(int(round(sample_f * 32767.0)), -32767, 32767)
		bytes.encode_s16(i * 2, sample_i)

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func _synth_chime(freq_a: float, freq_b: float, duration: float, amp: float) -> AudioStreamWAV:
	var count: int = maxi(1, int(round(duration * float(SAMPLE_RATE))))
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(count * 2)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		var freq: float = freq_a if t < 0.45 else freq_b
		phase += (TAU * freq) / float(SAMPLE_RATE)
		var env: float = sin(t * PI) if t < 0.1 else (1.0 - t)
		var sample_f: float = sin(phase) * env * amp
		var sample_i: int = clampi(int(round(sample_f * 32767.0)), -32767, 32767)
		bytes.encode_s16(i * 2, sample_i)

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav

extends Node

var _hook_wav: AudioStreamWAV
var _slash_wav: AudioStreamWAV
var _boost_wav: AudioStreamWAV
var _death_wav: AudioStreamWAV
var _fall_wav: AudioStreamWAV
var _step_wav: AudioStreamWAV
var _land_wav: AudioStreamWAV
var _rumble_wav: AudioStreamWAV
var _start_wav: AudioStreamWAV
var _end_wav: AudioStreamWAV
var _bird_wavs: Array[AudioStreamWAV] = []

var _ambient_player: AudioStreamPlayer
var _wind_player: AudioStreamPlayer
var _bird_timer: float = 4.0
var _rumble_timer: float = 7.5
var _rng := RandomNumberGenerator.new()
var _in_game := false


func _ready() -> void:
	_rng.seed = 77
	_hook_wav = _make_tone(640.0, 210.0, 0.12, 0.35, 0.25)
	_slash_wav = _make_tone(320.0, 1450.0, 0.18, 0.65, 0.42)
	_boost_wav = _make_tone(140.0, 88.0, 0.16, 0.85, 0.16)
	_death_wav = _make_death_sfx()
	_fall_wav = _make_tone(62.0, 20.0, 0.65, 0.45, 0.48)
	_step_wav = _make_tone(125.0, 58.0, 0.09, 0.72, 0.16)
	_land_wav = _make_tone(110.0, 38.0, 0.18, 0.65, 0.34)
	_rumble_wav = _make_tone(68.0, 38.0, 0.55, 0.35, 0.22)
	_start_wav = _make_chord([220.0, 329.6, 440.0], 0.65, 0.24)
	_end_wav = _make_chord([196.0, 246.9, 293.7], 0.85, 0.24)
	_bird_wavs.append(_make_tone(2400.0, 3100.0, 0.11, 0.04, 0.06))
	_bird_wavs.append(_make_tone(3200.0, 2200.0, 0.13, 0.04, 0.055))
	_bird_wavs.append(_make_tone(2750.0, 3450.0, 0.09, 0.04, 0.05))

	if DisplayServer.get_name() == "headless":
		return

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.stream = _make_wind_loop(3.5, 0.035, 0.06)
	_ambient_player.volume_db = -10.0
	add_child(_ambient_player)
	_ambient_player.play()

	_wind_player = AudioStreamPlayer.new()
	_wind_player.stream = _make_wind_loop(2.2, 0.14, 0.22)
	_wind_player.volume_db = -60.0
	add_child(_wind_player)
	_wind_player.play()


func set_in_game(active: bool) -> void:
	_in_game = active
	if not active:
		set_wind_speed(0.0)


func set_wind_speed(speed: float) -> void:
	if _wind_player == null:
		return
	var ratio := clampf((speed - 8.0) / 36.0, 0.0, 1.0)
	_wind_player.volume_db = lerpf(-52.0, -4.0, ratio * ratio)
	_wind_player.pitch_scale = lerpf(0.75, 1.55, ratio)


func _process(delta: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_bird_timer -= delta
	if _bird_timer <= 0.0:
		_bird_timer = _rng.randf_range(4.5, 10.5)
		_play(_bird_wavs[_rng.randi() % _bird_wavs.size()], _rng.randf_range(0.9, 1.15))

	if _in_game:
		_rumble_timer -= delta
		if _rumble_timer <= 0.0:
			_rumble_timer = _rng.randf_range(6.0, 12.0)
			_play(_rumble_wav, _rng.randf_range(0.85, 1.1))


func play_hook() -> void:
	_play(_hook_wav)


func play_slash() -> void:
	_play(_slash_wav)


func play_boost() -> void:
	_play(_boost_wav)


func play_titan_death() -> void:
	_play(_death_wav)


func play_titan_fall() -> void:
	_play(_fall_wav, _rng.randf_range(0.88, 1.06))


func play_footstep() -> void:
	_play(_step_wav, _rng.randf_range(0.86, 1.15))


func play_land() -> void:
	_play(_land_wav, _rng.randf_range(0.9, 1.08))


func play_start() -> void:
	_play(_start_wav)


func play_end() -> void:
	_play(_end_wav)


func _play(stream: AudioStreamWAV, pitch: float = 1.0) -> void:
	if stream == null or DisplayServer.get_name() == "headless":
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.pitch_scale = pitch
	p.bus = &"Master"
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _make_tone(f0: float, f1: float, dur: float, noise_mix: float, vol: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f0 * 3.0 + f1)
	for i in count:
		var t := float(i) / float(count)
		var freq := lerpf(f0, f1, t)
		phase += TAU * freq / float(rate)
		var env := (1.0 - t) * (1.0 - t)
		var s := sin(phase) * (1.0 - noise_mix) + rng.randf_range(-1.0, 1.0) * noise_mix
		data.encode_s16(i * 2, int(clampf(s * env * vol, -1.0, 1.0) * 32767.0))
	return _wrap_wav(data, rate, false)


func _make_chord(freqs: Array, dur: float, vol: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / float(count)
		var env := minf(t / 0.06, 1.0) * pow(1.0 - t, 1.6)
		var s := 0.0
		for f in freqs:
			s += sin(TAU * float(f) * t * dur)
		s /= float(freqs.size())
		data.encode_s16(i * 2, int(clampf(s * env * vol, -1.0, 1.0) * 32767.0))
	return _wrap_wav(data, rate, false)


func _make_death_sfx() -> AudioStreamWAV:
	var rate := 22050
	var dur := 1.15
	var count := int(rate * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var lp := 0.0
	for i in count:
		var t := float(i) / float(count)
		var n := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.18)
		var thud := sin(TAU * lerpf(95.0, 28.0, t) * t * dur) * pow(maxf(0.0, 1.0 - t * 3.0), 2.0) * 0.45
		var steam := lp * minf(t / 0.08, 1.0) * pow(1.0 - t, 1.4) * 0.45
		data.encode_s16(i * 2, int(clampf(thud + steam, -1.0, 1.0) * 32767.0))
	return _wrap_wav(data, rate, false)


func _make_wind_loop(dur: float, cutoff: float, vol: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(dur * 100.0 + cutoff * 1000.0)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	for i in count:
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), cutoff)
		buf[i] = lp
	# Smooth loop crossfade at edges.
	var fade := int(rate * 0.25)
	for i in fade:
		var w := float(i) / float(fade)
		buf[i] = lerpf(buf[count - fade + i], buf[i], w)
	for i in count:
		data.encode_s16(i * 2, int(clampf(buf[i] * vol * 4.5, -1.0, 1.0) * 32767.0))
	return _wrap_wav(data, rate, true)


func _wrap_wav(data: PackedByteArray, rate: int, loop: bool) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = data.size() / 2
	return wav

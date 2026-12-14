extends Node
## Autoload "AudioManager": procedurally synthesized sound effects and music.
## Callers use the named play_* methods; sound enable state is read live from
## the GameSettings autoload, so toggling SFX in settings applies immediately.

var _sfx_pool: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _sfx_click: AudioStreamWAV
var _sfx_correct: AudioStreamWAV
var _sfx_wrong: AudioStreamWAV
var _sfx_shoot: AudioStreamWAV
var _sfx_splash: AudioStreamWAV
var _sfx_tick: AudioStreamWAV
var _sfx_win: AudioStreamWAV
var _sfx_lose: AudioStreamWAV


func _ready() -> void:
	CrashLogger.log_line("AudioManager _ready start (generating synth sounds)")
	_sfx_click = _seq_wav([620.0], 0.07, 0.35)
	_sfx_correct = _seq_wav([659.0, 784.0, 988.0], 0.085, 0.5)
	_sfx_wrong = _wrong_wav()
	_sfx_shoot = _bubble_shoot_wav()
	_sfx_splash = _bubble_pop_wav()
	_sfx_tick = _seq_wav([950.0], 0.05, 0.25)
	_sfx_win = _seq_wav([523.0, 659.0, 784.0, 1047.0, 1319.0], 0.12, 0.5)
	_sfx_lose = _seq_wav([440.0, 392.0, 330.0, 262.0], 0.19, 0.45)
	for i in range(4):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_pool.append(p)
	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = -16.0
	_music_player.stream = _music_wav()
	add_child(_music_player)
	CrashLogger.log_line("AudioManager _ready end")


func play_click() -> void:
	_play_sfx(_sfx_click)


func play_correct() -> void:
	_play_sfx(_sfx_correct)


func play_wrong() -> void:
	_play_sfx(_sfx_wrong)


func play_shoot() -> void:
	_play_sfx(_sfx_shoot)


func play_splash() -> void:
	_play_sfx(_sfx_splash)


func play_tick() -> void:
	_play_sfx(_sfx_tick)


func play_win() -> void:
	_play_sfx(_sfx_win)


func play_lose() -> void:
	_play_sfx(_sfx_lose)


func _play_sfx(stream: AudioStreamWAV) -> void:
	if not GameSettings.sfx_on or stream == null:
		return
	for p in _sfx_pool:
		if not p.playing:
			p.stream = stream
			p.play()
			return
	_sfx_pool[0].stop()
	_sfx_pool[0].stream = stream
	_sfx_pool[0].play()


func set_music_on(on: bool) -> void:
	if _music_player == null:
		return
	if on and not _music_player.playing:
		_music_player.play()
	elif not on and _music_player.playing:
		_music_player.stop()


# ------------------------------------------------------------------ synthesis
func _wav(samples: PackedFloat32Array, rate := 22050) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w


func _seq_wav(freqs: Array, note_dur: float, vol: float) -> AudioStreamWAV:
	var rate := 22050
	var total := int(rate * note_dur * float(freqs.size()) + rate * 0.22)
	var samples := PackedFloat32Array()
	samples.resize(total)
	for i in range(total):
		var t := float(i) / float(rate)
		var idx := mini(int(t / note_dur), freqs.size() - 1)
		var lt := t - float(idx) * note_dur
		var f := float(freqs[idx])
		var env := exp(-lt * 14.0) * vol
		samples[i] = (sin(TAU * f * lt) + 0.3 * sin(TAU * f * 2.0 * lt)) * env
	return _wav(samples, rate)


func _wrong_wav() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.32
	var total := int(rate * dur)
	var samples := PackedFloat32Array()
	samples.resize(total)
	var phase := 0.0
	for i in range(total):
		var t := float(i) / float(rate)
		var f := lerpf(210.0, 105.0, t / dur)
		phase += TAU * f / float(rate)
		var frac := phase / TAU - floorf(phase / TAU)
		samples[i] = (frac * 2.0 - 1.0) * exp(-t * 5.5) * 0.32
	return _wav(samples, rate)


func _bubble_shoot_wav() -> AudioStreamWAV:
	# Bubble gun "pew": fast upward sweep with a light harmonic.
	var rate := 22050
	var dur := 0.18
	var total := int(rate * dur)
	var samples := PackedFloat32Array()
	samples.resize(total)
	var phase := 0.0
	for i in range(total):
		var t := float(i) / float(rate)
		var f := lerpf(480.0, 1350.0, t / dur)
		phase += TAU * f / float(rate)
		var env := exp(-t * 11.0) * 0.5
		samples[i] = (sin(phase) + 0.25 * sin(phase * 2.0)) * env
	return _wav(samples, rate)


func _bubble_pop_wav() -> AudioStreamWAV:
	# Bubble burst: downward "bloop" plus soft noise spray and a small initial pop.
	var rate := 22050
	var dur := 0.22
	var total := int(rate * dur)
	var samples := PackedFloat32Array()
	samples.resize(total)
	var phase := 0.0
	var lp := 0.0
	for i in range(total):
		var t := float(i) / float(rate)
		var f := lerpf(720.0, 190.0, t / dur)
		phase += TAU * f / float(rate)
		lp += 0.18 * (randf_range(-1.0, 1.0) - lp)
		var env := exp(-t * 9.0)
		samples[i] = (sin(phase) * 0.55 + lp * 0.6) * env + sin(TAU * 880.0 * t) * exp(-t * 85.0) * 0.4
	return _wav(samples, rate)


func _music_wav() -> AudioStreamWAV:
	var rate := 44100 # match the usual Android output rate: no resampling of the looping stream
	var beat := 0.5 # 16 beats = 8 seconds, loops seamlessly
	var total := int(rate * beat * 16.0)
	var melody: Array[int] = [72, 76, 79, 76, 81, 79, 76, 74, 72, 76, 79, 84, 79, 76, 74, 71]
	var bass_roots: Array[int] = [48, 45, 41, 43] # C A F G, one per 4 beats
	var samples := PackedFloat32Array()
	samples.resize(total)
	for i in range(total):
		var t := float(i) / float(rate)
		var idx := int(t / beat) % 16
		var lt := t - float(int(t / beat)) * beat
		var mf := _midi_freq(melody[idx])
		var v := (sin(TAU * mf * lt) + 0.3 * sin(TAU * mf * 2.0 * lt)) * exp(-lt * 5.0) * 0.34
		if int(t / beat) % 4 == 0:
			var bf := _midi_freq(bass_roots[(int(t / beat) / 4) % 4])
			v += (sin(TAU * bf * lt) + 0.2 * sin(TAU * bf * 2.0 * lt)) * exp(-lt * 2.2) * 0.3
		# short fade at the loop edges to avoid clicks
		var edge := 2200
		if i < edge:
			v *= float(i) / float(edge)
		elif i > total - edge:
			v *= float(total - i) / float(edge)
		samples[i] = v
	var w := _wav(samples, rate)
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = total - 1 # stay one frame short of the exact end: resamplers overread at the boundary
	return w


func _midi_freq(midi: int) -> float:
	return 440.0 * pow(2.0, (float(midi) - 69.0) / 12.0)

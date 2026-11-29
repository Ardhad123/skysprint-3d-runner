extends Node
## Procedural SFX & rhythmic background music generator so audio plays immediately with zero missing WAV files.

var master_volume: float = 0.85
var music_volume: float = 0.65
var sfx_volume: float = 0.90
var music_enabled: bool = true
var sfx_enabled: bool = true

var _sfx_players: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _sfx_cache: Dictionary = {}

func _ready() -> void:
	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		add_child(p)
		_sfx_players.append(p)

	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	add_child(_music_player)

	_build_sfx_library()
	_build_music_loop()
	apply_settings()

func apply_settings() -> void:
	var s: Dictionary = SaveManager.settings
	master_volume = float(s.get("master_volume", 0.85))
	music_volume = float(s.get("music_volume", 0.65))
	sfx_volume = float(s.get("sfx_volume", 0.90))
	music_enabled = bool(s.get("music_enabled", true))
	sfx_enabled = bool(s.get("sfx_enabled", true))
	_music_player.volume_db = linear_to_db(clampf(master_volume * music_volume, 0.0001, 1.0)) if music_enabled else -80.0
	if music_enabled and not _music_player.playing and _music_player.stream != null:
		_music_player.play()
	elif not music_enabled and _music_player.playing:
		_music_player.stop()

func play_sfx(cue: String) -> void:
	if not sfx_enabled:
		return
	var stream: AudioStreamWAV = _sfx_cache.get(cue)
	if stream == null:
		return
	var vol := linear_to_db(clampf(master_volume * sfx_volume, 0.0001, 1.0))
	for p in _sfx_players:
		if not p.playing:
			p.stream = stream
			p.volume_db = vol
			p.play()
			return
	_sfx_players[0].stream = stream
	_sfx_players[0].volume_db = vol
	_sfx_players[0].play()

func _build_sfx_library() -> void:
	_sfx_cache["coin"] = _synth_tone(880.0, 1320.0, 0.11, "sine", 0.35)
	_sfx_cache["jump"] = _synth_tone(240.0, 520.0, 0.16, "triangle", 0.40)
	_sfx_cache["slide"] = _synth_tone(320.0, 140.0, 0.18, "saw", 0.28)
	_sfx_cache["lane"] = _synth_tone(360.0, 440.0, 0.07, "sine", 0.22)
	_sfx_cache["powerup"] = _synth_tone(440.0, 990.0, 0.28, "triangle", 0.45)
	_sfx_cache["hit"] = _synth_tone(180.0, 65.0, 0.26, "square", 0.45)
	_sfx_cache["victory"] = _synth_tone(523.25, 1046.5, 0.45, "triangle", 0.45)
	_sfx_cache["click"] = _synth_tone(640.0, 720.0, 0.05, "sine", 0.20)

func _synth_tone(freq_start: float, freq_end: float, duration: float, wave: String, amp: float) -> AudioStreamWAV:
	var sample_rate := 22050
	var count := int(duration * sample_rate)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(1, count - 1))
		var freq := lerpf(freq_start, freq_end, t)
		phase += TAU * freq / float(sample_rate)
		var env := sin(PI * clampf(t, 0.0, 1.0))
		var raw := 0.0
		match wave:
			"square":
				raw = 1.0 if sin(phase) >= 0.0 else -1.0
			"triangle":
				raw = 2.0 * absf(2.0 * fmod(phase / TAU, 1.0) - 1.0) - 1.0
			"saw":
				raw = 2.0 * fmod(phase / TAU, 1.0) - 1.0
			_:
				raw = sin(phase)
		var sample := int(clampf(raw * env * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav

func _build_music_loop() -> void:
	var sample_rate := 22050
	var duration := 4.0
	var count := int(duration * sample_rate)
	var data := PackedByteArray()
	data.resize(count * 2)
	var notes := [261.63, 329.63, 392.00, 523.25, 392.00, 329.63, 293.66, 392.00]
	var phase := 0.0
	var bass_phase := 0.0
	for i in range(count):
		var sec := float(i) / float(sample_rate)
		var step := int(sec * 4.0) % notes.size()
		var local_t := fmod(sec * 4.0, 1.0)
		var freq: float = notes[step]
		phase += TAU * freq / float(sample_rate)
		bass_phase += TAU * (freq * 0.25) / float(sample_rate)
		var pluck := sin(phase) * exp(-local_t * 4.5) * 0.16
		var bass := sin(bass_phase) * 0.12
		var sample := int(clampf(pluck + bass, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = data
	_music_player.stream = wav

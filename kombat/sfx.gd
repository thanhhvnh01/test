extends Node
## Synthesised sound effects and music, so the project needs no audio files.

const RATE := 22050
const MUSIC_DB := -13.0
var sounds := {}
var voices: Array[AudioStreamPlayer] = []
var next := 0
var music := AudioStreamPlayer.new()
var ducking: Tween


func _ready() -> void:
	# Layered blows add up; the limiter keeps them from crackling. The bus outlives a rematch.
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	sounds = {
		"whoosh": _make(0.24, func(x: float, n: float) -> float: return n * pow(sin(PI * x / 0.24), 2.0) * 1.1, 0.2),
		# Blows: a falling bass drum for weight, a noise crack for contact, tanh for grit.
		"hit": _make(0.32, func(x: float, n: float) -> float: return tanh(2.4 * (_drop(x, 52.0, 150.0, 34.0) * exp(-x * 13.0) + n * exp(-x * 55.0) * 0.9 + sin(TAU * 310.0 * x) * exp(-x * 42.0) * 0.4)) * 0.9, 0.55),
		"heavy": _make(0.7, func(x: float, n: float) -> float: return tanh(3.2 * (_drop(x, 40.0, 170.0, 24.0) * exp(-x * 6.0) + n * (exp(-x * 40.0) * 1.1 + exp(-x * 8.0) * 0.35))) * 0.95, 0.35),
		"crack": _make(0.14, func(x: float, n: float) -> float: return tanh(2.5 * n * (exp(-x * 90.0) + (exp(-(x - 0.035) * 70.0) if x > 0.035 else 0.0))) * 0.7, 0.85),
		"slash": _make(0.34, func(x: float, n: float) -> float: return tanh(1.8 * (n * exp(-x * 20.0) + _drop(x, 60.0, 120.0, 30.0) * exp(-x * 14.0) * 0.8 + sin(TAU * 2300.0 * x) * exp(-x * 24.0) * 0.1)) * 0.85, 0.75),
		"clang": _make(0.5, func(x: float, n: float) -> float: return tanh(1.5 * ((sin(TAU * 830.0 * x) + sin(TAU * 1373.0 * x) + 0.6 * sin(TAU * 2190.0 * x)) * exp(-x * 13.0) * 0.25 + n * exp(-x * 60.0) * 0.6 + _drop(x, 70.0, 110.0, 30.0) * exp(-x * 16.0) * 0.7)), 0.7),
		"thud": _make(0.4, func(x: float, n: float) -> float: return tanh(2.6 * (_drop(x, 42.0, 80.0, 20.0) * exp(-x * 8.0) + n * exp(-x * 18.0) * 0.6)) * 0.9, 0.22),
		"crunch": _make(0.2, func(x: float, n: float) -> float: return n * exp(-fmod(x, 0.05) * 60.0) * (1.0 - x / 0.2) * 0.8, 0.8),
		"gong": _make(2.4, func(x: float, n: float) -> float: return (sin(TAU * 98.0 * x) + 0.6 * sin(TAU * 147.3 * x) + 0.45 * sin(TAU * 233.0 * x) + 0.3 * sin(TAU * 389.0 * x)) * exp(-x * 1.7) * 0.4 + n * exp(-x * 40.0) * 0.3, 0.5),
	}
	for i in 16:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)
	music.stream = _music()
	music.volume_db = MUSIC_DB
	add_child(music)
	music.play()


func play(id: String, db := 0.0, pitch := 1.0) -> void:
	var voice := voices[next]
	next = (next + 1) % voices.size()
	voice.stream = sounds[id]
	voice.volume_db = db - 4.0
	voice.pitch_scale = pitch
	voice.play()


## Music steps back for a moment, so a heavy blow has room.
func duck() -> void:
	if ducking:
		ducking.kill()
	music.volume_db = MUSIC_DB - 11.0
	ducking = create_tween()
	ducking.tween_interval(0.12)
	ducking.tween_property(music, "volume_db", MUSIC_DB, 0.5)


## A drum: pitch falls from low + drop to low.
func _drop(x: float, low: float, drop: float, speed: float) -> float:
	return sin(TAU * (low * x + drop / speed * (1.0 - exp(-x * speed))))


## smooth: 1 keeps raw noise, lower values muffle it.
func _make(seconds: float, wave: Callable, smooth: float) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(seconds * RATE))
	var noise := 0.0
	for i in samples.size():
		noise = lerpf(noise, randf_range(-1.0, 1.0), smooth)
		samples[i] = wave.call(float(i) / RATE, noise)
	return _wav(samples)


func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	return wav


## Four bars of war drums over a droning phrygian bass, looped.
func _music() -> AudioStreamWAV:
	var beat := int(RATE * 60.0 / 104.0)
	var out := PackedFloat32Array()
	out.resize(beat * 16)
	for step in 32:
		var at := step * beat / 2
		if step % 8 in [0, 3, 4, 6] or step in [29, 31]:
			var loud := 0.8 if step % 8 == 0 else 0.5
			for i in RATE / 4:
				var x := float(i) / RATE
				out[(at + i) % out.size()] += sin(TAU * (70.0 - 90.0 * x) * x) * exp(-x * 13.0) * loud
		if step % 4 == 2:
			for i in RATE / 14:
				out[(at + i) % out.size()] += randf_range(-0.2, 0.2) * exp(-i * 14.0 / RATE * 2.0)
		var note: float = [55.0, 55.0, 58.27, 55.0, 65.41, 58.27, 55.0, 49.0][(step / 2 + step / 16 * 3) % 8]
		for i in beat / 2:
			var x := float(i) / RATE
			out[at + i] += (sin(TAU * note * x) + 0.4 * sin(TAU * note * 2.0 * x) + 0.2 * sin(TAU * note * 3.0 * x)) * exp(-x * 4.0) * 0.3
	var wav := _wav(out)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = out.size()
	return wav

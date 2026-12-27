extends Node
# Procedural SFX synthesis (no downloads): footsteps by surface, chimes,
# UI blips, bird chirps. AudioStreamWAV generated at startup, 16-bit mono.
# Volumes tasteful; master volume via AudioServer bus (settings).

const RATE := 22050
var players: Array = []
var streams: Dictionary = {}
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 777
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		players.append(p)
	streams["step_dirt"] = _noise_burst(0.13, 700.0, 0.50)
	streams["step_grass"] = _noise_burst(0.20, 500.0, 0.34)
	streams["step_stone"] = _noise_burst(0.07, 1800.0, 0.55)
	streams["step_wet"] = _noise_burst(0.19, 900.0, 0.52)
	streams["step_snow"] = _noise_burst(0.16, 1200.0, 0.40)
	streams["chime_pickup"] = _notes([659.0, 880.0], 0.09, 0.55)
	streams["chime_view"] = _notes([440.0, 659.0, 880.0], 0.11, 0.5)
	streams["chime_quest"] = _notes([523.0, 784.0], 0.12, 0.55)
	streams["chime_complete"] = _notes([523.0, 659.0, 784.0, 1047.0], 0.14, 0.6)
	streams["blip"] = _notes([660.0], 0.0, 0.22)
	streams["confirm"] = _notes([880.0], 0.0, 0.28)
	streams["bird"] = _chirp()

func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w

func _noise_burst(dur: float, cutoff: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var a := clampf(cutoff / RATE, 0.01, 0.9) # one-pole lowpass coefficient-ish
	var lp := 0.0
	for i in n:
		var white := rng.randf_range(-1.0, 1.0)
		lp += a * (white - lp)
		var env := pow(1.0 - float(i) / n, 1.6)
		out[i] = lp * amp * env * 2.2
	return _wav(out)

func _notes(freqs: Array, gap: float, amp: float) -> AudioStreamWAV:
	var dur := gap * freqs.size() + 0.85
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for k in freqs.size():
		var f: float = freqs[k]
		var start := int(gap * k * RATE)
		for i in range(start, n):
			var t := float(i - start) / RATE
			var env := exp(-3.2 * t)
			out[i] += amp * env * (sin(TAU * f * t) + 0.25 * sin(TAU * f * 2.0 * t))
	return _wav(out)

func _chirp() -> AudioStreamWAV:
	var n := int(0.42 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var f := 2600.0 + 900.0 * sin(TAU * 6.0 * t)
		var env := sin(PI * clampf(t / 0.42, 0.0, 1.0))
		out[i] = 0.16 * env * sin(TAU * f * t)
	return _wav(out)

func play(name: String, volume_db := -14.0, pitch := 1.0) -> void:
	if not streams.has(name):
		return
	for p in players:
		if not p.playing:
			p.stream = streams[name]
			p.volume_db = volume_db
			p.pitch_scale = pitch
			p.play()
			return

func footstep(surface: String) -> void:
	var vol := {"dirt": -18.0, "grass": -22.0, "stone": -16.0, "wet": -17.0, "snow": -20.0}
	play("step_" + surface, vol.get(surface, -18.0), rng.randf_range(0.92, 1.08))

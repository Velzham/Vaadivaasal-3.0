extends Node
## Lightweight procedural audio manager (Music + SFX buses) using synthesized PCM AudioStreamWAV.
## Works cleanly offline with zero external audio assets and responds immediately to volume settings.

const SAMPLE_RATE := 22050
const BUS_MUSIC := "Music"
const BUS_SFX := "SFX"

var _music_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_idx: int = 0
var _clips: Dictionary = {}
var _headless: bool = false

func _ready():
	_headless = DisplayServer.get_name() == "headless"
	_ensure_buses()
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = BUS_MUSIC
	_music_player.volume_db = -14.0
	add_child(_music_player)
	for i in 10:
		var sp := AudioStreamPlayer.new()
		sp.bus = BUS_SFX
		add_child(sp)
		_sfx_players.append(sp)
	if not _headless:
		_build_clips()

func _ensure_buses():
	for bus_name in [BUS_MUSIC, BUS_SFX]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")

func set_volumes(music_linear: float, sfx_linear: float):
	_set_bus_linear(BUS_MUSIC, music_linear)
	_set_bus_linear(BUS_SFX, sfx_linear)

func _set_bus_linear(bus_name: String, lin: float):
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var clamped := clampf(lin, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, clamped < 0.01)
	if clamped >= 0.01:
		AudioServer.set_bus_volume_db(idx, linear_to_db(clamped))

func play(kind: String):
	if _headless or not _clips.has(kind):
		return
	var sp := _sfx_players[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % _sfx_players.size()
	sp.stream = _clips[kind]
	sp.volume_db = 0.0
	sp.pitch_scale = 1.0
	sp.play()

## One blow of the hold: hoof, slam, snort. db and pitch vary with the force.
func hit(kind: String, db := 0.0, pitch := 1.0):
	if _headless or not _clips.has(kind):
		return
	var sp := _sfx_players[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % _sfx_players.size()
	sp.stream = _clips[kind]
	sp.volume_db = db - 3.0
	sp.pitch_scale = pitch
	sp.play()

func play_click():
	play("click")

func play_confirm():
	play("confirm")

func play_coin():
	play("coin")

func play_error():
	play("error")

func play_care():
	play("care")

func play_train():
	play("train")

func play_victory():
	play("victory")

func play_defeat():
	play("defeat")

func play_achievement():
	play("achievement")

# MISSING SOUND: background music. The synthesised drone that stood in for it was heard as a
# constant buzz, so nothing plays here until a real track exists. Set _music_player.stream to it.

func arena_sound(parent:Node3D, bell:bool):
	if _headless:return
	var sound=AudioStreamPlayer3D.new()
	sound.bus=BUS_SFX
	sound.unit_size=14
	sound.stream=_clips["gate_bell" if bell else "drums"]
	parent.add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()

# Body sounds from noise and one falling tone. band = [low cut, high cut] in Hz, beats = [start s, length s, level].
func _synth_body(dur: float, tone: Array, tone_level: float, band: Array, noise_level: float, beats: Array) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var low := 0.0
	var high := 0.0
	var turn := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		turn += TAU * lerpf(tone[0], tone[1], clampf(t / dur * 2.0, 0, 1)) / SAMPLE_RATE
		low += (r.randf_range(-1, 1) - low) * minf(1.0, TAU * band[1] / SAMPLE_RATE)
		high += (low - high) * minf(1.0, TAU * band[0] / SAMPLE_RATE)
		var env := 0.0
		for b in beats:
			var x: float = (t - b[0]) / b[1]
			if x >= 0.0 and x < 1.0: env += b[2] * minf(1.0, x * 14.0) * pow(1.0 - x, 2.0)
		var s := (sin(turn) * tone_level + (low - high) * noise_level) * env
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32000))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = data
	return wav

func _build_clips():
	_clips["hoof"] = _synth_body(.20, [95.0, 42.0], .8, [60.0, 900.0], 1.3, [[0.0, .2, .8]])
	_clips["slam"] = _synth_body(.34, [120.0, 38.0], .9, [90.0, 2200.0], 1.5, [[0.0, .1, .7], [.012, .32, .8]])
	_clips["snort"] = _synth_body(.62, [70.0, 55.0], .12, [260.0, 1700.0], 3.0, [[0.0, .22, .7], [.2, .42, .95]])
	_clips["gore"] = _synth_body(.42, [150.0, 34.0], 1.0, [120.0, 3600.0], 1.4, [[0.0, .06, 1.0], [.02, .4, .8]])
	_clips["gate_bell"]=_synth_tone([780.0,1213.0,2051.0],.32,.38)
	_clips["drums"]=_synth_notes([[92,.15],[174,.075],[175,.075],[81,.21],[154,.09],[90,.26]],.56)
	_clips["click"] = _synth_tone([520.0], 0.055, 0.22, "triangle")
	_clips["confirm"] = _synth_notes([[440.0, 0.08], [587.33, 0.14]], 0.24)
	_clips["coin"] = _synth_notes([[880.0, 0.06], [1174.66, 0.14]], 0.24)
	_clips["error"] = _synth_notes([[210.0, 0.09], [160.0, 0.14]], 0.25)
	_clips["care"] = _synth_notes([[392.0, 0.09], [493.88, 0.10], [587.33, 0.18]], 0.22)
	_clips["train"] = _synth_notes([[180.0, 0.08], [270.0, 0.08], [360.0, 0.14]], 0.26)
	_clips["victory"] = _synth_notes([[440.0, 0.11], [554.37, 0.11], [659.25, 0.12], [880.0, 0.30]], 0.28)
	_clips["defeat"] = _synth_notes([[293.66, 0.14], [246.94, 0.16], [196.0, 0.26]], 0.24)
	_clips["achievement"] = _synth_notes([[587.33, 0.09], [739.99, 0.09], [880.0, 0.10], [1174.66, 0.28]], 0.26)

func _synth_tone(freqs: Array, dur: float, amp: float, wave: String = "sine") -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var env := sin(PI * clampf(t / dur, 0.0, 1.0))
		var s := 0.0
		for f in freqs:
			if wave == "triangle":
				s += 2.0 * absf(2.0 * fmod(t * f, 1.0) - 1.0) - 1.0
			else:
				s += sin(TAU * f * t)
		s = (s / maxf(1.0, float(freqs.size()))) * env * amp
		var v := clampi(int(s * 32767.0), -32767, 32767)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = SAMPLE_RATE
	st.stereo = false
	st.data = data
	return st

func _synth_notes(notes: Array, amp: float) -> AudioStreamWAV:
	var total := 0.0
	for pair in notes:
		total += float(pair[1])
	var n := int(total * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var cursor := 0
	for pair in notes:
		var freq := float(pair[0])
		var dur := float(pair[1])
		var count := int(dur * SAMPLE_RATE)
		for i in count:
			var idx := cursor + i
			if idx >= n:
				break
			var t := float(i) / SAMPLE_RATE
			var u := clampf(t / dur, 0.0, 1.0)
			var env := minf(1.0, u * 12.0) * pow(1.0 - u, 1.4)
			var s := (sin(TAU * freq * t) * 0.72 + sin(TAU * freq * 2.0 * t) * 0.22) * env * amp
			var v := clampi(int(s * 32767.0), -32767, 32767)
			data[idx * 2] = v & 0xFF
			data[idx * 2 + 1] = (v >> 8) & 0xFF
		cursor += count
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = SAMPLE_RATE
	st.stereo = false
	st.data = data
	return st

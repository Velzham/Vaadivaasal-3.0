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
	for i in 4:
		var sp := AudioStreamPlayer.new()
		sp.bus = BUS_SFX
		add_child(sp)
		_sfx_players.append(sp)
	if not _headless:
		_build_clips()
		_start_ambient_music()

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

func _start_ambient_music():
	var stream := _make_ambient_loop(4.0)
	_music_player.stream = stream
	_music_player.play()

func arena_sound(parent:Node3D, bell:bool):
	if _headless:return
	var sound=AudioStreamPlayer3D.new()
	sound.bus=BUS_SFX
	sound.unit_size=14
	sound.stream=_clips["gate_bell" if bell else "drums"]
	parent.add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()

func _build_clips():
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

func _make_ambient_loop(dur: float) -> AudioStreamWAV:
	# Gentle warm tanpura-like drone (Sa-Pa-Sa: D3 146.83 Hz, A3 220 Hz, D4 293.66 Hz) + soft rhythmic pulse
	var n := int(dur * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var drone := sin(TAU * 146.83 * t) * 0.35 + sin(TAU * 220.0 * t) * 0.24 + sin(TAU * 293.66 * t) * 0.14
		var swell := 0.7 + 0.3 * sin(TAU * t / dur)
		# Soft 1-beat per second thavil pulse
		var beat_t := fmod(t, 1.0)
		var pulse := sin(TAU * 98.0 * beat_t) * exp(-beat_t * 14.0) * 0.18
		var s := (drone * swell * 0.14 + pulse)
		var v := clampi(int(s * 32767.0), -32767, 32767)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = SAMPLE_RATE
	st.stereo = false
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_begin = 0
	st.loop_end = n
	st.data = data
	return st

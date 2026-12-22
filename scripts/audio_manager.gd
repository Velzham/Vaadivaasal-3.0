extends Node
## All sound of the game. PERMANENT RULE (Vi, 22 Dec 2026, STATUS.md): only a soft, low, rounded thud for impacts and
## quiet, soft hoofbeats. Nothing sharp, distorted or sudden. Peaks never above -12 dB, limiter on the master, M mutes.

const SAMPLE_RATE := 22050
const BUS_MUSIC := "Music"
const BUS_SFX := "SFX"
const CEILING_DB := -12.0
const THUD_DB := -15.0           # peak of the loudest thud
const HOOF_DB := -25.0           # peak of the loudest hoofbeat
const THUD_GAP := .28            # s, so that blows never pile up
const HOOF_GAP := .085

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _thud: AudioStreamWAV
var _hoof: AudioStreamWAV
var _wait := {"thud": 0.0, "hoof": 0.0}
var _headless := false

func _ready():
	_headless = DisplayServer.get_name() == "headless"
	for bus_name in [BUS_MUSIC, BUS_SFX]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = CEILING_DB
	limiter.pre_gain_db = 0.0
	AudioServer.add_bus_effect(0, limiter)
	_thud = round_tone(.42, 104.0, 56.0, .028)
	_hoof = round_tone(.13, 128.0, 84.0, .016)
	for i in 6:
		var sp := AudioStreamPlayer.new()
		sp.bus = BUS_SFX
		add_child(sp)
		_players.append(sp)

func _process(dt: float):
	for k in _wait: _wait[k] = maxf(0.0, _wait[k] - dt)

func _unhandled_key_input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		AudioServer.set_bus_mute(0, not muted())

func muted() -> bool:
	return AudioServer.is_bus_mute(0)

func set_volumes(music_linear: float, sfx_linear: float):
	for pair in [[BUS_MUSIC, music_linear], [BUS_SFX, sfx_linear]]:
		var idx := AudioServer.get_bus_index(pair[0])
		var level := clampf(pair[1], 0.0, 1.0)
		AudioServer.set_bus_mute(idx, level < .01)
		if level >= .01: AudioServer.set_bus_volume_db(idx, linear_to_db(level))

## A body hits something. force 0..1.
func thud(force := 1.0):
	_play("thud", _thud, THUD_DB + lerpf(-9.0, 0.0, clampf(force, 0.0, 1.0)), THUD_GAP)

func hoof(force := 1.0):
	_play("hoof", _hoof, HOOF_DB + lerpf(-8.0, 0.0, clampf(force, 0.0, 1.0)), HOOF_GAP)

func _play(kind: String, clip: AudioStream, db: float, gap: float):
	if _headless or _wait[kind] > 0.0: return
	_wait[kind] = gap
	var sp := _players[_next]
	_next = (_next + 1) % _players.size()
	sp.stream = clip
	sp.volume_db = db
	sp.pitch_scale = randf_range(.94, 1.06)
	sp.play()

## A falling low tone with a round start and a round end. Peak 1.0 (0 dB): the player sets the level.
static func round_tone(dur: float, from_hz: float, to_hz: float, attack: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var wave := PackedFloat32Array()
	var peak := .0001
	var turn := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		turn += TAU * lerpf(from_hz, to_hz, minf(1.0, t / dur * 1.6)) / SAMPLE_RATE
		var env := smoothstep(0.0, attack, t) * exp(-t / dur * 4.0) * (1.0 - smoothstep(dur * .6, dur, t))
		wave.append((sin(turn) + .22 * sin(turn * 2.0)) * env)
		peak = maxf(peak, absf(wave[i]))
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n: data.encode_s16(i * 2, int(wave[i] / peak * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = data
	return wav

# The menus and the bout still call these. They are silent by the rule above.
func play(_kind: String): pass
func play_click(): pass
func play_confirm(): pass
func play_coin(): pass
func play_error(): pass
func play_care(): pass
func play_train(): pass
func play_victory(): pass
func play_defeat(): pass
func play_achievement(): pass
func arena_sound(_parent: Node3D, _bell: bool): pass

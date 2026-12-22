class_name FightHud
extends Control
## What makes the fight readable: the hump marker, HOLD ON with the grip level, the two counter prompts,
## the first-bout lessons, and the proof that the bull touched him before a knockdown.
## arena.gd calls it and applies the results. It never decides a win or a loss.

const TOUCH := 0.12            # m of daylight still counted as a visible touch
const LESSONS := ["leap", "brace", "lean"]
# Bull bone, radius in the arena (m).
const BULL_PARTS := [["horn_L", .10], ["horn_R", .10], ["head", .30], ["neck2", .32], ["neck1", .40],
	["chest", .55], ["brisket", .42], ["spine2", .55], ["com", .58], ["fN_hoof", .17], ["fF_hoof", .17], ["hN_hoof", .17], ["hF_hoof", .17]]
const MAN_PARTS := [["pelvis", .18], ["spine_03", .22], ["Head", .13], ["hand_l", .07], ["hand_r", .07],
	["calf_l", .09], ["calf_r", .09], ["foot_l", .09], ["foot_r", .09]]

var a: Node3D                  # the arena
var bull_at := []              # [position, radius, bone name], from the drawn pose
var man_at := []
var falls := []                # one entry for every fall of this bout
var lesson := ""               # "", leap, brace, lean
var learned := {}
# A test or a trial copy with its own save keeps its lessons beside that save, not in the player's folder.
var lesson_file: String = OS.get_environment("VV_SAVE_PATH") + ".lesson.cfg" if OS.get_environment("VV_SAVE_PATH") != "" else "user://fight_lesson.cfg"
var key := 0                   # spin: -1 left, 1 right
var flash_t := 0.0             # s of feedback after a counter
var flash_good := false
var grip_shown := 1.0

func setup(arena: Node3D, teach: bool) -> void:
	a = arena
	name = "FightHud"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if teach:
		var file := ConfigFile.new()
		if file.load(lesson_file) == OK:
			for k in LESSONS:
				learned[k] = bool(file.get_value("done", k, false))
		_next_lesson()

func watch(bull_skel: Skeleton3D, man_skel: Skeleton3D) -> void:
	_watch(bull_skel, BULL_PARTS, bull_at)
	_watch(man_skel, MAN_PARTS, man_at)

func _watch(sk: Skeleton3D, parts: Array, into: Array) -> void:
	var ids := []
	for part in parts:
		var id := sk.find_bone(part[0])
		if id >= 0:
			ids.append([id, part[1], part[0]])
	sk.skeleton_updated.connect(func():
		into.clear()
		for i in ids:
			var pose := sk.global_transform * sk.get_bone_global_pose(i[0])
			into.append([pose.origin, i[1], i[2]])
			# The horn bone sits at the root of the horn. The shaft reaches further.
			if i[2] == "horn_L":
				into.append([pose * sk.get_bone_global_rest(i[0]).affine_inverse() * Vector3(.097, 1.156, .63), i[1], i[2]])
			elif i[2] == "horn_R":
				into.append([pose * sk.get_bone_global_rest(i[0]).affine_inverse() * Vector3(-.108, 1.156, .663), i[1], i[2]]))

## Smallest daylight between the bull and Veeran in metres, and the bull part. only = a part of the bone name.
func gap(only := "") -> Array:
	var best := INF
	var part := ""
	for b in bull_at:
		if only != "" and not only in b[2]:
			continue
		for m in man_at:
			var d: float = b[0].distance_to(m[0]) - b[1] - m[1]
			if d < best:
				best = d
				part = b[2]
	return [best, part]

func touching(only := "") -> bool:
	return gap(only)[0] <= TOUCH

func fell(cause: String) -> void:
	var g := gap()
	falls.append({"cause": cause, "part": g[1], "gap": snappedf(g[0], .01), "bull": a.brain.st, "at": snappedf(a.match_time, .1)})
	if OS.get_environment("VV_FALL_LOG") != "":
		print("FALL ", falls.back())

# --- lessons --------------------------------------------------------------------------

func _next_lesson() -> void:
	lesson = ""
	for k in LESSONS:
		if not learned.get(k, false):
			lesson = k
			return

func done(k: String) -> void:
	if lesson != k:
		return
	learned[k] = true
	var file := ConfigFile.new()
	for n in learned:
		file.set_value("done", n, learned[n])
	file.save(lesson_file)
	_next_lesson()

## The only hold move the bull may try while this lesson is open.
func only_move() -> String:
	return {"brace": "buck", "lean": "spin"}.get(lesson, "")

# --- prompts --------------------------------------------------------------------------

## A new spin: the arrow is the side of the screen the head turns to. Returns the world lean that answers it.
func new_spin(heading: float, turn: float) -> Vector2:
	var into := Vector2(-sin(heading), cos(heading)) * turn
	var screen := BroadcastCam.world_to_screen(into)
	key = int(signf(screen.x)) if absf(screen.x) > .35 else int(turn)
	return BroadcastCam.screen_to_world(Vector2(key, 0))

func counter(good: bool) -> void:
	flash_t = .8
	flash_good = good

func _process(dt: float) -> void:
	flash_t = maxf(0.0, flash_t - dt)
	if a != null:
		grip_shown = move_toward(grip_shown, clampf(a.stamina, 0.0, 1.0), dt * 1.2)
	queue_redraw()

func _screen(world_at: Vector3) -> Vector2:
	var view: Vector2 = a.get_viewport().get_visible_rect().size
	return a.camera.unproject_position(world_at) * size / view

func _text(at: Vector2, words: String, px: int, colour: Color) -> void:
	var font := get_theme_default_font()
	var w := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string_outline(font, at - Vector2(w * .5, 0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 10, RevampTheme.color("ink"))
	draw_string(font, at - Vector2(w * .5, 0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, colour)

func _draw() -> void:
	if a == null or a.brain == null or a.round_done():
		return
	var gold := RevampTheme.color("gold")
	var red := RevampTheme.color("accent")
	var pale := RevampTheme.color("base")
	var mid := Vector2(size.x * .5, 0)
	if a.leap_ready():
		var at := _screen(a.hump_point() + Vector3(0, .35, 0))
		var beat := 1.0 + .12 * sin(Time.get_ticks_msec() / 90.0)
		draw_arc(at, 17.0 * beat, 0, TAU, 32, RevampTheme.color("ink"), 8.0, true)
		draw_arc(at, 17.0 * beat, 0, TAU, 32, gold, 4.0, true)
		_text(at - Vector2(0, 30), "SPACE", 26, gold)
	elif lesson == "leap" and not a.caught and not a.leap.active():
		_text(mid + Vector2(0, 96), "Run beside the hump. Press SPACE on the gold ring.", 28, pale)
	if not a.caught:
		if flash_t > 0 and not flash_good:
			_text(mid + Vector2(0, 150), "GRIP LOST", 40, red)
		return
	var throwing: bool = a.brain.ev_kind.begins_with("throw")
	_text(mid + Vector2(0, 100), "THROWN!" if throwing else "HOLD ON", 46, red if throwing else gold)
	var bar := Rect2(mid.x - 160, 114, 320, 18)
	draw_rect(bar.grow(3), RevampTheme.color("ink"))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * grip_shown, bar.size.y)), gold.lerp(red, 1.0 - grip_shown))
	_text(mid + Vector2(0, 160), "GRIP %d%%" % int(grip_shown * 100.0), 20, pale)
	var kind: String = a.brain.ev_kind
	var at := mid + Vector2(0, 232)
	if kind in ["buck", "rear"] and a.taps == 0 and a.brain.ev_t < BullBrain.TELE + .4:
		_text(at, "SPACE  -  BRACE!", 54, gold)
		if lesson == "brace":
			_text(at + Vector2(0, 40), "His head drops before he bucks.", 24, pale)
	elif kind == "spin" and a.brain.ev_t < BullBrain.TELE + BullBrain.ACT:
		var colour := pale if a.brain.lean_ok >= a.brain.counter_lean else gold
		var centre := at + Vector2(0, -18)
		var tip := centre + Vector2(150 * key, 0)
		var tail := centre - Vector2(30 * key, 0)
		draw_line(tail, tip, RevampTheme.color("ink"), 30.0)
		draw_colored_polygon(PackedVector2Array([tip + Vector2(52 * key, 0), tip + Vector2(0, -38), tip + Vector2(0, 38)]), colour)
		draw_line(tail, tip, colour, 20.0)
		_text(at + Vector2(0, 52), "LEAN %s - into the turn" % ("RIGHT" if key > 0 else "LEFT"), 30, colour)
		if lesson == "lean":
			_text(at + Vector2(0, 86), "His head turns before he spins.", 24, pale)
	elif flash_t > 0:
		_text(at, "HELD!" if flash_good else "SLIPPING!", 44, gold if flash_good else red)

class_name FightHud
extends Control
## What makes the fight readable: the hump marker, the grip and the arms beside him, the first-bout lesson,
## and the proof that the bull touched him before a knockdown.
## arena.gd calls it and applies the results. It never decides a win or a loss.

const TOUCH := 0.12            # m of daylight still counted as a visible touch
const LESSONS := ["leap"]
# Bull bone, radius in the arena (m).
const BULL_PARTS := [["horn_L", .10], ["horn_R", .10], ["head", .30], ["neck2", .32], ["neck1", .40],
	["chest", .55], ["brisket", .42], ["spine2", .55], ["com", .58], ["fN_hoof", .17], ["fF_hoof", .17], ["hN_hoof", .17], ["hF_hoof", .17]]
const MAN_PARTS := [["pelvis", .18], ["spine_03", .22], ["Head", .13], ["hand_l", .07], ["hand_r", .07],
	["calf_l", .09], ["calf_r", .09], ["foot_l", .09], ["foot_r", .09]]

var a: Node3D                  # the arena
var bull_at := []              # [position, radius, bone name], from the drawn pose
var man_at := []
var falls := []                # one entry for every fall of this bout
var lesson := ""               # "", leap
var learned := {}
# A test or a trial copy with its own save keeps its lessons beside that save, not in the player's folder.
var lesson_file: String = OS.get_environment("VV_SAVE_PATH") + ".lesson.cfg" if OS.get_environment("VV_SAVE_PATH") != "" else "user://fight_lesson.cfg"
var grip_shown := 1.0

# --- learning the hold: the first three are against a slower bull ---------------
const QUICK := 4.0             # s. Two falls in a row before this bring SPACE back
static var session := {"holds": 0, "quick": 0}     # the hold test saves nothing
var teaching := false
var quick := 0

func _holds() -> int:
	return int(session.holds) if a.hold_only else (int(learned.get("holds", 0)) if teaching else 3)

func hold_lesson() -> int:
	var n := _holds()
	return n + 1 if n < 3 else 0

## SPACE shows only while he learns, and after two quick falls in a row.
func coach() -> bool:
	return a.struggle.lesson > 0 or (session.quick if a.hold_only else quick) >= 2

func hold_over(seconds: float) -> void:
	var n: int = (session.quick if a.hold_only else quick) + 1 if seconds < QUICK else 0
	if a.hold_only:
		session.quick = n
		session.holds += 1
		return
	quick = n
	if teaching and _holds() < 3:
		learned["holds"] = _holds() + 1
		_save_lessons()

# --- the three controls: shown at the start, each one turns gold when it is used --------
var keys := {"move": false, "dodge": false, "leap": false}
var keys_t := 0.0              # s since all three were used
const KEY_TEXT := [["move", "ARROWS / WASD", "Move"], ["dodge", "SHIFT", "Dodge"], ["leap", "SPACE", "Leap, then grip"]]

func used(k: String) -> void:
	keys[k] = true

func _keys(dt_shown: float, gold: Color, pale: Color) -> void:
	var fade := 1.0 - clampf(dt_shown - .8, 0.0, 1.0)
	if fade <= 0.0: return
	var ink := RevampTheme.color("ink")
	var font := get_theme_default_font()
	var wide := 236.0
	for i in 3:
		var row: Array = KEY_TEXT[i]
		var at := Vector2(24.0 + wide * .5, size.y - 338.0 + i * 60.0)      # the left edge: clear of the two
		var hot: bool = keys[row[0]]
		draw_rect(Rect2(at - Vector2(wide * .5, 26), Vector2(wide, 52)), Color(ink, .82 * fade))
		draw_rect(Rect2(at - Vector2(wide * .5, 26), Vector2(wide, 52)), Color(gold if hot else pale, (1.0 if hot else .45) * fade), false, 3.0)
		var words: String = row[1] if not a.touch.visible else ["STICK", "DODGE", "LEAP"][i]
		draw_string(font, at + Vector2(-wide * .5, -3), words, HORIZONTAL_ALIGNMENT_CENTER, wide, 20, Color(gold, fade))
		draw_string(font, at + Vector2(-wide * .5, 18), row[2], HORIZONTAL_ALIGNMENT_CENTER, wide, 17, Color(pale, fade))

func setup(arena: Node3D, teach: bool) -> void:
	a = arena
	name = "FightHud"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	teaching = teach
	if teach:
		var file := ConfigFile.new()
		if file.load(lesson_file) == OK:
			for k in LESSONS:
				learned[k] = bool(file.get_value("done", k, false))
			learned["holds"] = int(file.get_value("done", "holds", 0))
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
	_save_lessons()
	_next_lesson()

func _save_lessons() -> void:
	var file := ConfigFile.new()
	for n in learned:
		file.set_value("done", n, learned[n])
	file.save(lesson_file)

# --- prompts --------------------------------------------------------------------------

func _process(dt: float) -> void:
	if a != null:
		if keys.values().all(func(x): return x): keys_t += dt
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
		_text(mid + Vector2(0, 96), "Let it charge. Dodge late. Then SPACE on the gold ring.", 28, pale)
	if a.brain.duel != null and not a.modes.special() and not a.hold_only: _keys(keys_t, gold, pale)
	if not a.caught:
		return
	if coach(): _coach(gold, pale)
	# Outer arc: grip. Inner arc: the strength left in his arms.
	var c := _screen(a.struggle.hump_at) - Vector2(0, 118)
	c.y = maxf(c.y, 78.0)
	var g: float = grip_shown
	draw_arc(c, 25.0, PI, TAU, 32, Color(RevampTheme.color("ink"), .75), 11.0, true)
	draw_arc(c, 25.0, PI, PI + PI * g, 32, red.lerp(gold, smoothstep(.15, .6, g)), 7.0, true)
	draw_arc(c, 15.0, PI, TAU, 24, Color(RevampTheme.color("ink"), .75), 7.0, true)
	draw_arc(c, 15.0, PI, PI + PI * a.struggle.arms, 24, red if a.struggle.spent else pale, 4.0, true)

# SPACE at the moment to grip. It turns gold when he does it.
func _coach(gold: Color, pale: Color) -> void:
	var k: Struggle = a.struggle
	if k.phase == "calm": return
	var mid := _screen(Vector3((a.b.x - 420) * .02, 1.0, (a.b.y - 245) * .02))
	if (k.phase == "move" or k.seg.has("tell") and k.seg_t > k.seg.len - .25):
		_text(mid + Vector2(0, 190), "SPACE", 28, gold if k.clamp_w > .5 else pale)

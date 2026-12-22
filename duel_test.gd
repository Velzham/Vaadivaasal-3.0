extends Node
## Opens straight into the duel. No menus, nothing is saved. R starts it again.
func _ready():
	OS.set_environment("VV_NO_SAVE","1")
	ArenaPractice.duel_only=true
	if "--keytest" in OS.get_cmdline_user_args(): get_tree().root.add_child.call_deferred(KeyTest.new())
	get_tree().change_scene_to_file.call_deferred("res://arena.tscn")

## Checks every key inside the exported app: app -- --keytest
class KeyTest extends Node:
	const WAYS := {KEY_W: Vector2.UP, KEY_A: Vector2.LEFT, KEY_S: Vector2.DOWN, KEY_D: Vector2.RIGHT, KEY_UP: Vector2.UP, KEY_LEFT: Vector2.LEFT, KEY_DOWN: Vector2.DOWN, KEY_RIGHT: Vector2.RIGHT}
	var bad := 0
	var lost := 0      # the window lost the keyboard: the system then releases every held key

	func _notification(what: int) -> void:
		if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT: lost += 1

	func key(k: int, down: bool) -> void:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)

	func ticks(n: int) -> void:
		for i in n: await get_tree().physics_frame

	func _ready() -> void:
		await ticks(200)
		var a = get_tree().current_scene
		for k in WAYS:
			for with in [0, KEY_SHIFT, KEY_SPACE]:
				key(KEY_R, true)
				key(KEY_R, false)
				await ticks(6)
				key(k, true)
				await ticks(24)
				var way: Vector2 = BroadcastCam.world_to_screen(a.vel).normalized()
				var speed: float = a.vel.length()
				var good: bool = a.vel.length() > 60 and way.dot(WAYS[k]) > .9
				var did := ""
				var took := ""
				if with:
					key(with, true)
					var frame := Engine.get_process_frames()
					var wait := 0
					while wait < 60 and not a.leap.active() and a.dash <= 0:
						await ticks(1)
						wait += 1
					took = "%d ms, %d frames, bull %s" % [wait * 1000 / 120, Engine.get_process_frames() - frame, a.duel.act]
					did = "leap" if a.leap.active() else "dodge" if a.dash > 0 else "nothing"
					good = good and did == ("leap" if with == KEY_SPACE else "dodge")
					key(with, false)
				key(k, false)
				if not good: bad += 1
				print("%s %s%s %s %s  v %.0f dir %.2f focus lost %d" % ["PASS" if good else "FAIL", OS.get_keycode_string(k), " + " + OS.get_keycode_string(with) if with else "", did, took, speed, way.dot(WAYS[k]), lost])
		var was: bool = Audio.muted()
		key(KEY_M, true)
		key(KEY_M, false)
		await ticks(3)
		if Audio.muted() == was: bad += 1
		print("%s M" % ("PASS" if Audio.muted() != was else "FAIL"))
		print("KEYS %s" % ("PASS" if bad == 0 else "FAIL"))
		get_tree().quit(bad)

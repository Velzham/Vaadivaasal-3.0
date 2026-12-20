extends SceneTree
## Capture revamp screens to /tmp/vv-screens/*.png (run windowed, not headless).

var _ran: bool = false

func _process(_dt: float) -> bool:
	if _ran:
		return false
	_ran = true
	run_all()
	return false

func run_all() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/vv-screens")
	var router: Control = load("res://revamp/main.tscn").instantiate()
	root.add_child(router)
	await process_frame
	for screen_name in ["splash", "home", "choose_calf", "bull_profile", "training", "arena_select", "sandai", "profile", "settings"]:
		router.show_screen(screen_name, {"calf": RevampData.calves(1)[0], "mode": "owner"}, false)
		for i in 90:
			await process_frame
		var img := root.get_texture().get_image()
		img.save_png("/tmp/vv-screens/%s.png" % screen_name)
		print("CAPTURED ", screen_name, " ", img.get_size())
	quit(0)

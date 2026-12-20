extends RevampScreen
## Gameplay HUD (north star 10): Vaadivaasal straight WIDE lane, tower
## telecast camera (sports broadcast), bull runs gate -> exit, zoom only
## on action (catch / bull hitting player), ample space to move and play
## (Vi, 21 Dec 2026). This is the HUD overlay screen; Enter launches the
## existing arena scene (pillar 2 owns engine/camera), return via victory.

func _init() -> void:
	northstar = "10-gameplay-telecast"
	northstar_dim = 0.08

func build_screen() -> void:
	var mode: String = params.get("mode", "owner")
	var calf: Dictionary = params.get("calf", RevampData.calves(1)[0])
	# Broadcast top bar
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	var live := RevampUI.dark_panel(0.78)
	live.custom_minimum_size = Vector2(430, 0)
	live.add_child(RevampUI.label("🔴 LIVE · JALLIKATTU\nVAADIVAASAL · %s" % str(params.get("arena", "Village Arena")).to_upper(), 22, "gold", true))
	top.add_child(live)
	var timer := RevampUI.dark_panel(0.78)
	timer.add_child(RevampUI.label("⏱ 01:47   HOLD THE BULL", 30, "on_accent", true))
	top.add_child(timer)
	var cam := RevampUI.dark_panel(0.78)
	cam.custom_minimum_size = Vector2(330, 0)
	cam.add_child(RevampUI.label("📺 CAM 01 · TOWER BROADCAST\nGrip x2.4 · Score 1,250", 20, "ice", true))
	top.add_child(cam)
	content.add_child(top)
	var expand := Control.new()
	expand.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(expand)
	# Bottom HUD: stamina/hold, zoom inset placeholder, controls
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 14)
	var bars := RevampUI.dark_panel(0.80)
	bars.custom_minimum_size = Vector2(420, 0)
	var bv := VBoxContainer.new()
	bv.add_child(RevampUI.label("🐂 BULL STAMINA", 19, "ice", true))
	bv.add_child(RevampUI.stat_bar("Stamina", 72))
	bv.add_child(RevampUI.label("✊ GRIP HOLD 78% · COMBO x3", 19, "gold", true))
	bars.add_child(bv)
	bottom.add_child(bars)
	var zoom := RevampUI.dark_panel(0.80)
	zoom.custom_minimum_size = Vector2(360, 0)
	zoom.add_child(RevampUI.label("🔍 ZOOM CAM 02 · CLOSE-UP\nCatch / hit moments only", 20, "on_accent", true))
	bottom.add_child(zoom)
	var start := RevampUI.nav_button("▶  RELEASE THE BULL", true, 84)
	start.pressed.connect(func() -> void: launch_arena.emit(mode))
	bottom.add_child(start)
	var pause := RevampUI.nav_button("⏸", false, 84)
	pause.custom_minimum_size = Vector2(90, 84)
	pause.size_flags_horizontal = Control.SIZE_SHRINK_END
	pause.pressed.connect(func() -> void: nav("pause", {"calf": calf, "mode": mode}))
	bottom.add_child(pause)
	content.add_child(bottom)

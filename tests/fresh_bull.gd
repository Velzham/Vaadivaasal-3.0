extends SceneTree
## Fresh Kangayam bull copy (bull/kangayam_bull_fresh.glb): 62-bone rig,
## 26 actions incl. 7 defensive clips, arena clip files include it.
var fails: Array[String] = []
var _ran := false
func check(n: String, ok: bool, info: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + n + (" | " + info if info != "" else ""))
	if not ok: fails.append(n)
func _process(_dt: float) -> bool:
	if _ran: return false
	_ran = true
	var bull = load("res://bull/kangayam_bull_fresh.glb").instantiate()
	root.add_child(bull)
	var sk: Skeleton3D = bull.find_child("Skeleton3D", true, false)
	check("fresh bull 62 bones", sk != null and sk.get_bone_count() == 62, str(sk.get_bone_count()) if sk else "none")
	var ap: AnimationPlayer = bull.find_child("AnimationPlayer", true, false)
	var anims := ap.get_animation_list() if ap else PackedStringArray()
	check("fresh bull 26 actions", anims.size() == 26, str(anims.size()))
	for c in ["buck","hind_kick_left","hind_kick_right","rear","horn_hook_left","horn_hook_right","stomp"]:
		check("defensive clip " + c, anims.has(c))
	check("arena loads fresh clips", FileAccess.get_file_as_string("res://arena.gd").contains("kangayam_bull_fresh.glb"))
	print("fresh_bull: ", "ALL PASS" if fails.is_empty() else str(fails.size()) + " FAIL")
	OS.exit_code = 0 if fails.is_empty() else 1
	quit()
	return true

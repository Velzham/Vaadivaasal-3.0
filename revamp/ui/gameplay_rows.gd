class_name RevampGameplayRows
extends RefCounted
## One list of arena controls for the pre-bout card and the pause menu.

static func rows(owner_mode: bool) -> Array:
	if owner_mode:
		return [["SPACE", "Shake when the needle is in the gold"], ["E", "Break for the open side"], ["P", "Pause"]]
	return [["WASD", "Move. Lean against the bull's pull"], ["SPACE", "Catch and hold. Tap twice in each move"], ["E", "Dodge. Horn grip on HORN NOW"], ["SHIFT", "Sprint"], ["C", "Sneak"], ["P", "Pause"]]

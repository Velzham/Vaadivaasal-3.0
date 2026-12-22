class_name RevampGameplayRows
extends RefCounted
## One list of arena controls for the pre-bout card and the pause menu.

static func rows(owner_mode: bool) -> Array:
	if owner_mode:
		return [["SPACE", "Shake when the needle is in the gold"], ["E", "Break for the open side"], ["P", "Pause"]]
	return [["WASD", "Move. Lean into a spin"], ["SPACE", "Leap on the gold ring. Brace when he bucks"], ["E", "Dodge. Step off the hump"], ["SHIFT", "Sprint"], ["C", "Sneak"], ["P", "Pause"]]

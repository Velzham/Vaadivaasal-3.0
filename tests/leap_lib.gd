extends "res://revamp/arena/bout_modes.gd"
## The bull on rails for the leap checks: stands, trots or gallops in a straight line.
var v := 0.0

func leads() -> bool:
	return true

func lead_bull(dt: float, _p: Vector2) -> void:
	var br = a.brain
	br.st = "assess"
	br.h = 0.0
	br.omega = 0.0
	br.spd = v
	br.b += Vector2(v * dt, 0)
	br.clip = "breathe" if v < 1.0 else ("trot" if v < 220.0 else "dash")
	br.cscale = 1.0
	br.ev_kind = ""
	br.threat = 0

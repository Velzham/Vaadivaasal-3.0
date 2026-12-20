extends Screen
## Training opens the full game arena in practice mode.

func on_init():
	ArenaPractice.practice = true
	gs.go_to("res://arena.tscn", false)

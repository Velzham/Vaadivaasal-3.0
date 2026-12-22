class_name Rage
extends RefCounted
## The hidden rage of the bull. One value for the duel (duel.gd) and the hold (struggle.gd), so it carries over the catch.
## It also remembers what he did, so that no move comes twice in a row. Numbers: data/rage.json.

enum {LOW, RISING, HIGH, FULL}
const SIGNATURE := ["paw", "root", "buck", "rear"]

var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rage.json"))
var value := 0.0
var last := ""                  # the last move, mirrored moves count as one
var last_power := ""
var count := {}                 # move -> how often in this bout
var log := []                   # names in order, for tests
var side := 1.0
var now := 0.0                  # s in this bout
var when := {}                  # move -> the last time

func begin(rng: RandomNumberGenerator) -> void:
	value = rng.randf_range(cfg.start[0], cfg.start[1])
	last = ""
	last_power = ""
	count.clear()
	when.clear()
	now = 0.0
	log.clear()

func add(x: float) -> void:
	value = clampf(value + x, 0.0, 1.0)

func gain(what: String, dt := 1.0) -> void:
	add(float(cfg.gain[what]) * dt)

func full() -> bool: return value >= 1.0

func level() -> int:
	return FULL if value >= 1.0 else HIGH if value >= float(cfg.level.high) else RISING if value >= float(cfg.level.rising) else LOW

## He does this move now.
func did(id: String) -> void:
	last = id
	count[id] = count.get(id, 0) + 1
	log.append(id)
	when[id] = now
	if id in ["rear", "buck"]: last_power = id

func spend(what: String) -> void:
	value = minf(value, float(cfg.after[what]))

## One of these, never the last one. A signature move that he has not shown in this bout is more likely.
func pick(ids: Array, rng: RandomNumberGenerator) -> String:
	var sum := 0.0
	var w := []
	for id in ids:
		var x := 0.0 if id == last else 1.0
		if id in SIGNATURE and not count.has(id): x *= 4.0
		w.append(x)
		sum += x
	if sum <= 0.0: return ids[0]
	var r := rng.randf() * sum
	for i in ids.size():
		r -= w[i]
		if r < 0.0 and w[i] > 0.0: return ids[i]
	return ids[w.find(w.max())]

func next_power() -> String:
	return "buck" if last_power == "rear" or last == "rear" else "rear"

## The displays he chooses from now. One that is overdue in this bout comes first, once he is angry enough.
func choice(table: Array) -> Array:
	var late := overdue()
	return [late] if late != "" else table[level()]

## He has shown both warnings in this bout.
func warned() -> bool: return count.has("root") and count.has("paw")

func overdue() -> String:
	if full():
		for id in ["root", "paw"]:
			if not count.has(id) and last != id: return id
	if level() > LOW:
		for id in ["paw", "root"]:
			if last != id and now > (float(when[id]) + float(cfg.due.again) if when.has(id) else float(cfg.due[id])): return id
	return ""

## Mostly the other side than before.
func other_side(rng: RandomNumberGenerator) -> float:
	side = -side if rng.randf() < .7 else side
	return side

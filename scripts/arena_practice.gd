extends Node
## Handover from the menus to the arena scene.

var practice := false
var hold_only := false   # the hold test: starts on the hump, no menus, no save
var duel_only := false   # the duel test: opens in the ring, no menus, no save
var drill := ""   # Career.DRILLS id. Empty = a normal bout

class_name MapHeights
## Every height belongs to one category: how he gets past it. The ranges are what he can do,
## `build` is what maps are made with, so that there is always a margin. Heights and colours
## are changed here and nowhere else.

enum { WALK, JUMP, GRAB, LAYER, CLIFF, CLIMB, SMOOTH }

## In order, each from where the one before it ends. A cliff that has a MapClimb is a climb. The
## last one is no height: it is the edge of a half layer, which becomes a wide slope later on.
const RANGES: Array[Dictionary] = [
	{"title": "Walk up", "to": 0.5, "build": 0.5},
	{"title": "Jump", "to": 1.25, "build": 1.0, "rope": Color(0.36, 0.76, 0.34)},
	{"title": "Jump and grab", "to": 2.25, "build": 2.0, "rope": Color(0.95, 0.83, 0.25)},
	{"title": "One layer", "to": 6.5, "build": 4.0, "rope": Color(0.93, 0.50, 0.15)},
	{"title": "Cliff", "to": INF, "build": 8.0, "rope": Color(0.92, 0.22, 0.18)},
	{"title": "Climb", "to": INF, "build": 8.0, "rope": Color(0.22, 0.52, 0.92)},
	{"title": "To be smoothed", "to": INF, "build": 2.0, "rope": Color(0.80, 0.45, 0.95)},
]

## These are never to be off: walk up, jump, and jump and grab.
const EXACT := 0.02
## A wall lower than this looks as if he could grab it, though he can't.
const LOOKS_LOW := 3.0


static func category(height: float) -> int:
	for i in RANGES.size():
		if height <= RANGES[i].to + EXACT:
			return i
	return CLIFF


## Whether a height is one that maps are built with. Layers and cliffs may shift.
static func is_clear(height: float) -> bool:
	if height >= LOOKS_LOW:
		return true
	var kind := category(height)
	return kind < LAYER and absf(height - RANGES[kind].build) <= EXACT

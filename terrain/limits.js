// The numbers that the terrain rules use, in one place. The rules themselves are in TERRAIN.md.
// Change a number here, save, and reload the drawing tool. Nothing needs building.
// From { to } this is plain JSON, so that Godot can read it too: keep it free of comments.
// Metres, but for steepest, which is degrees.
//
//   layer               the standard height
//   heights             what a terrace can be, before it goes on in whole layers
//   highest             the most a terrace or a height key can be
//   key_step            height keys are dragged in steps of this
//   step_to ... layer_to  how high a drop can be in each category; above layer_to is a cliff
//   strict_slack        how far off a strict height may be                       HEIGHT-1
//   looks_low           a wall lower than this looks as if he could grab it      HEIGHT-1, HEIGHT-3
//   steepest            what is walked on is no steeper                          SLOPE-1
//   least_climb         a climb is at least this tall                            CLIMB-2
//   headroom            free height over a bridge that passes under an overhang  BRIDGE-1
//   ramp_..., river_...   how narrow and how wide they can be
//   wall_farthest       how far a bottom, a key layer or a bridge's arc can be moved
//   ground_...          how small and how large a map can be
globalThis.TERRAIN_LIMITS = {
	"layer": 4,
	"heights": [0.5, 1, 2, 4, 8],
	"highest": 80,
	"key_step": 0.5,
	"step_to": 0.5,
	"jump_to": 1.25,
	"grab_to": 2.25,
	"layer_to": 6.5,
	"strict_slack": 0.1,
	"looks_low": 3,
	"steepest": 20,
	"least_climb": 7,
	"headroom": 3,
	"ramp_narrowest": 2,
	"ramp_widest": 40,
	"river_narrowest": 1,
	"river_widest": 30,
	"wall_farthest": 40,
	"ground_smallest": 20,
	"ground_largest": 2000
};

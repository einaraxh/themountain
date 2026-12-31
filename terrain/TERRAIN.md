# Terrain structures

The master file for the terrain: what every structure is, which parts and properties it has, and which rules it follows. The words here are the ones to use.

| File | What it is |
|---|---|
| `TERRAIN.md` | Definitions and rules |
| `limits.js` | The numbers in the rules. Change them there |
| `CHANGELOG.md` | One line for each change to a definition, a rule or a limit |
| `stage0/` | The drawing tool. How to draw is in its `README.md` |
| `maps/` | The saved maps |

- **Proposed** marks a suggestion that Einar has not confirmed.
- **Not in the tool yet** marks what is defined but can't be drawn in stage 0.
- Names in `code` are those in the map file. Lengths are in metres, X to the right, Z down, Y up.
- A name followed by a number, such as `steepest` (20°), is a limit in `limits.js`. The number here is a copy, and building the tool stops if the two differ.
- An ID such as SLOPE-1 is a rule in the [table of rules](#rules).

| Structure | In short | In the tool |
|---|---|---|
| [Ground](#ground) | The lowest land, which everything stands on | Yes |
| [Terrace](#terrace) | A raised area with walls | Yes |
| [Ramp](#ramp) | A way up along an edge, between two normals | Yes |
| [Slope](#slope) | A way up inside a drawn shape, across an edge | Yes |
| [Climb](#climb) | An area of a wall that can be climbed | Yes |
| [Bridge](#bridge) | A path through the air between two edges | Yes |
| [River](#river) | Running water along a line | Painted on only |
| [Beach](#beach) | Sand that goes down into the sea | Not yet |
| [Still water](#still-water) | Sea and lakes | Not yet |

## Rules

A rule is there to be checked. The ID stands first in every warning, so "CLIMB-1" at a climb leads here.

- **Checked:** *Before* is while drawing in stage 0. *After stage 2* is on the finished mesh; no such check exists yet. *Built in* means that the tool can't draw anything else.
- **Level:** an **error** is to stop the next stage, a **warning** is only shown, and a **note** is mentioned in quiet text. Nothing stops anything yet, since there is no next stage to go to.
- The levels of SLOPE-1, CLIMB-1 and BAKE-1 are settled. All other levels are **proposed**.
- An ID is never used again for something else, also when its rule is gone.

### Shapes and heights

| ID | Rule | Checked | Level |
|---|---|---|---|
| SHAPE-1 | An outline never crosses itself | Before | Error |
| SHAPE-2 | What is made from an outline never folds over itself: a bottom, a key layer, a ramp, or a bridge that turns too sharply | Before | Error |
| HEIGHT-1 | Step, jump and grab heights are strict: a ledge lower than `looks_low` (3 m) is one of them, give or take `strict_slack` (0.1 m) | Before, but only on sloping tops | Note |
| HEIGHT-2 | A terrace is one of `heights`, or whole layers above them, up to `highest` (80 m) | Built in | Error |
| HEIGHT-3 | **Proposed:** nothing is built between `grab_to` (2.25 m) and `looks_low` (3 m), because it looks grabbable but isn't | Not yet. HEIGHT-1 finds it on sloping tops | Warning |

### Ways up

| ID | Rule | Checked | Level |
|---|---|---|---|
| SLOPE-1 | What is walked on is at most `steepest` (20°) steep: tops, ramps, slopes and bridges | Before | Warning |
| SLOPE-2 | A slope crosses the edge of its terrace exactly twice | Before | Error |
| SLOPE-3 | A lies inside the terrace, and B outside it | Before | Error |
| SLOPE-4 | A slope joins two levels, never three | Before | Error |
| SLOPE-5 | A ramp or a slope has a drop to go down | Before | Warning |
| CLIMB-1 | **Proposed:** a climb has a way on and a way off: it reaches the foot and the ledge | Before | Warning |
| CLIMB-2 | A climb is two layers or more. They may vary, so the tool warns under `least_climb` (7 m) | Before | Warning |
| BRIDGE-1 | No terrace is in a bridge's way. Under an overhang it has `headroom` (3 m) free | Before | Error |
| BRIDGE-2 | Both ends of a bridge reach their ledges, and its middle reaches the flat top | Before | Error |
| BRIDGE-3 | A bridge is no wider than the free ledge at each end | Before | Warning |
| BRIDGE-4 | The two ends of a bridge are in different places | Before | Error |

### Water and sand

| ID | Rule | Checked | Level |
|---|---|---|---|
| RIVER-1 | A river never runs uphill | Before | Warning |
| BEACH-1 | Noise never takes a beach below sea level, except beyond the shoreline | Not yet, after stage 2 | Warning |

### The finished mesh

| ID | Rule | Checked | Level |
|---|---|---|---|
| BAKE-1 | The mesh has no holes | Not yet, after stage 2 | Error |
| BAKE-2 | Noise has not changed any step, jump or grab height | Not yet, after stage 2 | Error |
| BAKE-3 | Everything is one cohesive mesh, with no roots left inside | Not yet, after stage 2 | Error |
| BAKE-4 | There is no noise near water. How near is not decided | Not yet, after stage 2 | Warning |

## Basics

### Stages

| Stage | What it shows |
|---|---|
| 0 | The drawing: splines, flat colours and plain walls. The source of all the others |
| 1 | Playable in Godot: plain walls, coloured ledges, black foot lines |
| 2 | Land: rock walls, slopes, noise |
| 3 | The finished look: textures, turf, moving water, rubble, trees |

The importer that takes stage 0 into Godot is not made yet.

### Heights

A **layer** is the standard height, `layer` (4 m). A terrace is 0.5, 1, 2, 4 or 8 m high (`heights`), then goes up in whole layers (HEIGHT-2).

A **category** says how the dwarf gets past a ledge. It comes from the drop from the ledge to what is below it at that place.

| Category | Build at | Range | What the dwarf does | Ledge colour |
|---|---|---|---|---|
| Step | 0.5 m | to `step_to` (0.5 m) | Walks up | White |
| Jump | 1 m | to `jump_to` (1.25 m) | Jumps onto it | Green |
| Grab | 2 m | to `grab_to` (2.25 m) | Jumps and grabs the ledge | Yellow |
| Layer | 4 m | to `layer_to` (6.5 m) | Needs a way up, or two grabs | Orange |
| Cliff | 8 m and up | above that | Needs a Climb | Red |
| Out of bounds | any | set by hand | Never gets up | **Proposed:** dark grey. Not in the tool yet |

Two more colours are not heights: blue where a Climb meets an edge, violet where a Bridge does.

- Step, jump and grab heights are strict. Noise never changes them (HEIGHT-1, BAKE-2).
- Layers and cliffs may vary: a two-layer climb can be 7 to 9 m.
- Land steeper than SLOPE-1 allows is shown in red, but never forbidden.
- The game has its own copy of the ranges, in `map_heights.gd`. They are the same today, but a change in `limits.js` does not reach it yet.

### Splines and points

Every shape is a **spline**: a curve through points. It is closed round an area, or open for a river. Points on a wall use `x` for metres to the right along the wall, seen from outside, and `z` for height.

| Property | Meaning |
|---|---|
| `x`, `z` | Where the point is |
| `kind` | `smooth` bends by itself, `corner` is sharp, `free` has handles set by hand |
| `in`, `out` | The two handles of a `free` point, measured from the point |

Every structure except the Ground also has an `id`, which never changes, and a `name`.

## Ground

**The lowest land surface of a map, which everything else stands on.** Each map has one, and it covers the whole map.

| Property | Meaning |
|---|---|
| `width`, `depth` | Size, from `ground_smallest` (20 m) to `ground_largest` (2000 m) |

- It is level 0. All heights over the ground are measured from it.
- It is not a terrace: it has no ledge, wall or foot, and ends at the border of the map.
- It is grass by default. Sand is added on top near the sea.
- **Proposed:** in stage 2 it may rise and fall softly, but together with everything on it, so that strict heights stay exact.

## Terrace

**A raised area inside a closed spline, with walls from its top down to its foot.** Terraces stack: one stands on the Ground or on another terrace.

| Part | Definition |
|---|---|
| **Outline** | The closed spline round the top |
| **Top** | The surface to walk on. Level without keys. With keys it blends between their heights |
| **Key** | A point on the outline with a height of its own. The ledge passes through it |
| **Ledge** | The exposed part of the outline. Where something higher covers it, there is no ledge |
| **Wall** | The face from ledge to foot. Never climbable by itself: that takes a Climb |
| **Bottom** | The outline at the base of the wall. The same as the top until it is changed. Moved in, the walls overhang; moved out, they lean outwards |
| **Key layer** | An optional outline between top and bottom, with its own height. The wall bends smoothly through it: a waist, a belly or a flared foot |
| **Foot** | The line where the wall meets what is below it. Black |
| **Root** | The hidden part of the wall below the foot, at least 1.5 m, so that no gap can show. Stage 1 only: stage 0 draws none, and the stage 2 bake removes it |

| Property | Meaning |
|---|---|
| `points` | The outline, at least three points |
| `standsOn` | The terrace it stands on, or `null` for the Ground |
| `height` | Its height over what it stands on |
| `flat` | `true` keeps the top level on a sloping terrace |
| `bottom` | Metres the bottom is out from the top all round, below 0 is in. At most `wall_farthest` (40 m) |
| `layer.at` | Height of the key layer as a share of the wall from below, 0.15 to 0.85 |
| `layer.out` | Metres the key layer is out from the top, as for `bottom` |
| `key`, on a point | Its height over what the terrace stands on, 0 to `highest` (80 m), usually in steps of `key_step` (0.5 m) |
| `bottom`, `layer`, on a point | How far that point has been moved by hand besides, as X and Z |

- Rules: SHAPE-1, SHAPE-2, HEIGHT-1 to HEIGHT-3, SLOPE-1 for its top.
- The category belongs to each stretch of ledge, not to the terrace. A terrace can be 4 m above a meadow on one side and 8 m above a beach on the other, and gets both colours.
- Bottom and key layer never change the top, the ledge or any height.
- Terraces meet where their real walls touch. A belly that leans over a neighbour ends its ledge there. Under an overhang the lower terrace goes on.
- Beside ramps and slopes, walls come upright.
- A terrace that stands on a sloping top follows it, so that a 1 m jump stays 1 m all round, unless it is `flat`.
- Keys come at least two at a time, since one alone gives nothing to slope between.
- Tops of bluffs are slightly convex from stage 2.
- **Proposed:** keys only vary the height along ledges of 4 m or more, or where the ledge ends in a ramp or slope. The tool mentions it when a low ledge drifts from its strict height (HEIGHT-1).
- **Proposed:** out of bounds is a setting on the terrace, not a height, since some very tall walls are meant to be climbed. Not in the tool yet.

## Ramp

**A smooth way up along a terrace's edge, between two normals.** One normal is at the ledge and one at the foot. Each can be inside, cut into the terrace, or outside it.

| Part | Definition |
|---|---|
| **Normal** | A line straight out from the edge. Its length is the ramp's width there |
| **Upper end** | The normal where the ramp reaches the ledge. Inside to begin with |
| **Lower end** | The normal where the ramp reaches the foot. Outside to begin with |

| Property | Meaning |
|---|---|
| `terrace` | The terrace it belongs to |
| `ledge`, `foot` | The two ends |
| `x`, `z`, on an end | Its place on the edge |
| `out`, on an end | Its width, from `ramp_narrowest` (2 m) to `ramp_widest` (40 m). Above 0 outside, below 0 inside |

- It takes the shorter way round the terrace, and eases in and out at both ends.
- Rules: SHAPE-2, SLOPE-1, SLOPE-5.
- Use it for a way up that follows a cliff.

## Slope

**A closed spline drawn across a terrace's edge, filled with a smooth surface between two levels.**

| Part | Definition |
|---|---|
| **A** | The stretch of the outline, inside the terrace, where the slope is level with its top |
| **B** | The stretch outside, where it is level with the land below |
| **Sides** | The two stretches between A and B, where it falls from the one to the other |
| **Marks** | The four places where A and B begin and end |

| Property | Meaning |
|---|---|
| `terrace` | The terrace it cuts into. The tool picks it: the one whose edge the shape crosses |
| `points` | The outline, at least three points |
| `marks` | A begins, A ends, B begins, B ends. Each is a point's number plus the share of the way to the next |

- Rules: SHAPE-1, SLOPE-1 to SLOPE-5.
- What is inside the shape is cut out of the terrace.
- Climbs can't be put on the walls it cuts.
- Use it for a wide or free-form way up. Ramps and slopes complement each other.

## Climb

**An area on a terrace's wall that can be climbed, inside a closed spline drawn on the wall.** It is a structure of its own, attached to the terrace.

| Part | Definition |
|---|---|
| **Outline** | The closed spline on the wall. Pitons can go anywhere inside it |
| **Climb ledge** | The stretch where the outline reaches the ledge. The way off. Blue |
| **Climb base** | The stretch where the outline reaches the foot. The way on. Blue |

| Property | Meaning |
|---|---|
| `terrace` | The terrace whose wall it is on |
| `at` | Its place on the edge, `x` and `z` |
| `points` | The outline: `x` along the wall from `at`, `z` up from the foot there |

- Rules: SHAPE-1, CLIMB-1, CLIMB-2.
- The outline may stick out over the ledge and the foot. Only what is on the wall counts.
- It lies on the wall as it leans, and moves with the terrace.
- **Proposed:** the top behind the climb ledge is flat and clear, so that he can stand up.
- **Proposed:** the rock is calmer inside the area and just around it in stage 2.
- **Proposed:** one wall per climb. A route over several terraces is several climbs, with a rest on each ledge.

## Bridge

**A solid path through the air between the edges of two different terraces.** It grows out of both walls and leaves both edges straight out.

| Part | Definition |
|---|---|
| **Path** | The curve between the two edges, made from their normals |
| **End** | An area on each wall, drawn as a closed spline, that the bridge grows out of |
| **Top** | The surface to walk on. It is as wide as the end's area is at the ledge, and what is drawn over the ledge is cut off |
| **Middle** | An optional cut through the bridge between the ends. The ends thin out towards it along a curve |
| **Arc** | How much the middle is raised or lowered |

| Property | Meaning |
|---|---|
| `ends` | Two, each with its `terrace`, its place `x`, `z` on the edge, and `points` |
| `points`, on an end | The area: `x` along the wall, `z` over the ledge, so below 0 is under it |
| `middle.points` | The middle's shape, drawn in the same way |
| `middle.place` | Where on the path the middle is, 0.15 to 0.85 |
| `middle.taper` | How fast the ends thin out, 1.5 to 8 |
| `arc` | Metres up in the middle, below 0 is down. At most `wall_farthest` (40 m) |
| `flat` | `true` makes it straight from ledge to ledge |

- Its height carries on the slope of the ground at both ledges, never steeper than SLOPE-1 allows, unless it is `flat`.
- Rules: SHAPE-1, SHAPE-2, SLOPE-1, BRIDGE-1 to BRIDGE-4. The tool only builds a new bridge if SLOPE-1 is all it breaks.
- Lower terraces under it are fine.

## River

**Running water along an open spline, from where it comes to where it goes.**

| Part | Definition |
|---|---|
| **Course** | The open spline, with a width |
| **Fall** | Where the course crosses a ledge and the water drops |
| **Bed** | The channel cut into the land along the course, with a depth. Not in the tool yet |
| **Bank** | The side of the bed, from the water up to the land. Not in the tool yet |

| Property | Meaning |
|---|---|
| `points` | The course, at least two points, in the direction the water runs |
| `width` | From `river_narrowest` (1 m) to `river_widest` (30 m) |

- In stage 0 it is painted on whatever lies under it, and changes no shapes.
- Rules: RIVER-1, BAKE-4. The tool marks where it would run uphill.
- It keeps a margin to cliffs that it runs beside.
- The bed sinks equally above and below a ledge, so that strict heights stay exact.
- **Proposed:** it crosses ledges about straight on.
- **Proposed:** a ledge under a fall is a type of its own, a waterfall ledge, that can't be grabbed or climbed.

## Beach

**An area of sand laid on the Ground, inside a closed spline, that takes the land down into the sea.** Not in the tool yet, and the definition is **proposed**.

| Part | Definition |
|---|---|
| **Outline** | The closed spline round all the sand, also the part under water |
| **Inner edge** | The landward part of the outline, where sand meets grass. No height difference, so no ledge |
| **Shoreline** | The line where the sand passes through the water level |
| **Bed** | The sand beyond the shoreline, down to the sea floor |

- It is flat in stage 1, and slopes into the sea from stage 2.
- Rules: BEACH-1.
- **Proposed:** it always falls towards the sea, within SLOPE-1. Act 1's beach drops 4.3 m over about 25 m beyond the shoreline, roughly 10°.
- **Proposed:** a terrace may stand on it. Its foot then meets sand instead of grass.

## Still water

**The sea or a lake: a level surface that is seen but not stood on.** Not in the tool yet, and the definition is **proposed**.

| Part | Definition |
|---|---|
| **Outline** | The closed spline round the water. It runs in under the land, so that no gap can show |
| **Level** | One height for the whole surface. Act 1's is 0.2 m below the Ground |
| **Shoreline** | Where the level meets land. It follows from the shape of the land and is never drawn by hand |
| **Bed** | The land under the surface |

## Stage 2 bake

The goal is that the bake welds all structures into one cohesive mesh:

1. Shape the rock.
2. Weld walls to the surface below, along the foot.
3. Remove the roots.
4. Even out the thin triangles along the foot.
5. Check the mesh: BAKE-1 to BAKE-4.

- **Proposed:** the bake goes one way. The drawing is the source, and the baked mesh is never edited.
- **Proposed:** ledges, climbs, water and out of bounds are still known after the bake, because climbing depends on them.
- **Proposed:** the mesh is split into chunks whose borders match exactly, so that the game can skip what is out of view.
- **Proposed:** caves and bridges stay separate meshes at first, and are joined at their openings later.

## Open questions

1. May a climb end in the middle of a wall, for example at a cave opening? Suggestion: yes, with the opening as the way off. The tool allows it with a warning.
2. What happens when the dwarf walks into deep water? Today nothing stops him. Suggestion: he can wade to his waist, and deeper water is out of bounds.
3. Should sea level be the same in every map? Suggestion: yes, 0.2 m below the Ground, as in act 1.

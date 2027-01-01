# History

Newest first. `- date · who · what changed`, one line for a normal change. Big decisions get a few more lines: why, and what was rejected. What holds today is in the topic files, not here.

Entries up to 1 January 2027 were summarised by Claude from 85 older notes and from Git. "GPT?" means the change came through Git while GPT was working on the project, and nobody noted who made it. Dates are Swedish time.

## 2027

- 01-01 · Claude · **One set of notes for every agent.** AGENTS.md, NOW.md, HISTORY.md and `notes/` replace 85 notes that only Claude could read. Why: several act 1 notes each called themselves the newest, and every thread paid to sort that out.

## December 2026

### 31 December

- GPT? · Combat in act 1: medium spider rewritten with flanking, nips, a heavy blow and stagger; tiny spider added; weapons cycle on Q, the boy moves to C, letting go to Z. Committed 1 January.
- GPT? · Git now covers all of `themountain/`, with the game in `game/` and the terrain beside it. Act 1 stage 2 as a baked map with the spider cave inside the bluff, coast showroom, combat tester, rusty shortsword, axe and mace, crag spider, tuning on U and Y.
- Claude · **Terrain master files** (`terrain/`). Einar wanted one file with definitions and rules, where rules give visible warnings before or after each stage. Rules have IDs, numbers live in `limits.js`, and the tool won't build if text and numbers differ.
- Claude · Drawing tool: terraces got a bottom outline and a key layer for leaning walls, bridges got arcs, and collisions follow the leaning walls.
- Claude · Drawing tool, the night before: river, ramps, climbs on an unrolled wall, slopes as a closed spline over two levels, bridges with an area on each wall and a middle, simple mode, height keys.
- Claude · **Stage 0 is a web tool outside Godot.** Einar asked why it couldn't be, and preferred Three.js if that was the better environment. The drawing is the source, and later stages are made from it. Rejected: drawing in the Godot editor (Claude's first advice), Blender, live editing in the game for now.
- Claude · Terrain terms defined: terrace, ledge, foot, root, key, climb.

### 29 December

- Einar · First version pushed to GitHub, so that GPT can take over for a while. The project folder is renamed `themountain`.
- Claude · **60 health instead of 5, and two kinds of hits.** Einar: "5 hp is ridiculous", and small bites "shouldn't really be dodged". Everything that hurts or heals was multiplied by 12. Light hits flash, heavy ones wind up and throw him.
- Claude · Act 1, second list of 13 notes: long curves in cliffs, hanging goblin bridge, higher bluff, beach prepared for stage 2. The first list of 14 the same day: height targets, mended outlines, mountain further north.
- Claude · Act 1 rebuilt twice from 2D sketches (v4, then v5): quarry up 16 m and turned, one cable with a pylon, ramps sewn to the ground, the natural bridge tool, waterfalls across ledges. The old ramps lay loose on the ground and their cascade didn't follow the walls.
- Claude · Quarry's land placed in act 1 with a wide entrance. Einar found the old one "just a narrow corridor".
- Claude · Food, saturation, boars, apple trees, cooking, item list. **This reversed Einar's "no RPG survival elements such as food" from 26 December**, without starvation.
- Claude · Info box with notes (F9) and enemy menu (F10).
- Claude · Caves in stage 2: uneven tunnels and rooms, rock cliffs as ledges, new floor rules, 1.5 m triangles everywhere. Torches with shadows on their own map.
- Claude · **The quarry puzzle took shape in one night**, over five versions: a large one ("massive, way to big"), a round one ("pure cylinder is not good"), a cut one from a 2D plan ("looks very good"), then a base with the water wheel, then finished looks with a stone snake and a hidden chamber. The dart plant became a fire snake. The cog was replaced by the whole water wheel.
- Claude · Start menu: title "The Mountain", flames, faster camera, a line under the title. Four rounds.

### 28 December

- Claude · Mountain gate as the start menu, with the menu theme. The theme took several tries: recorded choir too noisy, resynthesised voices too digital, a sung melody rejected. Kept: real voices on single chords, with horn for the tune Einar wrote.
- Claude · **Cave engine: tunnels from curves, rooms in three parts.** The first spider cave was "basically a cleft with a roof". Then the great hall, one hall circling the blade. Einar: design from sketches, don't copy them.
- Claude · Act 1 and the spider cave planned in 2D before building, on Einar's wish, to save tokens.
- Einar · The fill yard and the map "basin in layers" deleted. Copies are in `deleted-maps/`. The tools stay.
- Einar · Idea: the spider fight moves from the sawmill into a cave, since the sawmill was hard to build and pinning spiders to walls is fun.
- Claude · Jagged cliff edges, ragged river banks, trees and greenery. Top view pictures of maps.

### 27 December

- Claude · **Maps are built in layers, "the cake approach".** Einar found act one a good prototype but its land "frail and thrown together", and wanted general tools. Flat platforms first, land later. The same day: standard heights, ramps along edges, slopes, seams without overlap, rock walls with overhangs, rivers, sunken climbs, textures. The drawn platforms stay the source.
- Claude · **Spiders redone from first principles** in the duel, over four rounds: hatchlings, medium, soldier and silk, small eggs, Grudge meter, charged swing, rebar bolts that pin. Rejected on the way: a 12 s lockout on the execution, purple and red spiders, strings on the eggs, explosive gore from an axe, a whip sound that was too high. The axe stopped missing when the marker and the blow began to ask the same function.
- Claude · Act one remade from the showroom's pieces, with egg sawmill, gorge, roll and execution, and the old ski lift he drives himself.
- Einar · **Rule: no directional light, ever.** It kept coming back in test maps.
- Claude · Large cliffs tried in the showroom. Lessons: fine dents look like foil, glued-on stones don't change the shape, and too much carving ruins a good bold base. The choice between bold base, boulders and a mix was never made, and the layered maps took over.
- Claude · Saw machine, two rounds ("works for now"; the logs are enormous). Giant tree to fell. Small winch instead of a crane that was "a bit large and overengineered".
- Claude · Gorge instead of the wall climb. Later replaced by the quarry.

### 26 December

- Claude · **Only marked walls can be climbed, and ledges can be grabbed.** Climbing doesn't belong in combat. Jump raised to about 1.3 m.
- Claude · Climbing redone: E on and off, Shift to point, ropes that lie on the rock, pendulum hammering.
- Claude · First playable act 1 in the basin. Einar: "has potential", but cramped, cluttered and sleepy. It led to the high basin, with more height and a second act 1 on it.
- Claude · Sawmill as a nest cluster, then eased. Einar: "bashing nests is not fun", which led to the egg hunt and the duel. Wall climb with baskets: "simply boring now".
- Einar · **The lift is central.** You reach act 2 on foot, repair the lift there and then haul things up. This replaced repairing lift 1 to reach act 2.
- Einar · The boy is part of the puzzles and can't be summoned. Weight classes for physical things.
- Claude · Showroom with the real tileset, after a miniature of act 1 that "looks great" but wasn't what Einar wanted. New dwarf body with knees, bald, helmet on B. Menus polished. Browser tool for sketching maps in tiers.

### 25 December

- Claude · **Guns fire on a click, without aiming.** Einar: "more action!" This replaced holding the right button, which had replaced target lock.
- Claude · Four spider sizes, pieces and green blood, auto aim within 60 degrees. Pump shotgun. Dwarf and boy as figures, first climbing animations, pack with rendered icons, lantern, goats and boulders with bait, ledge and cave music.
- Claude · Cloud harbour: a surprise map that Einar asked for. No verdict.
- Claude · Renders of the Watcher, six versions by the next day.
- Einar · The boy sits where he is put, and stays.
- Einar · It isn't a funny game but a beautiful one, carried by places and atmosphere.

### 24 December

- Claude · **Painted light with hard pixels** chosen out of several styles ("very pretty, huge difference"). Rejected: directional light ("toys under a lamp"), filters that crunch the picture, N64 haze.
- Claude · Combat arena, axe, ammo, spiders with temper, start menu. Quarry for hauling and mining, ravine with the cargo lift, shore as a small model to rotate. First build shared with a friend.
- Einar · An idea is not a request to build. Said after a map was built unasked.
- Einar · Story: a clan silent for 46 years, the son in a mead barrel. The pitch's ending is dropped.

### 23 December

- Claude · Project started in Godot 4.8: a broken ledge on a mountainside with a pill to move. Godot chosen because Einar likes open source, and segments remove the need for one huge world. Ropes with nails, zipline and the first two guns the same day.

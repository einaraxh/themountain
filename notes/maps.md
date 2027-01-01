# Maps

How land is defined: `terrain/TERRAIN.md`. How each map and tool is changed: `game/README.md`. Cards: `PLACES` in `game/scripts/menu.gd`.

## Method (Einar)

- **The cake:** stack flat layers first. Only when the shape feels right, go on to the next stage. 0 is the drawing, 1 flat and playable, 2 land with rock shapes, 3 textures, turf, water, trees.
- Ramps follow the rock, wide and reachable from an easy angle, never sticking out like a board.
- Surfaces he walks across share a seam point for point. Where a wall stands in the ground they clip, with a good margin.
- Waterfalls are close to perpendicular to ledges. Rivers never run uphill, keep a margin to cliffs, and no noise comes near water.
- Steepness is capped: descend slower or add a ledge. Areas that aren't playable don't need layers and can be one object.
- A bridge either joins both cliffs gracefully or goes into them with a good margin.
- Grass is the default ground, sand is laid on top near the sea, and the beach slopes into it from stage 2.
- Plan large layouts as a 2D drawing first.

## Maps in use

| Card | Scene | What it is |
|---|---|---|
| Act one: the high basin | `high_act` | What the title screen starts |
| Act one | `act_one` | The act remade from the showroom's pieces, playable. Einar: "a good prototype", but the terrain feels "frail and thrown together" |
| Act 1 stage 1 | `act_1_stage_1` | The layered act 1. Source: `maps/act_1.tscn`. Was "Act 1 cake" |
| Act 1 stage 2 | `act_1_stage_2` | The same as land, baked, with the spider cave in the bluff |
| Coast showroom | `coast_showroom` | Flat and stage 2 side by side, for the map tools |
| Terrain showroom | `terrain_showroom` | One bluff at stages 1, 2 and 3 |
| The showroom | `showroom` | The tileset in its final look |
| Spider cave, stage 2 | `spider_hall` | The great hall |
| The quarry | `quarry_cut` | The whole quarry puzzle, finished looks |
| The sawmill, The saw machine, The giant tree | `mill`, `saw_yard`, `giant_tree` | Egg hunt; working machine; felling |
| The duel, Combat tester | `duel`, `combat_tester` | Combat |
| Torches, Cave engine test | `torch_cave`, `cave_test` | Caves and light |
| The gorge, The pulley, The spider cave, The quarry hook | | Replaced or test only |

Under Legacy: basin, wall, sawmill fight, mountain, mine, arena, old quarry, ravine, shore, cloud harbour.

## Act 1, layout (stage 1)

- X right, Z down, sea at +Z. About 480 x 310 m. Beach 0, meadow 4, upper meadow 8, lift bluff 12, bluff about 32 rising to 46 at the sea.
- Sawmill at the river, spider cave beside it in the bluff, with the river between. Lift 1 on the lift bluff in the west, joined to the mountain. Lift 2 on a shelf at 60 southeast of the quarry. One cable over a large pylon, bent on purpose so the ride has character.
- Quarry in the east, turned 25 degrees: floor 16, ledges 28 and 36, rim 52.
- Goblin door sunk into the mountain behind a cleft, with a natural bridge over the way in.
- The area west and north of the river, on the bluff, is out of bounds for now. A hidden, unstable wall shows on the left of the beach.
- Lifts, wheel, crane and cable in this map are shapes that do nothing.

## Caves

- Tunnels are curves with a size at each point; rooms have three parts: roof, a tall middle with upright walls where he climbs and jumps, and a floor or a pit. Joints are smooth. Say room or chamber, not "stomach".
- A tunnel's floor ends before its funnel widens, and the room's floor or ledge takes over and is sewn to it.
- Wide tunnels, or the camera gets annoying. Not rectangular. Ledges are rock cliffs that go into the walls.
- Spider cave: one hall round a blade rock with light from above. In past the exit he can't reach yet, over loose rocks, up to a window, down to the blade. Taking it starts the fight, and the escape tunnel leads back to the start. No loading between cave and bluff. Jumps, slabs and the collapse are still placeholders.

## The quarry puzzle

- Goal: bring the lost water wheel up. The pit is flooded, with a blue and a red water wheel and a funnel between them, turned by shooting it.
- The crane needs blue power. Gnorp is thrown into its cabin, and the dwarf hangs in the hook. W and S move it, A and D sway, hold the mouse to go down, E picks and drops.
- The red cargo lift starts higher up, so the crane must load it. Red power takes it up at once.
- The fire snake stops him from leaving the bottom. Dropping the load on it knocks it out for a while. The boulder shoves it into its hole for good: climb the wall to it and plant dynamite while hanging there.
- A hidden chamber at the bottom is opened with the crane. Gutters lead the coloured water away.
- **Unconfirmed:** all numbers, beard balm in the chamber, the story told on its walls.

## Saw machine and giant tree

- Logs come down a stream, a crane takes them, and saw and lathe are worked with the mouse. Push too hard and it stalls. Gnorp runs it from a booth. Einar: "works for now", but the logs are enormous.
- Felling: choose the direction, cut a notch with the mouse, then from behind. Its logs don't go into the saw machine yet.

## Torches

Placed on walls or floor with a click, taken back with E, and they burn forever. Up to 24 lights with shadows, only in caves with the `torch_rock` material. Other maps have room for one moving light.

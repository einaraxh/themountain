# Movement, climbing and the body

How to change each thing: search `game/README.md`.

## General rule

"Movement should feel effortless where it's allowed." Nothing happens automatically except the rope catching a fall.

## Heights

| Kind | Build at | Range |
|---|---|---|
| Step | 0.5 m | to 0.5 |
| Jump | 1 m | to 1.25 |
| Grab | 2 m | to 2.25 |
| Layer, needs a way up | 4 m | to 6.5 |
| Cliff, needs a climb | 8 m and up | above that |

- Step, jump and grab are strict and never shift, not even from noise. Layers and climbs may vary.
- Avoid 2.25 to 3 m: it looks grabbable but isn't. Avoid short climbs; a climb is at least two layers.
- Numbers: `terrain/limits.js`, and a second copy for the game in `game/map_tools/map_heights.gd`.
- Walking up 0.5 m is `Step Height` on Player, off in older maps. Steps of 0.1 to 0.3 m then stop him: make slopes.
- Older maps have obstacles of 1.2 to 1.8 m. They work as grabs.
- Grabbing works on level tops of anything solid that stays still, not on a rope and not with cargo.

## Climbing

- Only bodies in the group `climbable` can be climbed. Climbing doesn't belong in combat areas.
- E gets on and off. Hold Shift to lock the view and point with the mouse, one click places a piton, and then he hammers.
- A line runs between two anchors: a plate on a wall, or a clamp on a ledge's edge. In harness he can't climb over an edge, so the way out is an exit placed there.
- Pitons need a locked harness. A piton from one in the middle splits the line. Pointing near an existing piton or anchor joins the lines. 30 m of rope from the nearest anchor.
- Act 1's first gear is weaker: rope 17 m, 4.9 m between pitons, 2.2 m over the last one.
- Hammering: the pendulum is used for now. The other kinds stay, on K.
- Loose rock: no warnings in text, sound or shaking. Only dust, debris and shifting stones.
- Shape of climbable edges: rounded with a radius of 0.5 m or more, in steps of at most 30 degrees.
- Overhangs on climbable walls are fine if they aren't aggressive. Aggressive ones are for large mountain cliffs.
- Players see "piton"; the code says nail.
- **Unconfirmed:** 60 s before loose rock falls, unlimited anchors.

## Zipline

Always downhill. The start is placed by pointing, then the boy is thrown to a lower, unobstructed place and builds the other end. He stays there until picked up. It is a job of the hammer. **Unconfirmed:** at most 45 m.

## The boy and loads

- C held lifts the boy. Letting go puts him down, or throws him into a marked target (apple tree, crane cabin).
- One place on the back: boy or cargo. Heavy things are carried one at a time and block jumping and climbing.
- The small winch (`pulley_rig.gd`) is set on an edge and hauls the cog up by itself. A larger crane is saved for later in the game.

## Goats

Locked to boulders on the wall, and leap between them, through him if he is in the way. A hit knocks him loose from the harness. The boy throws bait to keep them busy. Not in act 1 this early. Left out: chewing rope, goats on ledges.

## Keys that have changed

Since 31 December: Q cycles weapons, C is the boy, Z lets go, X takes down a piton or line. Ctrl rolls, F executes, B is the helmet, I the pack, V god mode, F6 free climbing. F7 item list, F9 info box and notes, F10 spawn enemy, U tunes combat, Y tunes the weapon. F8 is left alone, since it stops the game in the editor. The full list is `KEYS` in `game/scripts/guide_page.gd`.

## Animation

- Done: walking, running, jumping, the climbing set of round 1 (climbing, hanging, gliding, hammering on the wall), swings, being hit.
- Left on the approved list. Round 2: latching on, leaping on the wall, pulling up, swinging down from an anchor. Round 3: caught by the rope, clinging when rock goes, hanging from a zipline.
- He hammers with a simple overhead smash, right under the piton. The ring of the minigame sits beside him.
- The dodge roll has no animation: the dwarf just rotates.
- The shotguns are carried across the stomach like a farmer's, and reloading is snappy and exaggerated.

# Look and sound

## Graphics rules (Einar)

**Light**
- No directional light, ever. Light is painted: soft from the whole sky, nooks darker. Ambient 1.25 in maps without textures. The test that checks it, `no_sun.gd`, isn't in this repository (see [technical.md](technical.md)).
- No bloom. No strong, smooth or angle-dependent light on figures.
- Thirteen old maps still have a sun node (arena, basin, harbour, high_act, high_basin, mountain, quarry and others). Leave them until Einar says.

**Surfaces**
- Default style: painted light with hard pixels, the same size everywhere (7 cm). Simple models, low-resolution textures, high screen resolution. Other styles are in Settings and on F4.
- No stray pixels. Low contrast on rock and water.
- Large walls never get a random shade or dent on every triangle: that looks like "aluminum foil". Small walls may have facets with slightly different shades.
- No overlapping faces that flicker. From above, every spot shows exactly one surface.
- Triangles aim for one size across the game, 1.5 m.

**Land**
- Shape first, polish last. Work in steps of resolution: one bold structure, then rough changes, then detail. Too much carving undermines the bold shape.
- Climbable walls: lighter rock, sunk in, with a rough, jagged outline. Nothing sticks out over them. No sharp corners. Clan buildings can't be climbed.
- Turf follows the rock. Greenery is real 3D, not flat "wallpaper".
- Paint respects ledges and ramps. Long and high cliffs have curves, and ledges are jagged where that is allowed.
- The showroom has the art locked down. "A+": the wheel pillar's stone. "Very good": the wood floor. Leave both alone.

**Unconfirmed:** red marks what can be used and amber means fire. Clan stones are few, huge and leaning; workers build in squared timber and iron; goblins in crooked poles and hides.

## Figures

- **Dwarf:** basically no neck, bushy brows, round nose, beard, very short legs, knees and a waist. Bald by default, helmet on B. Don't widen the shoulders. Torso, boy and gun move as one piece and only arms and legs bend, or he looks rubbery. Never scale an arm to reach something.
- **Boy:** neutral deadpan, no mouth, stocky and flat front to back, limbs relaxed at his sides. Covers his ears when a gun fires.
- **The Watcher** (renders only, not in the game): a person's limbs in twisted proportions, wide hands, black pearly eyes, a flat underbite that splits the face. Painted flat fur with short jagged tufts. Legs out like the arms, so it looks alien and horribly quick. Rejected: oval face with white eyes (Rick Sanchez), thick fur wedges, an angry brow (an ape). Sixth version awaits Einar's opinion.
- **Snake in the quarry:** elemental, inorganic, segments that bend together. Not a worm.

## Menus

- Title "The Mountain", red and orange against a cold backdrop, with the mountain gate behind. The camera comes down from the sky once per start.
- Short key cards instead of text on the screen. Hints in the world, one at a time.
- Use `scripts/ui.gd` for anything new. **Unconfirmed:** dark slate, brass edges, bone-white letters.
- Item icons are rendered from the item's own model with a black outline.
- The opening cards and the project's name still say "Dwarf & Son". Don't change `config/name`: saves and settings lie in a folder named after it.

## Sound and music

- Music is modal, atmospheric, sporadic and loopable. Music and surroundings are separate files. Recorded wind, not synthesised. Einar loves harp.
- Liked: the ledge music and wind ("this is great"), and the menu theme ("very good").
- The choir only holds single chords. It never sings a line.
- Act 1: energy, "let's explore" rather than "let's retire". "It should feel like the landscape itself plays the tune", with the mood of Diablo 2's act 1. Rejected: slow and solarium-like, fast and tavern-like.
- Spider cave: stereotypical tense horror with muted plucks and high strings. Two samples await a verdict.
- No sound warnings for loose rock, so no drums in the climbing music.
- Axe sounds: a snappy whip, but not too high. Gun sounds come from `einar input/`.
- Credits are in `game/sounds/CREDITS.md`. The menu choir (VocalSet, CC BY 4.0) **must** be credited when the game is shared. Sources for `high_basin.ogg`, `pump_shot.wav` and `pump_rack.wav` were missing there on 29 December.
- Scores and scripts are in the Claude project's shared files, under `music/`.

# The Mountain: read this first

A game about a dwarf father, Gralump, who climbs a mountain with his small son on his back. Godot 4.8 (standard, GDScript). These rules are for every agent: Claude, GPT Codex and others.

## Workflow

**Start:** read this file and [NOW.md](NOW.md). Then read only the topic file the task needs. Don't read HISTORY.md unless you need to know why something is the way it is.

**Finish:** do this in the same change as the work.
1. Correct the topic file if something it says is no longer true. Replace the old text, don't add a second version under it.
2. Update NOW.md: what is in progress, what waits for Einar's verdict, what is next. Remove what is done.
3. Add to the top of HISTORY.md: `- date · who · what changed`. One line for a normal change. For a big decision, 3 to 5 lines with why, and what was rejected.

Changes to terrain definitions, rules or limits also get a line in `terrain/CHANGELOG.md`.

## Where things are

| File | Read it for |
|---|---|
| [NOW.md](NOW.md) | Current state. Every session |
| [notes/design.md](notes/design.md) | What kind of game it is, acts, the boy, story, open ideas |
| [notes/look-and-sound.md](notes/look-and-sound.md) | Graphics rules, menus, figures, music |
| [notes/movement.md](notes/movement.md) | Jumping, climbing, ziplines, the dwarf's body, keys |
| [notes/combat.md](notes/combat.md) | Attacks, spiders, weapons, health, food |
| [notes/maps.md](notes/maps.md) | Every map, the layout of act 1, caves, the quarry |
| [notes/technical.md](notes/technical.md) | Copying files, tests, Godot traps, exporting |
| [terrain/TERRAIN.md](terrain/TERRAIN.md) | Terrain structures and rules. The master file for land |
| [terrain/stage0/README.md](terrain/stage0/README.md) | The terrain drawing tool |
| [game/README.md](game/README.md) | How to change each part of the game. 70 KB: search it for the heading you need |
| [HISTORY.md](HISTORY.md) | What happened and why |

`game/` is the Godot project. `archive/`, `deleted-maps/`, `docs/` and `einar input/` are not in Git. The archive holds packed backups: never read it for context.

## Einar's rules

1. **Don't build unless told.** An idea, a question or "maybe we could" is not a go. Give feedback and wait for a clear yes. A yes covers what was asked and nothing more.
2. **No directional light, ever,** in any map, test maps included.
3. Early, rough versions that Einar can try beat polished ones. Einar judges feel. No polish on rough shapes.
4. Keep token use low: read little, test briefly, draw in 2D before building large things in 3D.
5. Answer in the language Einar writes in, English or Swedish. Explain Git and graphics terms plainly. Be honest when Einar may be wrong.
6. Read the current file before editing. Einar or another agent may have changed it.
7. Never delete maps, map notes (`game/map_notes/`) or Einar's files without asking. To retire a map, change its group in `game/scripts/menu.gd`.
8. Build solid, general tools rather than one-off fixes, and chase bugs in them even when they don't show in play.
9. When working from Einar's sketches, design from them. Don't trace them.

In the notes, **Unconfirmed** marks choices an agent made that Einar has not commented on. They can be changed freely. Everything else is Einar's word or how the game works today.

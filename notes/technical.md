# Technical

## Folders and tools

- Git: the whole `themountain/` folder is the repository, github.com/einaraxh/themountain, branch main. Einar is new to Git, so explain commands plainly. Commit or push only when Einar asks.
- Einar runs CachyOS Linux and may have the project open in Godot. Ask for it to be closed without saving before changing open scenes.
- The error log is in `~/.local/share/godot/app_userdata/Dwarf & Son - Ledge Prototype/logs/godot.log`. If the game "froze", it is usually a script error that paused it.
- Most test bots are not in this repository. They are in the Claude project's shared files, under `dwarf-prototype/test-tools/` and beside each feature. Older ones expect older health and keys.

## Godot traps

- **New scripts with a `class_name`** don't exist for the game until the editor has scanned the folder. Then maps fail to build and he falls into a void. Restart the editor, or use `preload` without `class_name`.
- Maps are edited as scenes. The scripts that once laid them out overwrite later edits, so don't run them again.
- After changing act 1's stage 2, bake it again: `godot --headless -s map_tools/bake_act_1_stage_2.gd`. Act one is baked with `bake_act_one.gd`, which isn't in this repository (see Folders and tools).
- Godot's triangulation leaves out or overlaps triangles on perfect grids. Use `scripts/triangles.gd` or `map_fill.gd`.
- Packed arrays are shared by reference: make a new one instead of `clear()`.
- Ray tests only see back faces with `backface_collision` on. Don't turn it on for floors, or he gets stuck on edges.
- `AnimatableBody3D` with sync to physics loses its own rotation, and its position reads back a tick late.
- `look.gd` swaps StandardMaterial3D for a shader, so never type a part's material as StandardMaterial3D. The meta `no_look` keeps a part out.
- Loose cargo has its own physics layer (16), or barrels launch the dwarf. Invisible slopes on stairs use layer value 8.
- Ledge grabbing needs a StaticBody3D. CSG bodies don't count.
- Leaves within 4.6 m of the camera are left out (`clear_near` in `shaders/tile.gdshader`), or he is lost inside trees.
- `Side` is a built-in name: an enum called that doesn't compile across scripts.

## Testing

- Bots can check routes, holes and rules, never feel, camera or fun. Hand over early.
- Frame rate on Einar's graphics card is only known for the terrain showroom with trees, which runs fine. Optimising comes when act 1 is done.
- Rendering pictures in the cloud needs Vulkan (`mesa-vulkan-drivers`), or the colours are wrong. Give parallel tests their own `XDG_DATA_HOME`.

## Notes for Claude in the cloud

- Files in `/mnt/project-files` can read back old for about ten seconds after writing. Wait, then compare checksums on Einar's computer.
- Copying takes at most 25 MB a file through the shared folder. Deleting isn't allowed on the computer without asking: unpack elsewhere and write over.
- Keep Einar's `export_presets.cfg`, `.uid`, `.import` and `map_notes/`.

## Sharing the game

Einar's friend uses Linux. Export with the preset "Linux" and zip with a short readme, keeping the executable bit. Credit the menu choir.

# Outpost (TF2 map)

This folder lives at `Team Fortress 2/tf/custom/outpost`. TF2 and Hammer load
everything here as if it were in `tf/`.

| Folder | What it is |
|---|---|
| `maps/` | compiled BSPs (not in git), particle manifest |
| `materials/` `models/` `sound/` `particles/` `scripts/` | game content the map uses |
| `scripts/vscripts/outpost/` | dialogue system, boat/ferry, main scripts |
| `src/mapsrc/` | VMFs (`outpost.vmf` is the live one) |
| `src/blender/` | Blender files and texture sources |
| `src/modelsrc/` `src/materialsrc/` | QC/SMD and TGA sources for compiling |

Third-party content (props_forest, props_woods, props_farmageddon, vj/vn models,
dev textures, cold_breath) is **copied** here so the repo is self-contained.

## New machine setup
1. Install TF2, Git for Windows, Hammer++ (if used), Blender.
2. `git lfs install`
3. `cd "<Steam>/steamapps/common/Team Fortress 2/tf/custom"` then `git clone <repo-url> outpost`
4. In Hammer / CompilePal, set the BSP output folder to `tf/custom/outpost/maps`.

## Daily workflow
- Sit down: `git pull`
- Get up: `git add -A && git commit -m "..." && git push`
- Only work on one machine at a time. VMFs and .blend files can't be merged.

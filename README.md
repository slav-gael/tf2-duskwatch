# Duskwatch (TF2 map)

This folder lives at `Team Fortress 2/tf/custom/duskwatch`.

| Folder | Contents |
|---|---|
| `maps/` | compiled BSPs, particle manifest |
| `materials/` `models/` `sound/` `particles/` `scripts/` | game content the map uses |
| `scripts/vscripts/duskwatch/` | dialogue system, ferry, main scripts |
| `src/mapsrc/` | VMFs (`outpost.vmf` is the live one) |
| `src/blender/` | Blender files and texture sources |
| `src/modelsrc/` `src/materialsrc/` | QC/SMD and TGA sources for compiling |

Third-party content (props_forest, props_woods, props_farmageddon, vj/vn models,
dev textures, cold_breath) is **copied** here for development purposes.

## New machine setup
1. Install TF2, Git for Windows, Hammer++ (if used), Blender.
2. `git lfs install`
3. `cd "<Steam>/steamapps/common/Team Fortress 2/tf/custom"` then `git clone <repo-url> duskwatch`
4. In Hammer / CompilePal, set the BSP output folder to `tf/custom/duskwatch/maps`.

## Daily workflow
- Sit down: `git pull`
- Get up: `git add -A && git commit -m "..." && git push`
- Only work on one machine at a time. VMFs and .blend files can't be merged.

## Credits
Proper credits will be implemented around release

- pine trees 
  https://tf2maps.net/threads/scotts-pine-tree-pack.48464/
- fir trees
  https://tf2maps.net/downloads/douglas-fir-trees.15367/
- dusk till dawn skybox
  https://tf2maps.net/threads/dusk-till-dawn-skyboxes.38863/
- aspen trees 
  https://tf2maps.net/downloads/aspen-trees.15280/
- breath 
  https://tf2maps.net/downloads/cold-breath.18730/
- viewcontrol wrapper
  https://tf2maps.net/downloads/vscript-point_viewcontrol-wrapper.15785/
- tower design reference
  Lex The Builder
- clouds
  https://tf2maps.net/downloads/clouds.4210/
- unsourced
  -  Bed
  -  Chain
  -  Bark texture

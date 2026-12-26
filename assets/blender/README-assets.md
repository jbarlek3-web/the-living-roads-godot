# The Living Roads — Blender Assets

Generalized landscape architecture for fictionalized regions only; no culturally
specific or ceremonial content, no symbols/text on stalls or signboards.

## Conventions

- Real-world scale: **1 unit = 1 m** in Blender and Godot.
- Origin at **ground centre** of each asset; ground plane at Y = 0 in Godot
  (glTF +Y up, transforms applied on export).
- PBR Principled materials; textures **embedded in each GLB** (also on disk in
  `../textures/`). Windows/lanterns use emissive materials.
- Hub geometry is joined by material (18–25 nodes per hub) to keep Godot draw
  calls low. Traveler and props keep separate named parts.
- No collision shapes, LODs, or navmesh — add those in Godot as needed.

## Files

| File | Size | Triangles | Footprint (m) | Contents |
|---|---|---|---|---|
| `hub_northern.glb` | 2.63 MB | 17,256 | ~21 × 21, 9.1 tall | 4 log cabins (shingle roofs, stone chimneys/footings, warm emissive windows, porch lanterns), woodpile + chopping block, split-rail fence, 8 layered pines, rocks, stepping-stone path, dirt clearing disc |
| `hub_mesoamerican.glb` | 3.00 MB | 20,648 | ~23 × 22, 5.9 tall | 5 limestone/plaster flat-roof buildings with parapets and tile awnings, stone plaza disc + centre lantern post, 3 market stalls (plain terracotta/teal/ochre canvas, sacks/pots/crates/barrels), broadleaf trees, generalized agave-like plants |
| `hub_andean.glb` | 2.41 MB | 14,308 | ~30 × 28 incl. peaks, 12.7 tall | 4 stone houses (thatch + tile roofs), 4 stepped agricultural terraces (stone retaining walls, grass treads, crop mounds), terraced stone steps, dry-stone field walls, generalized grass tufts, rocks, snow-capped peaks as separate named nodes `Peak_West` / `Peak_East` (+ `_Snowcap`) |
| `traveler.glb` | 0.68 MB | 1,812 | 1.07 × 0.86, 1.80 tall incl. staff (hat top ~1.76 m) | Static cloaked traveler, named parts: `TravelerCloak`, `TravelerCape`, `TravelerHead`, `TravelerHatBrim/Crown`, `TravelerBackpack`, `TravelerBedroll`, `TravelerStaff`, arms/hands, satchel, boots. Bob/tilt in Godot. |
| `props.glb` | 0.82 MB | 4,380 | 15.0 × 4.2 row | Named pickable props spread along X: `Signpost_*` (blank boards), `LanternPost_*` (emissive lamp), `Bridge_*` (arched plank deck, rails, stone abutments, ~5.6 m span), `Boulder_Large/Medium/Small`, bushes |
| `living_roads_assets.blend` | 0.83 MB | — | — | Source scene: all assets arranged along a road strip + beauty camera/lighting |
| `asset_report.json` | — | — | — | Machine-readable sizes / object counts / triangle counts from the build |
| `build_assets.py` / `make_textures.py` | — | — | — | Rebuild scripts (see below) |

Beauty still: `../../screenshots/blender_beauty.png` (1280×720) — three hubs
along a dirt road on a terrain plane, warm low sun, gradient sky, distant
ridges; traveler and bridge visible on the road.

## Textures (`../textures/`, original procedural, PIL-generated, 512×512)

`wood_planks`, `log_bark`, `shingles`, `limestone`, `plaster`, `stone_wall`,
`thatch`, `canvas`, `grass`, `dirt`, `foliage_pine`, `foliage_broad`, `cloth`,
`roof_tile` — each with a matching `*_bump.png` grayscale height map used as
Blender bump. Note: glTF has no bump slot, so bump maps do not drive Godot
shading (the images are embedded but unused there); convert to normal maps if
Godot-side relief is wanted. Colourway variants (canvas/plaster/foliage tints)
are baked per material, which is why hub GLBs are 2.4–3.0 MB.

## Rebuild

```sh
python3 make_textures.py
~/workspace/tools/blender-5.2.3-linux-x64/blender -b --python build_assets.py
```

This regenerates all five GLBs, `asset_report.json`, the `.blend`, and the
beauty still. **Do not rebuild casually once the game is packaged** — GLB node
layout is stable, but file hashes will change.

## Limits / honest notes

- Stylized-realistic, not photoreal: procedural textures, cone/sphere foliage,
  no sculpted detail, no alpha-card leaves.
- Eevee cannot run headless on this VM (no `libEGL`/Vulkan ICD — it aborts),
  so the beauty still was rendered with **Cycles CPU, 16 samples + denoising**,
  AgX. The build script auto-selects Eevee if EGL is present. World-volume fog
  was dropped for CPU render time; haze is faked with the sky gradient and
  blue-grey ridge silhouettes.
- Andean peaks are diorama-scale (inside the hub footprint), not distant
  terrain; scale/relocate `Peak_*` nodes in Godot if a farther backdrop is
  wanted.
- Props are one GLB row for picking convenience; split by node name in Godot
  or instance the whole file and hide nodes.

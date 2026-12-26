# The Living Roads — Realistic Build-Out Notes

Built 2026-12-26 at Harvey's direction from the uploaded Godot 4.7.2 2D vertical
slice (original zip untouched). Stack: Godot 4.8, Blender 5.2.3, no GPU
(4 cores / ~8 GB), Eevee + Godot Compatibility/Forward+.

## What was built

- **Deterministic core preserved** (`scripts/core/`): same validation, events,
  bounded NPC guide. Expanded: bidirectional routes (4 directed routes,
  longer durations), rest (-6 fatigue), resupply (+8 provisions), deterministic
  weather/season cycle (clear/rain/storm/snow, dry/wet), save/load JSON
  (`user://living_roads_save.json`), state serialization.
- **Tests**: 7 headless tests (original 4 + rest/resupply, save roundtrip,
  bidirectional catalog). Run:
  `godot --headless --path . --script tests/test_runner.gd`
- **3D world** (`scripts/presentation/world3d.gd`): 460 m procedural terrain
  (heightfield, vertex-color climate blend north forest → dry crossroads →
  highland), smoothed dirt road ribbon with stone edging posts, northern
  river, ~900 instanced pines/broadleaf trees/rocks (MultiMesh), procedural
  sky, AgX tonemapping, fog, glow, day cycle with warm sun, lantern lights.
- **Blender hubs** (`assets/blender/*.glb`, original procedural PBR textures):
  northern log cabins + pines, mesoamerican limestone flat-roof + market
  stalls, andean stone houses + terraces + peaks, cloaked traveler, props.
- **Gameplay**: route buttons per hub, traveler walks the road with camera
  follow/orbit (drag + wheel zoom), provisions/fatigue/season/weather in HUD,
  rest/resupply/guide/save/load/reset, event journal, weather particles
  (rain/snow/dust), procedural ambient audio (forest/wind/rain loops).
- **Screenshots**: `screenshots/godot_*.png` (northern, mesoamerican, andean,
  travel, storm) + Blender beauty still.

## How to run

Open `project.godot` in Godot 4.8 and press F5, or:
`godot --path .`  ·  Screenshot mode: `godot --path . -- --shot=name [--at=andean_roads] [--auto-travel] [--weather=storm]`

Export templates 4.8.stable (Windows + Linux x86_64) are installed and
`export_presets.cfg` ships with the project (embed_pck, unsigned).

## Playable prototype (2026-12-26)

Direct player control, objective loop (3 caches → Crossroads → Andean),
interact stations, slope/stamina/fatigue, route-cost readout, cartographic
minimap, Polyfork props. Full details, controls, GeoAI/GameDev/Polyfork
usage and verification evidence: **PROTOTYPE_NOTES.md**. Credits: CREDITS.md.

## Realism techniques and honest limits

PBR procedural textures (grass/dirt/stone/limestone/leaves/water + Blender
wood/shingle/plaster/thatch), real-world scale, beveled hub geometry, emissive
windows/lanterns, soft shadows, fog depth, AgX, climate-graded terrain.
Limits: no GPU, so stylized-realistic rather than photoreal; trees are
layered cones/blobs; traveler is a static cloaked figure with bob/tilt walk;
terrain is a stylized heightfield, not surveyed data.

**Cultural boundary respected**: regions stay fictionalized gateways with
generalized landscapes/architecture. No ceremonial, language, or
community-specific content is presented as authentic; that remains for
culturally reviewed source packs, per the original design note.

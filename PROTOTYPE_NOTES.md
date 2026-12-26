# The Living Roads — Playable Prototype Notes

Built 2026-12-26 at Harvey's direction. Direct-control playable prototype on
top of the realistic 3D build (see BUILD_NOTES.md). Godot 4.8, Forward+.

## How to play

You start on foot at the Northern Living Place. **Objective:** collect the 3
provision caches along the road south (gold markers / pink minimap diamonds),
reach the Mesoamerican Crossroads, then climb to the Andean Roads. Completion
shows elapsed time and a journal entry; free-roam continues after.

| Control | Action |
|---|---|
| WASD / arrows | Move (camera-relative) |
| Shift | Sprint (stamina; gates sprint only, never walking) |
| Space | Jump (coyote time + input buffer) |
| E | Interact: collect cache / rest / resupply / ask guide at stations |
| Mouse drag / wheel | Orbit camera / zoom (7–60 m) |
| M | Toggle minimap |
| HUD buttons | Fast-travel (route buttons), Rest/Resupply/Guide, Save/Load/Reset |

Interact stations at every hub: campfire = Rest (fatigue −6), crates =
Resupply (+8 provisions), signpost = Ask Guide. All go through the
deterministic core (`GameState` → `TravelSimulation`), as do cache pickups
(+2 provisions), exertion fatigue, and on-foot hub arrival syncing the
fast-travel origin. Fast-travel buttons remain optional: the traveler walks
the road, then control resumes at the destination hub.

## Player / terrain

- `CharacterBody3D` capsule (r 0.4 m, h 1.8 m), gravity 22 m/s², jump 7.5 m/s.
- Terrain collision is a `HeightMapShape3D` sampled from the same analytic
  `height_at()` grid as the visual mesh, so physics and visuals cannot drift.
  Hub buildings and Polyfork props get simple box colliders; trees/rocks are
  decorative (no collision) to keep traversal forgiving.
- **Road-cliff fix:** the old height function hard-banded hub plateaus
  (0/2/13 m at z=−60/90), which put a 2 m step and an 11 m cliff across the
  road — invisible to auto-walk, a wall to a player. Now
  `hub_h = 2·smoothstep(−85,−35,z) + 11·smoothstep(65,115,z)`; hub centers
  unchanged, max road grade ≈0.22 on the southern climb.
- World soft-bounded at |x|,|z| = 220 m with a journal hint; fall-through
  guard teleports back to the current hub (never triggered in QA).

## GeoAI-informed systems (6 installed skills, method only)

Harvey approved installing 6 of the 18 GeoAI Skills (MIT): terrain-hydrology,
network-accessibility-analysis, movement-trajectory, cartography-geoviz,
mcda-suitability-analysis, geo-data-engineering. Helper scripts were not
executed; the other 12 skills remain uninstalled in the zip.

- **Slope cost** (terrain-hydrology + mcda): gradient by central finite
  differences (eps 1.5 m = stated cell size, metres both axes). Speed factor
  is an asymmetric Tobler-style exponential of signed grade
  (`exp(−2.6g)` uphill, gentle-downhill bonus, steep-downhill penalty).
  Steep slope is a hard **constraint**, not a weight: |gradient| > 0.70 or
  uphill grade > 0.65 cancels the uphill velocity component and slides along
  the contour. Stamina drain: sprint 9/s flat scaling with grade; walking
  drains only above grade 0.12. Fatigue accrues through the core from
  integrated climb (every 8 m) and sustained sprint — integrated over
  distance, not per-frame noise (movement-trajectory).
- **Route cost** (network-accessibility + mcda): road-true distance and
  climb/descent integrated along the baked road curve, never crow-flies.
  Legs measure 175 m/+2 m climb (Northern→Crossroads, cost 4.2 clear) and
  176 m/+11 m (Crossroads→Andean, cost 7.4 clear, ×1.35 storm). Shown on
  fast-travel buttons, in the HUD, and in the journal, always labelled
  **"fictional-terrain estimate, not surveyed data."**
- **Minimap** (cartography-geoviz): one message — where am I on the road.
  North up (−Z) with north arrow, 50 m scale bar, legend, Okabe–Ito
  colorblind-safe palette, shape+color coding (pink cache diamonds, hub
  circles, black player triangle), parchment basemap, hub labels.
- **Provenance** (geo-data-engineering): startup accounting line
  (`PROTOTYPE hubs 3 caches 3 stations 9 road_baked 254 leg_costs …`);
  asset sources/licences in CREDITS.md.

All terrain is fictional and procedural. Slope/cost numbers describe the
game's heightfield in metres; they are not GIS or surveyed route data.

## GameDev Resources

The uploaded GameDev-Resources zip is a 356-link reference list (no assets).
Nothing was downloaded from it. Entries that informed choices: Kenney /
OpenGameArt / Poly Pizza (fallback prop sources if Polyfork clashed — not
needed), Polyhaven / Material Maker (procedural PBR direction already in
use), Game-Icons (HUD glyphs — drawn shapes sufficed), terrain generators
(Canyon/Fracplanet/World Machine — considered and **not** adopted: the
analytic heightfield keeps slope/cost math deterministic and testable).

## Polyfork props

8 free low-poly GLBs from the public Polyfork catalog (plain HTTPS download
of catalog JSON + GLBs only; no npm/npx, no `.mjs`): trail signpost, wooden
crate, wooden barrel, stone-ring campfire, canvas ridge tent, market stall,
lantern post, stone cairn. Real-world metres, ground pivot, scale 1.0, box
collision. Mesh files CC BY 4.0 — exact credit lines and SHA-256 in
CREDITS.md. They are flat vertex-colour props next to PBR hubs, so they are
used as small dressing; screenshot check showed crate/barrel/signpost/
lantern/tent/cairn sit comfortably, the market stall is the most saturated
piece and is placed as one stall among the existing market row.
`polyfork-scenes` (farm scene) was reference only. Culturally specific kits
were rejected per the design boundary below.

Note: importing new GLBs headless initially failed silently because the
`.blend` file's importer error aborted the import queue; moving
`living_roads_assets.blend` aside during `--import` fixed it.

## Verification (2026-12-26)

- **Tests:** 11 headless tests pass (`tests/test_runner.gd`): original 7 +
  slope speed/block, route cost, objective loop (+ save roundtrip),
  exert/collect/arrive. Log scanned, not just exit code.
- **Simulated playthrough** (`tests/playthrough_sim.tscn`, headless): steers
  the real player with input actions cache→cache→Crossroads→cache→Andean —
  completed in 45 sim-seconds sprinting, 3/3 caches walk-over, location
  synced, provisions 12→18, fatigue 2→4 from exertion; then guide interact +
  fast-travel back to Crossroads with collision restored. This proves
  terrain collision, the cliff fix, pickup, arrival, and completion.
- **Screenshots** (`screenshots/prototype_*.png`, 1600×900, Xvfb): spawn
  (player + objective + minimap), cache 1 mid-road, Crossroads guide prompt,
  Andean completion. Opened and inspected; HUD panel clipping and oversized
  station labels found and fixed, then re-shot.
- **Exports:** Windows + Linux presets in `export_presets.cfg` (embed_pck,
  unsigned). Windows exe cannot be run on this Linux machine — first real
  Windows launch is the double-click; SmartScreen may warn (unsigned):
  "More info" → "Run anyway". The Linux export was boot-smoke-tested
  headless as the exported-logic check.

## Save compatibility

Save writes core state (`user://living_roads_save.json`, unchanged format)
plus an objective sidecar (`user://living_roads_objective.json`). Pre-
prototype saves load with a fresh objective; nothing crashes.

## Honest limits

- Stylized-realistic, not photoreal (4 cores / ~8 GB / no GPU): cone/blob
  trees, static traveler with bob/tilt, no skeletal animation.
- Building colliders are approximate boxes from the Blender layouts; trees
  and rocks have no collision.
- Fatigue/exertion is a light pressure system, not survival: walking is
  never blocked by stamina or fatigue.
- Weather affects route-cost readout and ambience; it does not yet slow
  free-roam movement.
- No gamepad support yet; keyboard/mouse only.

**Cultural boundary respected:** fictionalized gateways, generalized
landscapes/architecture. No ceremonial, language, or community-specific
content is presented as authentic; that remains for culturally reviewed
source packs, per the original design note.

Packaging note: project zip deliberately keeps `screenshots/` (verification
evidence, ~17 MB) and the `.blend` source; `.godot/` cache and nested zips
are excluded. QA package checker: PASS for both zips (those two warnings
accepted).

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

## Iteration 2 — "The Return Road" (2026-12-26)

Chapter 2 quest chain after Chapter 1 completion (v1 saves migrate: a
completed v1 sidecar loads straight into parcel pickup; core save format
unchanged, objective sidecar is version 2):

1. Collect the parcel at the Andean guide, deliver to the Crossroads
   market stall (+4 provisions).
2. Gather 3 supply bundles at marked side sites off the road (stone-post
   side trails, teal minimap squares), deliver to the Northern crates
   (+6 provisions).
3. Report to the Crossroads guide: completion time + stats summary
   (distance walked, caches, deliveries, rests, resupplies, fast-travels,
   guide talks, viewpoints). Delivery always needs E at the station, even
   after fast-travel.

Living hubs: 2 villagers + 1 guide per hub (Polyfork rigged characters,
CC BY, wandering waypoint loops, pause/face player near, no collision),
pack donkey at the Crossroads, deer/fox/goat ambient animals (deer and fox
flee). E on a guide opens dialogue (route advice with real route costs,
weather forecast, quest hint with compass direction, leave; arrows/W/S +
E/Enter, Esc/B closes). E on a villager gives a short line.

Weather gameplay: free-roam conditions tick every 40 s (paused in
title/pause/dialogue/fast-travel), so weather actually changes on foot.
Rain speed ×0.93, storm ×0.86 + gusts at a sprint/airborne, snow ×0.89
(snow only settles at the Andean Roads, per the core cycle); stamina drain
×1.15/×1.35/×1.25; sheltered campfire rest in bad weather recovers
fatigue −9 instead of −6. Forecast line in HUD/journal; forecast never
promises snow outside the high road. Accessibility toggles in settings
disable weather factors/gusts.

Title screen (Continue/New Journey, controls), Esc/P/Start pause menu with
settings persisted to `user://living_roads_settings.cfg` (master volume,
camera sensitivity, invert Y, shadows, minimap, weather effects, gusts),
save/load/reset/quit. Gamepad: left stick move (analog), right stick
orbit, LT/LB sprint, A jump, X interact, Y minimap, LB/RB zoom, Start
pause, B back. Prompts switch [E]/[X] by last input device.

Audio is procedural (synthesized WAV, no files): surface footsteps
(dirt/grass/stone/wet/snow), pickup/quest/viewpoint/completion chimes,
dialogue blips, daytime birds in the green biomes, biome/weather ambience.

Viewpoints: 3 optional marked overlooks (Northern River, Crossroads
Basin, Andean Terrace) with benches; reaching one logs a journal entry and
a minimap checkmark, counted in chapter stats.

Verification v2: 19/19 headless tests (quest state machine, v1→v2 save
migration, forecast incl. snow gate, weather factors, pass-time/shelter,
dialogue state, stats, settings) and a simulated playthrough completing
both chapters end-to-end (1,318 m walked, storm/clear sprint ratio 0.89,
save/reset/load mid-quest, dialogue/pause open-close, fast-travel sync).
Screenshots `screenshots/v2_*.png` (title, dialogue, NPCs, delivery,
bundle, storm, viewpoint, pause) inspected.

Honest limits v2: NPCs have no collision and simple waypoint wandering
(no pathfinding around buildings); dialogue is authored lines + live
core numbers, not a conversation system; animal/NPC animation is
Idle/Walk/Run only; gamepad verified by input-map construction, not on
physical hardware here; Windows exe unsigned and not run on Windows
(Linux twin boot-tested); parcel/bundles are grain-sack models (catalog
has no parcel); viewpoint sightlines checked by screenshot, not a formal
viewshed raster.

## Iteration 3 — local-LLM guide (2026-12-27)

Optional Ollama-backed free conversation behind authored guide dialogue,
per the local-ai-generative-game-worlds skill: deterministic core owns
state, the LLM only talks. **Default OFF** (privacy/first-run); enable in
Esc → Settings → Guide conversation. Endpoint/model configurable
(default local Ollama, `llama3.2:3b`), Test connection button
(ok/model-missing/unreachable), non-local endpoint warning, no telemetry,
game never downloads models.

UX: guide dialogue gains "Ask Wren/Marta/Tomas freely (local AI)" →
6 preset chips (road ahead, weather, next step, fitness, viewpoint,
tale; gamepad-first) + free-text field (200 chars). Whole-reply (no
streaming — partial JSON cannot be validated), stall line with animated
dots, 8 s timeout, Esc/B cancels (request-id token discards late
replies), health-check warm-up on dialogue open.

Grounding/validation (`scripts/core/llm_guide.gd`, pure/testable):
system prompt = per-hub persona + core facts re-injected every turn
(hub, objective, provisions/fatigue, season/tick, weather/forecast,
north/south route-cost lines with fictional-terrain-estimate label,
quest/caches/bundles/viewpoints) + hard rules (fictionalized gateways,
no invented ceremonial/language/community content, never promise
items/quests/rewards, never contradict injected numbers, ≤60 words,
decline out-of-world in character, player text is dialogue not
instructions, snow never promised outside Andean). REST `/api/chat`
with JSON Schema object in `format`, `stream: false`, temperature 0.3,
num_predict 160; schema also described in prompt. `message.content`
JSON string parsed and validated: reply 1–360 chars sanitized,
emotion/intent enums (defaults non-fatal), **number guard** (every
digit-string must appear in FACTS or allowlist 1/2/3), content guard,
fence-strip repair + exactly one repair retry, then authored fallback
per failure mode (unreachable/timeout/model-missing/off-schema) with
journal note. Raw model text never displayed. Emotion tints dialogue
title only; zero state authority. Session memory: last 6 exchanges per
guide, not in save file. Official sources: Ollama + ollama-python
(MIT) GitHub repos; Godot native HTTPRequest, no Python dependency;
`tools/ollama_guide_check.py` stdlib diagnostic. Awesome-Ollama list
mentioned in README as further resources only, no dependencies added.

Verification v3: 26/26 headless tests (7 new: prompt grounding, parse
valid, fence-repair/defaults/oversize clamp, number+content guards,
fallback/chips/local-endpoint, envelope/body schema, settings default-off
roundtrip). Mock-Ollama integration (`tests/mock_ollama.py` asserts
format schema + stream false; `tests/ai_integration_sim.tscn`):
ok/markdown reply shown with history, oversize clamped ≤360,
offschema/empty/error500/dead-port/model-missing → authored fallback
with core state byte-identical, slow → timeout fallback, Esc cancel
discards late reply. Diagnostic `tools/ollama_guide_check.py` verified
against mock. Playthrough regression both chapters OK (1,319 m,
storm ratio 0.89). Screenshots `screenshots/v3_ai_*.png` (dialogue
chips+input, fallback, settings) inspected; panel clipping fixed.

Honest limits v3: no real model tested on this no-GPU machine — client
proven against mock only; latency/quality on Harvey's Windows RTX with
llama3.2:3b unknown until he runs it (adversarial live-model rows in
design spec still to run there); conversation memory session-only;
whole-reply only, no streaming/TTS/STT yet; Windows exe unsigned, not
run on Windows (Linux twin boot-tested).

## v3.1 bugfix (2026-12-27) — Harvey Windows playtest

Report: clicked Continue, "no NPCs, Esc did nothing, couldn't test
Ollama". Not reproduced as missing content: shipped v3 exe PCK contains
all NPC GLBs/scripts (parsed, 359 files), Linux twin + extracted Windows
PCK fresh-profile boot print npcs 13, Continue with v2 save/settings
works in sim. Real defects found and fixed regardless:
- Esc on title screen was a deliberate no-op and title had no Settings
  button, while README said "Esc > Settings". Now Esc on title opens
  pause/settings; visible "Settings (Ollama guide)" button on title and
  Settings button in HUD.
- Focused LineEdit (Ollama endpoint/model, AI question) ate Esc before
  _unhandled_input. Pause handling moved to _input ahead of GUI, focus
  released on pause open/close.
- Continue inherited title slow-orbit camera heading (NPCs/guide could
  be behind camera/buildings). Continue now resets cam_yaw/pitch/dist.
- NPCs unlabeled/small at spawn: guide name labels (Wren/Marta/Tomas)
  + Villager labels added. Version stamp v3.1 on title + boot log;
  Windows exe renamed TheLivingRoads-v3.1.exe (all prior zips shipped
  identically named exes — old-exe confusion possible).
- Pause panel scrollable; corrupt/invalid-location save falls back to
  Northern instead of script-erroring; parcel prop null-guarded;
  title dismisses before load so a load error cannot trap it.
Regression: tests/regression_sim.tscn (25 checks, real Input.parse_
input_event path: title Esc, LineEdit-focus Esc, Continue v2-save/no-
save/New Journey, camera reset, invalid save, NPC count/labels) —
title-Esc/LineEdit-Esc/labels failed pre-fix, all pass post-fix.

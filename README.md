# The Living Roads — Godot Playable Prototype

A playable 3D prototype of *The Living Roads* (Godot 4.8): walk the road
yourself from the Northern Living Place through the Mesoamerican Crossroads
to the Andean Roads, collecting provision caches, resting and resupplying at
hub stations, with a deterministic travel-simulation core underneath.
See **PROTOTYPE_NOTES.md** for controls, systems, and credits (CREDITS.md).

## Features

- **Direct control**: WASD/arrows or gamepad move, Shift/LT sprint, Space/A
  jump, E/X interact, drag/right-stick orbit, wheel/LB-RB zoom, M/Y minimap,
  Esc/Start pause + settings (also Settings buttons on title screen and HUD). Title screen on launch (v3.1).
- **Chapter 1**: 3 caches → Crossroads → Andean Roads.
- **Chapter 2 "The Return Road"**: parcel delivery Andean → Crossroads
  market, gather 3 supply bundles off-road, deliver to Northern, report to
  the Crossroads guide. Living hubs (villagers, guides with dialogue,
  animals), weather that slows free-roam (rain/storm/snow, gusts, shelter
  rest, forecast), 3 optional viewpoints, procedural footsteps/chimes.
- **Three-Region Travel**: Journey between the Northern Living Place, Mesoamerican Crossroads, and Andean Roads (on foot or fast-travel).
- **Deterministic Simulation**: Travel progress, provision consumption, and fatigue are calculated by a pure domain kernel.
- **Bounded NPC Interaction**: Consult a regional guide for authored, non-authoritative advice.
- **Event Log**: A chronological journal of simulation events (starts, progress, arrivals, and rejections).
- **Headless Validation**: A built-in test suite for the core simulation logic.

## How to Run

### In the Godot Editor
1. Open Godot 4.8.
2. Import the `project.godot` file from this directory.
3. Press **F5** to run the `Main.tscn` scene.

### From Command Line (Headless Tests)
To run the automated regression suite:
```bash
godot --headless --script tests/test_runner.gd
```

## Project Structure

- `scripts/core/`: Deterministic domain logic (Simulation, State, Events).
- `scripts/autoload/`: Global `GameState` management.
- `scripts/presentation/`: UI controllers and regional drawing logic.
- `data/`: Authored route and scenario catalogs.
- `scenes/`: The main playable scene.
- `tests/`: Headless regression tests.

## Design Note

This prototype uses fictionalized regional gateways and generalized gameplay rules. Architecture, materials, and community-specific cultural content remain out of scope for this build and should be integrated from approved source packs.

## Optional: local-AI guide conversation (Ollama)

The guides (Wren, Marta, Tomas) can answer free questions through a
language model running **on your own computer** via Ollama. This is
**off by default** and the game works fully without it — authored
dialogue remains available either way, and the guides can only talk:
they cannot change provisions, quests, or progress.

Windows setup:
1. Install Ollama from ollama.com (runs as a local service).
2. In a terminal: `ollama pull llama3.2:3b` (about 2 GB; or
   `ollama pull qwen2.5:3b` for stronger instruction following).
   The game never downloads models for you.
3. In game: Esc → Settings → "Guide conversation (local AI)" → turn on →
   **Test connection**. Then talk to a guide and choose
   "Ask … freely (local AI)" — preset question chips (gamepad-friendly)
   or type your own question.

How it works: the game sends your question plus current core facts
(hub, weather/forecast, route costs, objective, provisions/fatigue) to
Ollama's REST `/api/chat` on your machine, requesting structured output
(a JSON Schema object in the `format` field, `stream: false`), then
parses and validates the JSON string in `message.content` — including a
number guard so the guide cannot invent distances or costs. Any failure
(Ollama off, model missing, timeout, off-schema) falls back to authored
lines. Questions go only to the address in Settings (your computer by
default; the settings screen warns if you change it to a non-local
address). No telemetry. Structured outputs in Ollama are local-only
(no cloud models).

Sources of truth: the official Ollama repo and the ollama-python repo
(MIT, Python 3.10+ client around the REST API) on GitHub. The Godot
runtime uses native HTTPRequest — no Python dependency.
`tools/ollama_guide_check.py` is an optional stdlib-only diagnostic
mirroring ollama-python list/chat semantics.

Further resources (optional, not dependencies; from the Awesome-Ollama
curated list): Open WebUI for model management, modelfit/bean for
hardware-fit model choice, OMeter/inference-vitals for benchmarking,
iscooked for local-AI security scanning.

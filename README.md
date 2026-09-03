# The Living Roads — Godot Playable Prototype

This is a playable 2D vertical slice of *The Living Roads*, built with **Godot 4.7.2**. It demonstrates the core travel simulation, regional connections, and bounded NPC interaction systems.

## Features

- **Three-Region Travel**: Journey between the Northern Living Place, Mesoamerican Crossroads, and Andean Roads.
- **Deterministic Simulation**: Travel progress, provision consumption, and fatigue are calculated by a pure domain kernel.
- **Bounded NPC Interaction**: Consult a regional guide for authored, non-authoritative advice.
- **Event Log**: A chronological journal of simulation events (starts, progress, arrivals, and rejections).
- **Headless Validation**: A built-in test suite for the core simulation logic.

## How to Run

### In the Godot Editor
1. Open Godot 4.7.2.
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

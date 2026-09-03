# The Living Roads — Godot Vertical Slice Architecture

## Product Boundary

This project is a **single-player, offline, 2D playable vertical slice** of *The Living Roads*. It demonstrates travel between three fictionalized macro-region gateways—Northern Living Place, Mesoamerican Crossroads, and Andean Roads—without treating a generic game map as historical reconstruction. Architecture, materials, language, and ceremonial content remain out of scope for this playable build until culturally reviewed source packs are attached.

The vertical slice prioritizes three verifiable behaviors: selecting a valid route creates a travel plan, simulation time advances at a fixed cadence until travel completes or pauses, and a bounded NPC interaction can propose an approved, non-authoritative action. The UI visualizes the result but never owns or mutates simulation state directly.

## Data Model and Ownership

| Model | Owner | Mutable fields | Validation rule |
|---|---|---|---|
| `RouteDefinition` | Static scenario catalog | None at runtime | IDs unique; duration, provision cost, and fatigue cost are positive; start and destination differ. |
| `TravelState` | `TravelSimulation` | Location, active route, route progress, provisions, fatigue, season, weather, tick, event log | Only the simulation service may mutate a state transition. |
| `TravelCommand` | Input adapter | None | Origin must equal active location; route must be available for the active season and weather state; sufficient provisions required. |
| `SimulationEvent` | `TravelSimulation` | None after creation | Events are append-only and ordered by simulation tick. |
| `NpcProposal` | `NpcPolicy` | None | Proposal must belong to the released action catalog; UI may display it but cannot apply arbitrary text or commands. |
| `GameSession` | `GameState` autoload | Current `TravelState`, selected route, bounded history | Exposes snapshots and signals; does not let scene nodes alter nested state. |

## Module Layout

```text
living_roads_godot/
  project.godot
  scenes/
    Main.tscn
  scripts/
    core/
      identifiers.gd
      route_definition.gd
      travel_state.gd
      simulation_event.gd
      travel_simulation.gd
      npc_policy.gd
    presentation/
      main_controller.gd
      map_view.gd
      hud.gd
    autoload/
      game_state.gd
  tests/
    travel_simulation_tests.gd
    test_runner.gd
  data/
    scenario_catalog.gd
  assets/
    placeholder_palette.tres
  README.md
```

`core` contains deterministic, engine-light domain logic. `presentation` owns `Control` and drawing behavior. `autoload/GameState` is the only scene-facing application layer. `data/scenario_catalog.gd` owns authored scenario configuration. The test runner consumes the core layer directly and requires no display server.

## State and Event Flow

```text
Player Input → MainController → GameState.execute(command)
    → TravelSimulation.validate_and_apply(state, command)
        → new TravelState + ordered SimulationEvent
    → GameState emits state_changed(snapshot), event_recorded(event)
        → MapView/Hud render the snapshot only
```

The simulation advances in **fixed 0.25-second presentation intervals**. The tick update is event-driven by the controller while an active route exists; inactive scenes do not run travel work every frame. Movement visualization uses interpolation against the stable state snapshot, and no domain allocation occurs in `_draw` beyond Godot’s immediate-mode draw calls.

## Trust and Failure Boundaries

All player-facing input is treated as untrusted. Controls map to catalog route IDs, not freeform destinations. The core validates every route command even when the UI had already filtered it. Invalid commands produce a rejection event and leave the state unmodified.

This offline prototype has no account, network, telemetry, generative-model, or persistence boundary. It must not claim shared simulation authority. A future multiplayer/server version should reuse the command/event contract but move ownership and validation into the fenced `SimulationShardHost` architecture already documented in the broader project.

## Critical Flows and Edge Cases

| Flow | Expected behavior | Failure handling |
|---|---|---|
| Start travel | Valid route sets active route, deducts provisions once, emits `travel_started`. | Invalid, duplicate, blocked-weather, blocked-season, or insufficient-provisions commands emit rejection and do not mutate state. |
| Progress travel | Each fixed simulation tick raises progress and fatigue; completion changes location once. | Weather can block an active route; the state pauses and emits an explicit event. |
| NPC proposal | Policy selects from bounded published actions based on travel state. | Unknown NPC state produces no action and a safe explanatory UI message. |
| Restart scenario | Restores a newly constructed initial state. | Clears UI selection and transient log display. |
| Scene reload | Autoload reconstructs only when explicitly reset. | Main scene rebinds signals in `_ready` and does not duplicate event handlers. |

## Acceptance Criteria

The build is accepted when Godot imports the project without parser errors; headless tests cover travel start, completion, blocked route, insufficient provisions, weather pause, deterministic event order, and bounded NPC decisions; and a human can select a route, advance it to completion, trigger an NPC proposal, and reset the scenario from the main scene.

## References

The project uses the official Godot 4.7.2 Linux editor obtained from the [Godot 4.7.2 archive](https://godotengine.org/download/archive/4.7.2-stable/). The uploaded Windows console launcher was retained as user-supplied input, but it cannot run alone because it expects the missing standard Windows executable in the same directory.

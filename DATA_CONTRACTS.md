# The Living Roads — Godot Data Contracts

## Scenario Vocabulary

The project uses fictionalized gateway labels and generalized gameplay rules. It does not model named ceremonial spaces, sacred objects, languages, or community-specific practices. Regional identifiers are gameplay partitions, not claims of historical homogeneity.

| Identifier | Display label | Visual system | Initial conditions |
|---|---|---|---|
| `northern_living_place` | Northern Living Place | River, forest, and shoreline palette | 12 provisions; 2 fatigue |
| `mesoamerican_crossroads` | Mesoamerican Crossroads | Lake, limestone, and market palette | 12 provisions; 2 fatigue |
| `andean_roads` | Andean Roads | Highland, stone, and cloud palette | 12 provisions; 2 fatigue |

Each directed route has a `route_id`, `origin_id`, `destination_id`, integer tick duration, provision cost, fatigue cost, permitted seasons, and permitted weather states. The catalog is scenario data, not UI state. The current slice has no freeform map pathfinding; every player command references one catalog ID.

## Travel State

```gdscript
class_name TravelState
extends RefCounted

var current_location_id: StringName
var active_route_id: StringName = &""
var progress_ticks: int = 0
var provisions: int = 12
var fatigue: int = 2
var season: StringName = &"dry"
var weather: StringName = &"clear"
var tick: int = 0
var completed_route_ids: Dictionary[StringName, bool] = {}
var processed_command_ids: Dictionary[StringName, bool] = {}
var events: Array[SimulationEvent] = []
```

The state object is owned by `TravelSimulation`. `GameState` treats it as opaque and only receives a replacement state plus emitted immutable events. Copies are created only at explicit command boundaries. UI nodes receive primitive display models and must not retain mutable references.

## Command Contract

```gdscript
class_name TravelCommand
extends RefCounted

var command_id: StringName
var route_id: StringName
var expected_tick: int
```

A command is rejected when its identifier has already been processed, its expected tick is stale, the route does not exist, the actor is not at the route origin, provisions are insufficient, the route is unavailable in the season/weather state, or another route is active. A rejection produces one event and leaves all state fields other than the event log unchanged.

## Event Contract

| Event kind | Required payload | Mutation expectation |
|---|---|---|
| `travel_started` | route ID, origin, destination, provision cost | Active route is set; provisions deducted once. |
| `travel_progressed` | route ID, progress, duration | Progress and fatigue advance by one deterministic tick. |
| `travel_completed` | route ID, destination | Current location changes once; active route clears. |
| `travel_paused` | route ID, weather or season reason | Progress remains stable until conditions change. |
| `command_rejected` | command ID, reason code | No travel-state mutation. |
| `npc_proposal` | NPC ID, action ID, display copy | No travel-state mutation. |

## Bounded NPC Contract

The NPC policy produces one of the following action IDs: `offer_route_context`, `offer_weather_warning`, `offer_rest_reminder`, `offer_trade_tip`, or `no_action`. The text is authored locally in `NpcPolicy`; it is not generated from player input. A proposal is advisory only and never triggers a travel command by itself.

## Scene Interaction Contract

| Screen action | Application command | UI result |
|---|---|---|
| Select destination card | `GameState.select_route(route_id)` | Shows route details and validates visual availability. |
| Begin journey | `GameState.start_selected_route()` | Emits started or rejected event and updates status panel. |
| Advance time | `GameState.advance_time(1)` | Processes one deterministic tick when travel is active. |
| Ask a guide | `GameState.request_npc_proposal()` | Shows a bounded advisory card. |
| Reset world | `GameState.reset_scenario()` | Replaces the state and clears selection/log UI. |

## Test Matrix

The headless test runner must cover catalog integrity; valid travel start; invalid origin; duplicate command; insufficient provisions; weather pause after departure; completion; fixed event ordering; bounded NPC outputs; and reset behavior. The scene smoke test must instantiate `Main.tscn` without missing-node, parser, or signal-binding errors.

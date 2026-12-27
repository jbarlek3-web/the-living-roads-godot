# game_state.gd
extends Node

signal state_changed(snapshot)
signal event_recorded(event)

var current_state
var simulation
var npc_policy

const TravelState = preload("res://scripts/core/travel_state.gd")
const TravelSimulation = preload("res://scripts/core/travel_simulation.gd")
const NpcPolicy = preload("res://scripts/core/npc_policy.gd")
const Identifiers = preload("res://scripts/core/identifiers.gd")

func _ready():
	reset_scenario()

func reset_scenario():
	current_state = TravelState.new()
	current_state.current_location_id = Identifiers.NORTHERN_LIVING_PLACE
	
	simulation = TravelSimulation.new(ScenarioCatalog.get_routes())
	npc_policy = NpcPolicy.new()
	
	state_changed.emit(current_state)

func execute_travel_command(route_id: StringName):
	var command_id = StringName(str(current_state.tick) + "_" + str(route_id))
	current_state = simulation.validate_and_apply(current_state, command_id, route_id)
	
	_broadcast_latest_events()
	state_changed.emit(current_state)

func advance_time():
	if current_state.active_route_id == &"":
		return
		
	current_state = simulation.advance_tick(current_state)
	
	_broadcast_latest_events()
	state_changed.emit(current_state)

func request_npc_proposal():
	var event = npc_policy.get_proposal(current_state)
	current_state.events.append(event)
	event_recorded.emit(event)
	state_changed.emit(current_state)

func _broadcast_latest_events():
	# In a real app we might only emit the NEW events
	# For this slice we'll just emit the last one if it matches the current tick
	if current_state.events.size() > 0:
		var last_event = current_state.events[-1]
		if last_event.tick == current_state.tick:
			event_recorded.emit(last_event)

func rest(shelter_bonus: int = 0) -> void:
	current_state = simulation.rest(current_state, shelter_bonus)
	_broadcast_latest_events(); state_changed.emit(current_state)

func advance_conditions() -> void:
	var before = current_state.weather
	current_state = simulation.advance_conditions(current_state)
	if current_state.weather != before:
		_broadcast_latest_events()
	state_changed.emit(current_state)

func record_quest_event(kind: StringName, message: String) -> void:
	current_state = simulation.record_event(current_state, kind, {&"message": message})
	_broadcast_latest_events(); state_changed.emit(current_state)

func resupply() -> void:
	current_state = simulation.resupply(current_state)
	_broadcast_latest_events(); state_changed.emit(current_state)

func save_game(path := "user://living_roads_save.json") -> bool:
	var f = FileAccess.open(path, FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify(current_state.to_dict()))
	return true

func load_game(path := "user://living_roads_save.json") -> bool:
	if not FileAccess.file_exists(path): return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(d) != TYPE_DICTIONARY: return false
	current_state = TravelState.from_dict(d)
	if str(current_state.current_location_id) not in ["northern_living_place", "mesoamerican_crossroads", "andean_roads"]:
		current_state.current_location_id = &"northern_living_place" # corrupt save fallback
	state_changed.emit(current_state)
	return true

func apply_exertion(points: int) -> void:
	current_state = simulation.exert(current_state, points)
	state_changed.emit(current_state)

func collect_provisions(amount: int) -> void:
	current_state = simulation.collect_provisions(current_state, amount)
	_broadcast_latest_events(); state_changed.emit(current_state)

func sync_location_on_foot(hub_id: StringName) -> void:
	var before = current_state.current_location_id
	current_state = simulation.arrive_at(current_state, hub_id)
	if current_state.current_location_id != before:
		_broadcast_latest_events(); state_changed.emit(current_state)

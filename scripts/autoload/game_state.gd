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

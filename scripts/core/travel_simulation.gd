# travel_simulation.gd
extends RefCounted
# class_name TravelSimulation
const Identifiers = preload("res://scripts/core/identifiers.gd")
const SimulationEvent = preload("res://scripts/core/simulation_event.gd")
const TravelState = preload("res://scripts/core/travel_state.gd")

var routes: Dictionary = {} # StringName -> RouteDefinition

func _init(p_routes: Array):
	for route in p_routes:
		routes[route.route_id] = route

func validate_and_apply(state, command_id, route_id):
	var next_state = state.clone()
	next_state.tick += 1
	
	# 1. Check idempotency
	if next_state.processed_command_ids.has(command_id):
		_record_rejection(next_state, command_id, &"duplicate_command")
		return next_state
	
	next_state.processed_command_ids[command_id] = true
	
	# 2. Validate route
	if not routes.has(route_id):
		_record_rejection(next_state, command_id, &"invalid_route")
		return next_state
		
	var route = routes[route_id]
	
	# 3. Check current state
	if next_state.active_route_id != &"":
		_record_rejection(next_state, command_id, &"travel_already_active")
		return next_state
		
	if next_state.current_location_id != route.origin_id:
		_record_rejection(next_state, command_id, &"invalid_origin")
		return next_state
		
	# 4. Check constraints
	if next_state.provisions < route.provision_cost:
		_record_rejection(next_state, command_id, &"insufficient_provisions")
		return next_state
		
	if not route.is_available(next_state.season, next_state.weather):
		_record_rejection(next_state, command_id, &"route_blocked_by_conditions")
		return next_state
		
	# 5. Apply travel start
	next_state.active_route_id = route_id
	next_state.progress_ticks = 0
	next_state.provisions -= route.provision_cost
	
	next_state.events.append(SimulationEvent.new(
		Identifiers.EVENT_TRAVEL_STARTED,
		next_state.tick,
		{
			&"route_id": route_id,
			&"origin_id": route.origin_id,
			&"destination_id": route.destination_id,
			&"provision_cost": route.provision_cost
		}
	))
	
	return next_state

func advance_tick(state):
	if state.active_route_id == &"":
		return state
		
	var next_state = state.clone()
	next_state.tick += 1
	
	var route = routes[next_state.active_route_id]
	
	# Check if conditions still allow travel
	if not route.is_available(next_state.season, next_state.weather):
		next_state.events.append(SimulationEvent.new(
			Identifiers.EVENT_TRAVEL_PAUSED,
			next_state.tick,
			{
				&"route_id": next_state.active_route_id,
				&"reason": &"conditions_blocked"
			}
		))
		return next_state
		
	# Progress travel
	next_state.progress_ticks += 1
	next_state.fatigue += 1 # Simplified fatigue model
	
	if next_state.progress_ticks >= route.duration_ticks:
		# Completion
		var dest = route.destination_id
		next_state.current_location_id = dest
		next_state.active_route_id = &""
		next_state.progress_ticks = 0
		next_state.completed_route_ids[route.route_id] = true
		
		next_state.events.append(SimulationEvent.new(
			Identifiers.EVENT_TRAVEL_COMPLETED,
			next_state.tick,
			{
				&"route_id": route.route_id,
				&"destination_id": dest
			}
		))
	else:
		# Progression
		next_state.events.append(SimulationEvent.new(
			Identifiers.EVENT_TRAVEL_PROGRESSED,
			next_state.tick,
			{
				&"route_id": route.route_id,
				&"progress": next_state.progress_ticks,
				&"duration": route.duration_ticks
			}
		))
		
	return next_state

func _record_rejection(state, command_id, reason):
	state.events.append(SimulationEvent.new(
		Identifiers.EVENT_COMMAND_REJECTED,
		state.tick,
		{
			&"command_id": command_id,
			&"reason": reason
		}
	))

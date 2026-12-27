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
	_advance_conditions(next_state)
	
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

# --- Build-out systems (deterministic) ---
func rest(state, shelter_bonus: int = 0):
	if state.active_route_id != &"":
		return state
	var n = state.clone(); n.tick += 1
	n.fatigue = maxi(0, n.fatigue - 6 - maxi(0, shelter_bonus))
	_advance_conditions(n)
	n.events.append(SimulationEvent.new(Identifiers.EVENT_RESTED, n.tick,
		{&"fatigue": n.fatigue, &"sheltered": shelter_bonus > 0}))
	return n

# Ambient time pass in free-roam: one deterministic conditions tick.
func advance_conditions(state):
	if state.active_route_id != &"":
		return state
	var n = state.clone(); n.tick += 1
	_advance_conditions(n)
	return n

# Quest/viewpoint journal events through the core event stream.
func record_event(state, kind: StringName, payload: Dictionary):
	var n = state.clone()
	n.events.append(SimulationEvent.new(kind, n.tick, payload))
	return n

func resupply(state):
	if state.active_route_id != &"":
		return state
	var n = state.clone(); n.tick += 1
	n.provisions = mini(24, n.provisions + 8)
	n.fatigue = mini(20, n.fatigue + 1)
	_advance_conditions(n)
	n.events.append(SimulationEvent.new(Identifiers.EVENT_RESUPPLIED, n.tick, {&"provisions": n.provisions}))
	return n

func _advance_conditions(n) -> void:
	# Deterministic weather/season cycle from tick (no RNG state to save).
	if n.weather == Identifiers.WEATHER_BLOCKED:
		return
	var phase = n.tick % 16
	var old = n.weather
	if phase in [5, 6]:
		n.weather = Identifiers.WEATHER_RAIN
	elif phase == 11:
		n.weather = Identifiers.WEATHER_STORM
	elif phase == 14 and str(n.current_location_id) == "andean_roads":
		n.weather = Identifiers.WEATHER_SNOW
	else:
		n.weather = Identifiers.WEATHER_CLEAR
	n.season = Identifiers.SEASON_WET if (n.tick / 24) % 2 == 1 else Identifiers.SEASON_DRY
	if n.weather != old:
		n.events.append(SimulationEvent.new(Identifiers.EVENT_WEATHER_CHANGED, n.tick, {&"weather": n.weather, &"season": n.season}))

# --- Prototype free-roam systems (still deterministic core commands) ---
# Sprinting / steep climbing accrues fatigue through the core, not the HUD.
func exert(state, points: int):
	if points <= 0 or state.active_route_id != &"":
		return state
	var n = state.clone()
	n.fatigue = mini(20, n.fatigue + points)
	n.events.append(SimulationEvent.new(Identifiers.EVENT_EXERTED, n.tick, {&"fatigue": n.fatigue}))
	return n

func collect_provisions(state, amount: int):
	if amount <= 0 or state.active_route_id != &"":
		return state
	var n = state.clone()
	n.provisions = mini(24, n.provisions + amount)
	n.events.append(SimulationEvent.new(Identifiers.EVENT_CACHE_COLLECTED, n.tick, {&"provisions": n.provisions}))
	return n

# Walking into a hub on foot syncs the core location (fast-travel origin).
func arrive_at(state, hub_id: StringName):
	if state.active_route_id != &"" or state.current_location_id == hub_id:
		return state
	var n = state.clone()
	n.current_location_id = hub_id
	n.events.append(SimulationEvent.new(Identifiers.EVENT_ARRIVED_ON_FOOT, n.tick, {&"destination_id": hub_id}))
	return n

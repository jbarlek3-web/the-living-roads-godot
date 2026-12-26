# travel_simulation_tests.gd
extends RefCounted

const Identifiers = preload("res://scripts/core/identifiers.gd")
const RouteDefinition = preload("res://scripts/core/route_definition.gd")
const TravelState = preload("res://scripts/core/travel_state.gd")
const TravelSimulation = preload("res://scripts/core/travel_simulation.gd")

func run_tests():
	var tests = [
		"test_valid_travel_start",
		"test_insufficient_provisions",
		"test_travel_completion",
		"test_weather_block",
		"test_rest_and_resupply",
		"test_save_roundtrip",
		"test_catalog_bidirectional",
		"test_slope_speed_and_block",
		"test_route_cost_weather",
		"test_objective_loop",
		"test_exert_collect_arrive"
	]
	
	var passed = 0
	for test in tests:
		if call(test):
			passed += 1
			print("[PASS] %s" % test)
		else:
			print("[FAIL] %s" % test)
			
	return passed == tests.size()

func _get_mock_routes():
	var r = RouteDefinition.new()
	r.route_id = &"test_route"
	r.origin_id = &"A"
	r.destination_id = &"B"
	r.duration_ticks = 2
	r.provision_cost = 5
	r.fatigue_cost = 2
	return [r]

func test_valid_travel_start():
	var sim = TravelSimulation.new(_get_mock_routes())
	var state = TravelState.new()
	state.current_location_id = &"A"
	state.provisions = 10
	
	var next = sim.validate_and_apply(state, &"cmd1", &"test_route")
	return next.active_route_id == &"test_route" and next.provisions == 5

func test_insufficient_provisions():
	var sim = TravelSimulation.new(_get_mock_routes())
	var state = TravelState.new()
	state.current_location_id = &"A"
	state.provisions = 2
	
	var next = sim.validate_and_apply(state, &"cmd2", &"test_route")
	return next.active_route_id == &"" and next.events.size() > 0 and next.events[-1].payload.reason == &"insufficient_provisions"

func test_travel_completion():
	var sim = TravelSimulation.new(_get_mock_routes())
	var state = TravelState.new()
	state.current_location_id = &"A"
	state.provisions = 10
	
	var s1 = sim.validate_and_apply(state, &"cmd3", &"test_route")
	var s2 = sim.advance_tick(s1)
	var s3 = sim.advance_tick(s2)
	
	return s3.current_location_id == &"B" and s3.active_route_id == &""

func test_weather_block():
	var sim = TravelSimulation.new(_get_mock_routes())
	var state = TravelState.new()
	state.current_location_id = &"A"
	state.provisions = 10
	
	var s1 = sim.validate_and_apply(state, &"cmd4", &"test_route")
	s1.weather = Identifiers.WEATHER_BLOCKED # Manually force block
	
	var s2 = sim.advance_tick(s1)
	return s2.active_route_id == &"test_route" and s2.progress_ticks == 0 and s2.events[-1].kind == Identifiers.EVENT_TRAVEL_PAUSED

func test_rest_and_resupply():
	var sim = TravelSimulation.new(_get_mock_routes())
	var state = TravelState.new(); state.current_location_id = &"A"
	state.provisions = 4; state.fatigue = 12
	var s1 = sim.rest(state)
	var s2 = sim.resupply(s1)
	return s1.fatigue == 6 and s2.provisions == 12

func test_save_roundtrip():
	var state = TravelState.new(); state.current_location_id = &"B"
	state.provisions = 7; state.fatigue = 5; state.tick = 9
	state.completed_route_ids[&"test_route"] = true
	var back = TravelState.from_dict(state.to_dict())
	return back.current_location_id == &"B" and back.provisions == 7 and back.tick == 9 and back.completed_route_ids.has(&"test_route")

func test_catalog_bidirectional():
	var routes = load("res://data/scenario_catalog.gd").get_routes()
	var ids = routes.map(func(r): return str(r.route_id))
	return routes.size() == 4 and ids.has("m_to_n") and ids.has("a_to_m")

const TerrainCost = preload("res://scripts/core/terrain_cost.gd")
const ObjectiveState = preload("res://scripts/core/objective_state.gd")

func test_slope_speed_and_block():
	var flat := TerrainCost.move_speed(Vector2.ZERO, Vector2(0, 1), false)
	var uphill := TerrainCost.move_speed(Vector2(0, 0.4), Vector2(0, 1), false)
	var downhill := TerrainCost.move_speed(Vector2(0, -0.05), Vector2(0, 1), false)
	var sprint := TerrainCost.move_speed(Vector2.ZERO, Vector2(0, 1), true)
	var steep := Vector2(0, 1.4) # ~54 degrees
	return flat == TerrainCost.BASE_WALK_SPEED and uphill < flat * 0.6 \
		and downhill > flat and sprint > flat \
		and TerrainCost.is_blocked(steep, Vector2(0, 1)) \
		and not TerrainCost.is_blocked(steep, Vector2(0, -1)) \
		and TerrainCost.move_speed(steep, Vector2(0, 1), false) == 0.0 \
		and absf(TerrainCost.speed_factor(0.2) - 0.59) < 0.01 and absf(TerrainCost.speed_factor(-0.08) - 1.05) < 0.01 and absf(TerrainCost.stamina_drain(0.2, true) - 13.5) < 0.01 and TerrainCost.stamina_drain(0.0, false) == 0.0 \
		and TerrainCost.slope_degrees(Vector2(1, 0)) > 44.9

func test_route_cost_weather():
	var leg1 = TerrainCost.route_cost(171.0, 2.0, 0.0, "clear")
	var leg2 = TerrainCost.route_cost(174.0, 11.0, 0.0, "clear")
	var storm = TerrainCost.route_cost(174.0, 11.0, 0.0, "storm")
	return absf(leg1.cost - 4.1) < 0.15 and absf(leg2.cost - 7.3) < 0.15 \
		and absf(storm.cost - 9.9) < 0.2 and leg2.cost > leg1.cost

func test_objective_loop():
	var o = ObjectiveState.new()
	if o.collect(&"bogus"): return false
	o.reach_hub(&"andean_roads") # early visit must not complete
	if o.completed: return false
	for id in ObjectiveState.CACHE_IDS:
		if not o.collect(id): return false
	if o.collect(ObjectiveState.CACHE_IDS[0]): return false # no double-collect
	if o.completed: return false # still needs crossroads + final arrival
	o.elapsed_sec = 754.0
	o.reach_hub(&"mesoamerican_crossroads")
	o.reach_hub(&"andean_roads")
	var back = ObjectiveState.from_dict(o.to_dict())
	return o.completed and o.cache_count() == 3 and o.completion_sec == 754.0 \
		and ObjectiveState.format_time(754.0) == "12:34" \
		and back.completed and back.cache_count() == 3 and back.completion_sec == 754.0

func test_exert_collect_arrive():
	var sim = TravelSimulation.new(_get_mock_routes())
	var state = TravelState.new(); state.current_location_id = &"A"
	state.provisions = 10; state.fatigue = 3
	var s1 = sim.exert(state, 2)
	var s2 = sim.collect_provisions(s1, 3)
	var s3 = sim.arrive_at(s2, &"B")
	var s4 = sim.arrive_at(s3, &"B") # no-op, same hub
	return s1.fatigue == 5 and state.fatigue == 3 and s2.provisions == 13 \
		and s3.current_location_id == &"B" and s4.events.size() == s3.events.size()

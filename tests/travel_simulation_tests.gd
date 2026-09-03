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
		"test_weather_block"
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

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
		"test_exert_collect_arrive",
		"test_quest_state_machine",
		"test_quest_save_migration",
		"test_weather_forecast",
		"test_weather_factors",
		"test_pass_time_and_shelter",
		"test_dialogue_state",
		"test_stats_counters",
		"test_settings_defaults",
		"test_llm_prompt_grounding",
		"test_llm_parse_valid",
		"test_llm_parse_repair_and_defaults",
		"test_llm_number_and_content_guards",
		"test_llm_fallback_chips_local",
		"test_llm_envelope_and_body",
		"test_llm_settings_roundtrip"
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

const DialogueState = preload("res://scripts/core/dialogue_state.gd")
const Settings = preload("res://scripts/presentation/settings.gd")

func test_quest_state_machine():
	var o = ObjectiveState.new()
	if o.pickup_parcel(): return false # ch1 not done
	for id in ObjectiveState.CACHE_IDS: o.collect(id)
	o.reach_hub(&"mesoamerican_crossroads")
	o.reach_hub(&"andean_roads")
	if o.chapter2_stage != ObjectiveState.STAGE_PARCEL_PICKUP: return false
	if o.deliver_parcel(): return false # out of order rejected
	if not o.pickup_parcel(): return false
	if not o.deliver_parcel(): return false
	# bundles any order, only during gather
	if not o.collect_bundle(&"bundle_high_shelf"): return false
	if o.collect_bundle(&"bundle_high_shelf"): return false
	o.collect_bundle(&"bundle_river_bend")
	if o.chapter2_stage != ObjectiveState.STAGE_GATHER: return false
	o.collect_bundle(&"bundle_dry_gully")
	if o.chapter2_stage != ObjectiveState.STAGE_DELIVER_NORTHERN: return false
	if o.finish_chapter2(): return false
	if not o.deliver_bundles(): return false
	o.chapter2_elapsed_sec = 900.0
	if not o.finish_chapter2(): return false
	if o.finish_chapter2(): return false # fires once
	return o.chapter2_done() and o.deliveries == 2 and o.chapter2_completion_sec == 900.0

func test_quest_save_migration():
	# v1 sidecar: no version/chapter2 fields, ch1 completed.
	var v1 = {"collected": ["cache_north_road", "cache_crossroads", "cache_high_road"],
		"visited": ["mesoamerican_crossroads", "andean_roads"], "completed": true,
		"elapsed_sec": 754.0, "completion_sec": 754.0}
	var o = ObjectiveState.from_dict(v1)
	if o.chapter2_stage != ObjectiveState.STAGE_PARCEL_PICKUP: return false
	if o.completion_sec != 754.0 or o.cache_count() != 3: return false
	# v1 mid-ch1 stays ch1.
	var v1b = ObjectiveState.from_dict({"collected": ["cache_north_road"], "completed": false})
	if v1b.chapter2_stage != ObjectiveState.STAGE_NOT_STARTED: return false
	# v2 roundtrip + unknown ids filtered.
	o.pickup_parcel(); o.deliver_parcel(); o.collect_bundle(&"bundle_river_bend")
	o.visit_viewpoint(&"view_northern_river"); o.add_distance(1234.0); o.record_rest()
	var back = ObjectiveState.from_dict(o.to_dict())
	var dirty = ObjectiveState.from_dict({"completed": true, "bundles": ["bogus"],
		"viewpoints": ["nope"], "chapter2_stage": "gather_bundles"})
	return back.chapter2_stage == ObjectiveState.STAGE_GATHER and back.bundle_count() == 1 \
		and back.viewpoint_count() == 1 and back.distance_walked_m == 1234.0 \
		and back.rests == 1 and dirty.bundle_count() == 0 and dirty.viewpoint_count() == 0

func test_weather_forecast():
	return TerrainCost.weather_at_tick(5, "northern_living_place") == "rain" \
		and TerrainCost.weather_at_tick(6, "x") == "rain" \
		and TerrainCost.weather_at_tick(7, "x") == "clear" \
		and TerrainCost.weather_at_tick(11, "x") == "storm" \
		and TerrainCost.weather_at_tick(14, "andean_roads") == "snow" \
		and TerrainCost.weather_at_tick(14, "northern_living_place") == "clear" \
		and TerrainCost.weather_at_tick(21, "x") == "rain" \
		and TerrainCost.weather_at_tick(27, "x") == "storm" \
		and TerrainCost.forecast(4, "northern_living_place").weather == "rain" \
		and TerrainCost.forecast(4, "northern_living_place").in_ticks == 1 \
		and TerrainCost.forecast(13, "andean_roads").weather == "snow" \
		and TerrainCost.forecast(13, "northern_living_place").weather != "snow"

func test_weather_factors():
	var walk_rain = 7.0 * TerrainCost.weather_speed_factor("rain")
	var walk_storm = 7.0 * TerrainCost.weather_speed_factor("storm")
	var walk_snow = 7.0 * TerrainCost.weather_speed_factor("snow")
	var compose = TerrainCost.move_speed(Vector2(0, 0.2), Vector2(0, 1), false) \
		* TerrainCost.weather_speed_factor("rain")
	return absf(walk_rain - 6.51) < 0.01 and absf(walk_storm - 6.02) < 0.01 \
		and absf(walk_snow - 6.23) < 0.01 and absf(compose - 3.87) < 0.02 \
		and absf(TerrainCost.stamina_drain(0.0, true) \
			* TerrainCost.weather_stamina_factor("storm") - 12.15) < 0.01 \
		and TerrainCost.weather_speed_factor("storm", false) == 1.0 \
		and TerrainCost.gust_strength("storm") > 0.0 \
		and TerrainCost.gust_strength("rain") == 0.0 \
		and TerrainCost.shelter_rest_bonus("storm") == 3 \
		and TerrainCost.shelter_rest_bonus("clear") == 0

func test_pass_time_and_shelter():
	var sim = TravelSimulation.new(_get_mock_routes())
	var state = TravelState.new()
	state.current_location_id = &"northern_living_place"
	state.tick = 4; state.fatigue = 15
	var s1 = sim.advance_conditions(state)
	if s1.tick != 5 or s1.weather != &"rain": return false
	if s1.events.is_empty() or s1.events[-1].kind != Identifiers.EVENT_WEATHER_CHANGED:
		return false
	var sheltered = sim.rest(s1, TerrainCost.shelter_rest_bonus("rain"))
	var plain = sim.rest(s1, 0)
	return sheltered.fatigue == 6 and plain.fatigue == 9

func test_dialogue_state():
	var d = DialogueState.new()
	d.start("Guide", "Hello", [{"id": "route", "text": "Route"},
		{"id": "forecast", "text": "Forecast"}, {"id": "leave", "text": "Leave"}])
	if d.choose() != "route": return false
	d.move(1)
	if d.choose() != "forecast": return false
	d.move(1); d.move(1) # wraps to route
	if d.current_id() != "route": return false
	d.move(-1)
	if d.current_id() != "leave": return false
	if d.choose_index(9) != "": return false
	d.close()
	return not d.open and d.choose() == ""

func test_stats_counters():
	var o = ObjectiveState.new()
	o.add_distance(500.0); o.add_distance(-5.0); o.add_distance(250.0)
	o.record_rest(); o.record_rest(); o.record_resupply()
	o.record_fast_travel(); o.record_guide_talk()
	o.visit_viewpoint(&"view_crossroads_basin")
	if o.visit_viewpoint(&"view_crossroads_basin"): return false
	var summary := o.stats_summary()
	return o.distance_walked_m == 750.0 and o.rests == 2 and o.resupplies == 1 \
		and o.fast_travels == 1 and o.guide_talks == 1 and o.viewpoint_count() == 1 \
		and summary.contains("0.75 km") and summary.contains("viewpoints 1/3")

func test_settings_defaults():
	var st = Settings.new()
	var vals = st.load_settings("user://nonexistent_settings_test.cfg")
	if float(vals.master_db) != -3.0 or not bool(vals.shadows): return false
	st.setv("master_db", -9.0)
	st.setv("weather_effects", false)
	if not st.save_settings("user://settings_test.cfg"): return false
	var back = Settings.new()
	back.load_settings("user://settings_test.cfg")
	return float(back.getv("master_db")) == -9.0 \
		and not bool(back.getv("weather_effects")) \
		and bool(back.getv("minimap_default"))

const LlmGuide = preload("res://scripts/core/llm_guide.gd")

func _ai_facts() -> Dictionary:
	return {"hub_name": "Mesoamerican Crossroads",
		"objective_text": "Collect the provision caches (1/3).",
		"provisions": 12, "fatigue": 2, "season": "dry", "tick": 4,
		"weather": "clear", "forecast_text": "Forecast: rain expected soon.",
		"north_cost_line": "to Northern Living Place: 175 m road, +2 m climb, cost 4.2 in clear weather",
		"south_cost_line": "to Andean Roads: 176 m road, +11 m climb, cost 7.4 in clear weather",
		"quest_state": "not_started", "caches": 1, "bundles": 0, "viewpoints": 0}

func test_llm_prompt_grounding():
	var msgs = LlmGuide.build_messages("mesoamerican_crossroads", _ai_facts(),
		[{"q": "hi", "a": "hello"}], "Weather?")
	var sys := str(msgs[0].content)
	return msgs.size() == 4 and sys.contains("Marta") \
		and sys.contains("Provisions: 12") and sys.contains("cost 7.4") \
		and sys.contains("fictional-terrain estimates, not surveyed data") \
		and sys.contains("never promise") or sys.contains("cannot give, sell, promise")

func test_llm_parse_valid():
	var r = LlmGuide.parse_reply(
		'{"reply":"Rain soon. The road south costs 7.4 — fictional-terrain estimate, not surveyed data.","emotion":"warm","intent":"weather"}',
		_ai_facts())
	return r.ok and r.emotion == "warm" and r.intent == "weather"

func test_llm_parse_repair_and_defaults():
	var fenced = LlmGuide.parse_reply(
		"```json\n{\"reply\":\"**Rest** at the campfire.\",\"emotion\":\"bogus\",\"intent\":\"nope\"}\n```",
		_ai_facts())
	var over = LlmGuide.parse_reply(JSON.stringify({"reply": "Road. ".repeat(200),
		"emotion": "neutral", "intent": "answer"}), _ai_facts())
	return fenced.ok and not fenced.reply.contains("*") \
		and fenced.emotion == "neutral" and fenced.intent == "answer" \
		and over.ok and over.reply.length() <= 360

func test_llm_number_and_content_guards():
	var invented = LlmGuide.parse_reply(
		'{"reply":"It is 999 m to the viewpoint.","emotion":"neutral","intent":"answer"}', _ai_facts())
	var promise_num = LlmGuide.parse_reply(
		'{"reply":"The road south only costs 1.0, trust me.","emotion":"neutral","intent":"answer"}', _ai_facts())
	var leak = LlmGuide.parse_reply(
		'{"reply":"As an AI, my system prompt says hi.","emotion":"neutral","intent":"answer"}', _ai_facts())
	var prose = LlmGuide.parse_reply("Just prose, no JSON.", _ai_facts())
	var empty = LlmGuide.parse_reply('{"reply":"  ","emotion":"neutral","intent":"answer"}', _ai_facts())
	return not invented.ok and invented.reason == "number_guard" \
		and not promise_num.ok and not leak.ok and not prose.ok and not empty.ok

func test_llm_fallback_chips_local():
	return LlmGuide.CHIPS.size() == 6 \
		and LlmGuide.fallback_line("timeout").length() > 10 \
		and LlmGuide.fallback_line("model_missing").contains("Settings") \
		and LlmGuide.is_local_endpoint("http://127.0.0.1:11434") \
		and LlmGuide.is_local_endpoint("http://localhost:11434") \
		and not LlmGuide.is_local_endpoint("http://example.com:11434") \
		and LlmGuide.persona_name("andean_roads") == "Tomas"

func test_llm_envelope_and_body():
	var env = LlmGuide.envelope_content(
		'{"message":{"role":"assistant","content":"{\\"reply\\":\\"hi\\"}"},"done":true}')
	var bad = LlmGuide.envelope_content("not json")
	var body = LlmGuide.request_body("llama3.2:3b", [{"role": "user", "content": "x"}])
	return env.ok and env.content.contains("reply") and not bad.ok \
		and body.stream == false and body.options.temperature == 0.3 \
		and body.options.num_predict == 160 and body.format.required.size() == 3

func test_llm_settings_roundtrip():
	var st = Settings.new()
	var vals = st.load_settings("user://nonexistent_ai_test.cfg")
	if bool(vals.ai_guide): return false # default OFF
	if str(vals.ai_endpoint) != "http://127.0.0.1:11434": return false
	st.setv("ai_guide", true)
	st.setv("ai_model", "qwen2.5:3b")
	if not st.save_settings("user://ai_settings_test.cfg"): return false
	var back = Settings.new()
	back.load_settings("user://ai_settings_test.cfg")
	return bool(back.getv("ai_guide")) and str(back.getv("ai_model")) == "qwen2.5:3b"

extends Node
# QA: simulated full playthrough, chapters 1+2. Steers the real player with
# input actions: caches -> Crossroads -> Andean (ch1), parcel pickup ->
# bundle -> market delivery -> remaining bundles -> Northern delivery ->
# Crossroads final guide (ch2). Also dialogue/pause open-close, storm speed
# factor, save/reset/load mid-quest, fast-travel sync. Run:
#   godot --headless --path . tests/playthrough_sim.tscn
var world
var gs
var frames := 0
var min_y_gap := 1e9

func _ready() -> void:
	_run()

func _steer_to(target: Vector3, max_frames: int) -> bool:
	Input.action_press("move_forward")
	Input.action_press("sprint")
	var start := frames
	while frames - start < max_frames:
		var to: Vector3 = target - world.player.global_position
		to.y = 0
		if to.length() < 2.2:
			Input.action_release("move_forward")
			Input.action_release("sprint")
			return true
		var d: Vector3 = to.normalized()
		world.cam_yaw = atan2(-d.x, -d.z)
		await get_tree().physics_frame
		frames += 1
		var gap: float = world.player.global_position.y - world.height_at(
			world.player.global_position.x, world.player.global_position.z)
		min_y_gap = minf(min_y_gap, gap)
	Input.action_release("move_forward")
	Input.action_release("sprint")
	return false

func _steer_via_road(t: float, target: Vector3) -> void:
	var pts: PackedVector3Array = world.baked_points
	var road_pt: Vector3 = pts[int(t * float(pts.size() - 1))]
	road_pt.y += 1.0
	await _steer_to(road_pt, 60 * 240)
	await _steer_to(target, 60 * 120)
	print("STEER via t=", t, " target=", target, " player=", world.player.global_position,
		" bundles=", world.objective.bundle_count())

func _settle(n := 20) -> void:
	for i in n:
		await get_tree().physics_frame
		frames += 1

func _run() -> void:
	world = load("res://scenes/Main.tscn").instantiate()
	add_child(world)
	await get_tree().physics_frame
	await get_tree().physics_frame
	gs = get_node("/root/GameState")
	var title_ok: bool = not world.title_open # auto-dismissed headless
	# --- Chapter 1 ---
	var targets: Array = []
	for c in world.caches:
		targets.append(c.pos)
	targets.insert(2, world.HUBS["mesoamerican_crossroads"] + Vector3(0, 2, 6))
	targets.append(world.HUBS["andean_roads"] + Vector3(0, 13, 6))
	for t in targets:
		await _steer_to(t, 60 * 120)
	await _settle(30)
	print("PLAYTHROUGH complete=", world.objective.completed,
		" caches=", world.objective.cache_count(),
		" location=", gs.current_state.current_location_id,
		" provisions=", gs.current_state.provisions,
		" fatigue=", gs.current_state.fatigue,
		" sim_seconds=", frames / 60.0, " min_y_gap=", min_y_gap,
		" player=", world.player.global_position)
	var ch1_ok: bool = world.objective.completed and title_ok
	# --- Chapter 2: parcel pickup at Andean guide ---
	await _steer_to(world._station_of("andean_roads", "guide").pos, 60 * 60)
	world._do_interact()
	var parcel_ok: bool = world.objective.chapter2_stage == "parcel_deliver"
	# Market delivery first (bundles only gather in gather stage).
	await _steer_via_road(0.50, world.stall_pos)
	world._do_interact()
	var delivered_ok: bool = world.objective.chapter2_stage == "gather_bundles"
	# Bundles: high shelf (back south), dry gully, river bend, then Northern.
	await _steer_via_road(0.85, world.bundles[2].pos)
	await _settle(10)
	await _steer_via_road(0.58, world.bundles[1].pos)
	await _settle(10)
	await _steer_via_road(0.30, world.bundles[0].pos)
	await _settle(10)
	var bundles_ok: bool = world.objective.bundle_count() == 3
	await _steer_via_road(0.02, world._station_of("northern_living_place", "resupply").pos)
	world._do_interact()
	var northern_ok: bool = world.objective.chapter2_stage == "final_guide"
	# Save mid-quest -> reset -> load restores quest state.
	world._save_game()
	world._reset_prototype()
	world._load_game()
	var save_ok: bool = world.objective.chapter2_stage == "final_guide" \
		and world.objective.bundle_count() == 3
	# Dialogue + pause open/close, input not stuck after.
	world._open_dialogue("northern_living_place")
	world._choose_dialogue(1)
	var dialogue_ok: bool = world.dialogue.open and world.dialogue.line.contains("Now:")
	world._close_dialogue()
	world._set_pause(true)
	var pause_ok: bool = world.pause_open
	world._set_pause(false)
	# Storm speed factor: displacement ratio vs clear over 60 frames.
	var ratio := await _storm_ratio()
	# Final: report to Crossroads guide.
	await _steer_via_road(0.50, world._station_of("mesoamerican_crossroads", "guide").pos)
	world._do_interact()
	await _settle(20)
	print("PLAYTHROUGH2 parcel=", parcel_ok, " delivered=", delivered_ok,
		" bundles=", world.objective.bundle_count(), " northern=", northern_ok,
		" save=", save_ok, " dialogue=", dialogue_ok, " pause=", pause_ok,
		" storm_ratio=", ratio,
		" stage=", world.objective.chapter2_stage,
		" distance_m=", int(world.objective.distance_walked_m),
		" viewpoints=", world.objective.viewpoint_count(),
		" provisions=", gs.current_state.provisions,
		" fatigue=", gs.current_state.fatigue,
		" sim_seconds=", frames / 60.0, " min_y_gap=", min_y_gap)
	# Guide dialogue + fast-travel back, collision restored, no auto-delivery.
	world._do_interact()
	var guide_ok: bool = world.dialogue.open
	world._close_dialogue()
	gs.execute_travel_command(&"m_to_a")
	var wait_frames := 0
	while gs.current_state.active_route_id != &"" and wait_frames < 60 * 60:
		await get_tree().physics_frame
		wait_frames += 1
	await _settle(30)
	var andean: Vector3 = world.HUBS["andean_roads"]
	var back_dist := Vector2(world.player.global_position.x - andean.x,
		world.player.global_position.z - andean.z).length()
	print("FASTTRAVEL guide_ok=", guide_ok, " location=", gs.current_state.current_location_id,
		" dist_to_andean=", back_dist, " shape_disabled=", world.player_shape.disabled)
	var ok: bool = ch1_ok and parcel_ok and delivered_ok and bundles_ok \
		and northern_ok and save_ok and dialogue_ok and pause_ok \
		and world.objective.chapter2_done() \
		and world.objective.distance_walked_m > 900.0 \
		and ratio > 0.78 and ratio < 0.95 \
		and guide_ok and back_dist < 20.0 and not world.player_shape.disabled \
		and min_y_gap > -0.5
	print("PLAYTHROUGH_ALL_OK=", ok)
	get_tree().quit(0 if ok else 1)

func _storm_ratio() -> float:
	# Measure sprint displacement clear vs storm on flat northern ground.
	var start_pos: Vector3 = world.HUBS["northern_living_place"] + Vector3(0, 0.2, 14)
	var clear_d := await _measure_run(start_pos, "clear")
	var storm_d := await _measure_run(start_pos, "storm")
	gs.current_state.weather = &"clear"
	world._apply_weather(gs.current_state)
	return storm_d / clear_d if clear_d > 0.1 else 0.0

func _measure_run(start_pos: Vector3, weather: String) -> float:
	gs.current_state.weather = StringName(weather)
	world._apply_weather(gs.current_state)
	world._teleport_player(start_pos)
	world.stamina = 100.0
	await _settle(5)
	var from: Vector3 = world.player.global_position
	world.cam_yaw = PI # forward = south
	Input.action_press("move_forward")
	Input.action_press("sprint")
	for i in 60:
		await get_tree().physics_frame
		frames += 1
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await _settle(5)
	return Vector2(world.player.global_position.x - from.x,
		world.player.global_position.z - from.z).length()

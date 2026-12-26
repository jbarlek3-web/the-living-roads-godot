extends Node
# QA: simulated full playthrough. Steers the real player (WASD-equivalent
# input actions + camera-relative movement) cache -> cache -> crossroads ->
# cache -> andean, proving terrain collision, the road-cliff fix, walk-over
# pickup, hub arrival and objective completion. Run:
#   godot --headless --path . tests/playthrough_sim.tscn
func _ready() -> void:
	_run()

func _run() -> void:
	var world = load("res://scenes/Main.tscn").instantiate()
	add_child(world)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var gs = get_node("/root/GameState")
	var targets: Array = []
	for c in world.caches:
		targets.append(c.pos)
	targets.insert(2, world.HUBS["mesoamerican_crossroads"] + Vector3(0, 2, 6))
	targets.append(world.HUBS["andean_roads"] + Vector3(0, 13, 6))
	Input.action_press("move_forward")
	Input.action_press("sprint")
	var frames := 0
	var ti := 0
	var min_y_gap := 1e9
	while ti < targets.size() and frames < 60 * 180:
		var target: Vector3 = targets[ti]
		var to: Vector3 = target - world.player.global_position
		to.y = 0
		if to.length() < 2.2:
			print("REACHED target ", ti, " at ", world.player.global_position,
				" caches=", world.objective.cache_count(), " t=", frames / 60.0)
			ti += 1
			continue
		var d: Vector3 = to.normalized()
		world.cam_yaw = atan2(-d.x, -d.z) # camera forward == d
		await get_tree().physics_frame
		frames += 1
		var gap: float = world.player.global_position.y - world.height_at(
			world.player.global_position.x, world.player.global_position.z)
		min_y_gap = minf(min_y_gap, gap)
	Input.action_release("move_forward")
	Input.action_release("sprint")
	for i in 30:
		await get_tree().physics_frame
	print("PLAYTHROUGH complete=", world.objective.completed,
		" caches=", world.objective.cache_count(),
		" location=", gs.current_state.current_location_id,
		" provisions=", gs.current_state.provisions,
		" fatigue=", gs.current_state.fatigue,
		" sim_seconds=", frames / 60.0, " min_y_gap=", min_y_gap,
		" player=", world.player.global_position)
	# Interact at the Andean guide signpost, then fast-travel back and confirm
	# free-roam resumes at the Crossroads with collision restored.
	var events_before: int = gs.current_state.events.size()
	world._do_interact()
	var guide_ok: bool = gs.current_state.events.size() > events_before
	gs.execute_travel_command(&"a_to_m")
	var wait_frames := 0
	while gs.current_state.active_route_id != &"" and wait_frames < 60 * 60:
		await get_tree().physics_frame
		wait_frames += 1
	for i in 30:
		await get_tree().physics_frame
	var meso: Vector3 = world.HUBS["mesoamerican_crossroads"]
	var back_dist := Vector2(world.player.global_position.x - meso.x,
		world.player.global_position.z - meso.z).length()
	print("FASTTRAVEL guide_ok=", guide_ok, " location=", gs.current_state.current_location_id,
		" dist_to_crossroads=", back_dist, " shape_disabled=", world.player_shape.disabled)
	get_tree().quit(0 if world.objective.completed and guide_ok and back_dist < 20.0 \
		and not world.player_shape.disabled else 1)

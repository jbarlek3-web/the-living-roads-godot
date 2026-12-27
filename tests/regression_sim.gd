extends Node
# Regression sim (v3.1): Harvey's Windows v3 playtest — "no NPCs, Esc did
# nothing". Covers fresh-profile spawn (NPCs present+visible per hub),
# Esc pause from gameplay with/without GUI focus, title paths, and
# settings reachability. Run:
#   godot --headless --path . tests/regression_sim.tscn
var world
var failures: Array = []

func _check(name: String, ok: bool, detail := "") -> void:
	print("REGRESSION ", name, " ", "PASS" if ok else "FAIL", " ", detail)
	if not ok:
		failures.append(name)

func _esc() -> void:
	# Real input path (SceneTree -> _input -> GUI -> _unhandled_input),
	# not push_input: Harvey's bug lives in that ordering.
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_ESCAPE
	ev.keycode = KEY_ESCAPE
	ev.pressed = true
	Input.parse_input_event(ev)
	var rel := InputEventKey.new()
	rel.physical_keycode = KEY_ESCAPE
	rel.keycode = KEY_ESCAPE
	rel.pressed = false
	Input.parse_input_event(rel)

func _frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame

func _find_button(root: Node, text: String) -> Button:
	for c in root.get_children():
		if c is Button and (c as Button).text == text:
			return c
		var found := _find_button(c, text)
		if found:
			return found
	return null

func _ready() -> void:
	_run()

func _run() -> void:
	world = load("res://scenes/Main.tscn").instantiate()
	add_child(world)
	await _frames(5)
	# --- NPC presence per hub ---
	var per_hub := {}
	var guides := 0
	var invisible := 0
	for npc in world.npcs:
		if npc.get("animal", false):
			continue
		per_hub[npc.hub] = int(per_hub.get(npc.hub, 0)) + 1
		if npc.guide:
			guides += 1
		if not (npc.node as Node3D).visible or (npc.node as Node3D).get_child_count() == 0:
			invisible += 1
	_check("npcs_per_hub", per_hub.size() == 3 and per_hub.values().all(func(v): return v >= 3),
		str(per_hub))
	_check("guides_present", guides == 3, "guides=%d" % guides)
	_check("npcs_visible", invisible == 0, "invisible=%d" % invisible)
	# --- Esc with no GUI focus (gameplay) ---
	world._dismiss_title()
	get_viewport().gui_release_focus()
	await _frames(2)
	_esc()
	await _frames(2)
	_check("esc_opens_pause_no_focus", world.pause_open and world.pause_panel.visible)
	_esc()
	await _frames(2)
	_check("esc_closes_pause_no_focus", not world.pause_open)
	# --- Esc after clicking a HUD button (button keeps focus) ---
	var rest_btn := _find_button(world, "Rest")
	_check("hud_rest_button_found", rest_btn != null)
	if rest_btn:
		rest_btn.grab_focus()
		await _frames(2)
		_esc()
		await _frames(2)
		_check("esc_opens_pause_button_focus", world.pause_open,
			"focus=%s" % str(get_viewport().gui_get_focus_owner()))
		if world.pause_open:
			_esc()
			await _frames(2)
			_check("esc_closes_pause_button_focus", not world.pause_open)
		get_viewport().gui_release_focus()
	# --- Title path: show title, click Continue (focus), Esc ---
	world._show_title(true)
	await _frames(2)
	var cont := _find_button(world, "Continue")
	_check("title_continue_found", cont != null and world.title_open)
	if cont:
		cont.grab_focus()
		cont.pressed.emit()
		await _frames(2)
		_check("title_dismissed_by_continue", not world.title_open)
		_esc()
		await _frames(2)
		_check("esc_opens_pause_after_title_click", world.pause_open,
			"focus=%s" % str(get_viewport().gui_get_focus_owner()))
		if world.pause_open:
			_esc()
			await _frames(2)
		get_viewport().gui_release_focus()
	# --- Settings reachable: pause panel contains AI toggle + test btn ---
	world._set_pause(true)
	await _frames(2)
	var ai_toggle := _find_button(world, "Ask guides freely via Ollama (off = authored only)")
	var test_btn := _find_button(world, "Test connection")
	_check("ai_settings_in_pause", ai_toggle != null and test_btn != null,
		"toggle=%s test=%s" % [str(ai_toggle != null), str(test_btn != null)])
	world._set_pause(false)
	# --- Continue with v2-era save + sidecar + settings (Harvey's path) ---
	var sf := FileAccess.open("user://living_roads_save.json", FileAccess.WRITE)
	sf.store_string(JSON.stringify({
		"current_location_id": "mesoamerican_crossroads", "active_route_id": "",
		"progress_ticks": 0, "provisions": 14, "fatigue": 4, "season": "dry",
		"weather": "rain", "tick": 9, "completed_route_ids": ["n_to_m"]}))
	sf.close()
	var of := FileAccess.open("user://living_roads_objective.json", FileAccess.WRITE)
	of.store_string(JSON.stringify({
		"version": 2, "collected": ["cache_north_road", "cache_crossroads"],
		"visited": ["northern_living_place", "mesoamerican_crossroads"],
		"completed": false, "elapsed_sec": 420.0, "completion_sec": -1.0,
		"chapter2_stage": "not_started", "bundles": [], "viewpoints": [],
		"chapter2_elapsed_sec": 0.0, "chapter2_completion_sec": -1.0,
		"distance_walked_m": 640.0, "deliveries": 0, "rests": 1,
		"resupplies": 1, "fast_travels": 0, "guide_talks": 2}))
	of.close()
	var cfg := ConfigFile.new()
	cfg.set_value("settings", "master_db", -3.0)
	cfg.set_value("settings", "cam_sensitivity", 1.0)
	cfg.set_value("settings", "shadows", true)
	cfg.set_value("settings", "minimap_default", true)
	cfg.save("user://living_roads_settings.cfg")
	world.settings.load_settings()
	world._show_title(true)
	await _frames(2)
	var cont2 := _find_button(world, "Continue")
	if cont2:
		cont2.grab_focus()
		cont2.pressed.emit()
		await _frames(3)
	_check("continue_v2_save_dismisses_title", not world.title_open,
		"title_open=%s loc=%s" % [str(world.title_open),
			str(get_node("/root/GameState").current_state.current_location_id)])
	_check("continue_v2_save_npcs_present", world.npcs.size() >= 13,
		"npcs=%d" % world.npcs.size())
	get_viewport().gui_release_focus()
	_esc()
	await _frames(2)
	_check("esc_after_continue_v2_save", world.pause_open and world.pause_panel.visible,
		"focus=%s" % str(get_viewport().gui_get_focus_owner()))
	if world.pause_open:
		_esc()
		await _frames(2)
	# --- New Journey contrast ---
	world._show_title(true)
	await _frames(2)
	var new_btn := _find_button(world, "New Journey")
	if new_btn:
		new_btn.grab_focus()
		new_btn.pressed.emit()
		await _frames(3)
	_check("new_journey_dismisses_title", not world.title_open)
	_esc()
	await _frames(2)
	_check("esc_after_new_journey", world.pause_open)
	if world.pause_open:
		_esc()
		await _frames(2)
	# --- Esc on title must reach settings (README says Esc > Settings) ---
	world._show_title(true)
	await _frames(2)
	_esc()
	await _frames(3)
	_check("esc_on_title_opens_settings", world.pause_open and world.pause_panel.visible,
		"title_open=%s pause_open=%s" % [str(world.title_open), str(world.pause_open)])
	if world.pause_open:
		_esc()
		await _frames(2)
	# --- Esc with a settings LineEdit focused must still close pause ---
	world._set_pause(true)
	await _frames(2)
	var endpoint_edit: LineEdit = null
	var stack: Array = [world.pause_panel]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is LineEdit and (n as LineEdit).text.begins_with("http"):
			endpoint_edit = n
		for c in n.get_children():
			stack.append(c)
	_check("endpoint_lineedit_found", endpoint_edit != null)
	if endpoint_edit:
		endpoint_edit.grab_focus()
		await _frames(2)
		_esc()
		await _frames(3)
		_check("esc_closes_pause_lineedit_focus", not world.pause_open,
			"focus=%s" % str(get_viewport().gui_get_focus_owner()))
	if world.pause_open:
		world._set_pause(false)
	# --- Guide name labels exist (NPCs identifiable at spawn) ---
	var guide_labels := 0
	for npc in world.npcs:
		if npc.guide and (npc.node as Node3D).find_child("GuideLabel", false, false):
			guide_labels += 1
	_check("guide_name_labels", guide_labels == 3, "labels=%d" % guide_labels)
	# --- Continue resets camera heading (title orbit not inherited) ---
	world._show_title(true)
	world.cam_yaw = 0.7
	await _frames(2)
	var cont3 := _find_button(world, "Continue")
	if cont3:
		cont3.pressed.emit()
		await _frames(2)
	_check("continue_resets_camera", absf(world.cam_yaw - PI) < 0.01,
		"cam_yaw=%f" % world.cam_yaw)
	# --- Invalid-location save: fallback, no origin error, Esc works ---
	var bf := FileAccess.open("user://living_roads_save.json", FileAccess.WRITE)
	bf.store_string(JSON.stringify({"current_location_id": "nowhere_land",
		"active_route_id": "", "provisions": 5, "fatigue": 1, "tick": 3}))
	bf.close()
	world._show_title(true)
	await _frames(2)
	var cont4 := _find_button(world, "Continue")
	if cont4:
		cont4.pressed.emit()
		await _frames(3)
	var gs2 = get_node("/root/GameState")
	_check("invalid_save_location_fallback",
		str(gs2.current_state.current_location_id) == "northern_living_place"
		and not world.title_open
		and world.player.global_position.distance_to(Vector3(2.5, 0, -143)) < 6.0,
		"loc=%s player=%s" % [str(gs2.current_state.current_location_id),
			str(world.player.global_position)])
	_esc()
	await _frames(2)
	_check("esc_after_invalid_save_continue", world.pause_open)
	# --- Pause panel scrollable (small-window safety) ---
	var has_scroll := false
	var st2: Array = [world.pause_panel]
	while not st2.is_empty():
		var n2: Node = st2.pop_back()
		if n2 is ScrollContainer:
			has_scroll = true
		for c2 in n2.get_children():
			st2.append(c2)
	_check("pause_panel_scrollable", has_scroll)
	if world.pause_open:
		_esc()
		await _frames(2)
	print("REGRESSION_RESULT failures=", failures.size(), " ", failures)
	get_tree().quit(1 if failures.size() > 0 else 0)

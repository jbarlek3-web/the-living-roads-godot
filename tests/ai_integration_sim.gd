extends Node
# QA: local-LLM guide integration against tests/mock_ollama.py.
#   python3 tests/mock_ollama.py --port 11435 --mode ok &
#   godot --headless --path . tests/ai_integration_sim.tscn -- --ai-mode=ok
# Modes: ok markdown oversize offschema empty error500 dead model_missing
#        slow (delay>8s timeout) slowcancel
var world
var gs
var mode := "ok"
var endpoint := "http://127.0.0.1:11435"

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ai-mode="):
			mode = a.trim_prefix("--ai-mode=")
		if a.begins_with("--ai-endpoint="):
			endpoint = a.trim_prefix("--ai-endpoint=")
	_run()

func _snapshot() -> String:
	var st = gs.current_state
	return JSON.stringify({"prov": st.provisions, "fat": st.fatigue,
		"tick": st.tick, "loc": str(st.current_location_id),
		"stage": world.objective.chapter2_stage,
		"caches": world.objective.cache_count(),
		"bundles": world.objective.bundle_count()})

func _run() -> void:
	world = load("res://scenes/Main.tscn").instantiate()
	add_child(world)
	await get_tree().physics_frame
	await get_tree().physics_frame
	gs = get_node("/root/GameState")
	world.settings.setv("ai_guide", true)
	if mode == "dead":
		endpoint = endpoint.replace("11435", "11499")
	if mode == "model_missing":
		endpoint += "/nope"
	world.settings.setv("ai_endpoint", endpoint)
	world.settings.setv("ai_model", "llama3.2:3b")
	world._open_dialogue("mesoamerican_crossroads")
	var before := _snapshot()
	world._show_ai_ask()
	world._ask_ai("What weather should I expect?")
	if mode == "slowcancel":
		await get_tree().create_timer(0.6).timeout
		var ev := InputEventAction.new()
		ev.action = "pause_game"
		ev.pressed = true
		world._unhandled_input(ev)
		var line_after_cancel: String = world.dialogue.line
		await get_tree().create_timer(1.5).timeout
		var okc: bool = not world.ai_pending \
			and world.dialogue.line == line_after_cancel \
			and _snapshot() == before
		print("AI_INTEGRATION mode=", mode, " ok=", okc, " line=", world.dialogue.line)
		get_tree().quit(0 if okc else 1)
		return
	var waited := 0.0
	while world.ai_pending and waited < 25.0:
		await get_tree().create_timer(0.2).timeout
		waited += 0.2
	var line: String = world.dialogue.line
	var core_same: bool = _snapshot() == before
	var fallback: bool = line.contains("fogged") or line.contains("wind took") \
		or line.contains("tangled") or line.contains("say that plainer") \
		or line.contains("haven't the words") or line.contains("quiet in my head") \
		or line.contains("wandered off")
	var ok := false
	match mode:
		"ok", "markdown":
			ok = not fallback and line.length() > 10 and core_same \
				and world.ai_history.get("mesoamerican_crossroads", []).size() == 1
		"oversize":
			ok = line.length() <= 360 and core_same
		"offschema", "empty", "error500", "dead", "model_missing", "slow":
			ok = fallback and core_same and world.dialogue.open
	print("AI_INTEGRATION mode=", mode, " ok=", ok, " waited=", waited,
		" core_same=", core_same, " line=", line)
	world._close_dialogue()
	get_tree().quit(0 if ok else 1)

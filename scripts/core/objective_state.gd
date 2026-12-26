extends RefCounted
# Pure objective-loop state for the playable prototype (headless-testable).
# Loop: collect 3 provision caches along the road, reach the Mesoamerican
# Crossroads, then reach the Andean Roads. Hubs may be visited in any order;
# completion needs all caches + Crossroads visited + standing at Andean Roads.

const CACHE_IDS := [&"cache_north_road", &"cache_crossroads", &"cache_high_road"]
const CROSSROADS := &"mesoamerican_crossroads"
const ANDEAN := &"andean_roads"

var collected: Dictionary = {} # StringName -> bool
var visited: Dictionary = {} # StringName -> bool
var completed := false
var elapsed_sec := 0.0
var completion_sec := -1.0

func collect(cache_id: StringName) -> bool:
	if not CACHE_IDS.has(cache_id) or collected.has(cache_id):
		return false
	collected[cache_id] = true
	return true

func cache_count() -> int:
	return collected.size()

func caches_done() -> bool:
	return collected.size() >= CACHE_IDS.size()

# Returns true the first time a hub is reached; may complete the loop.
func reach_hub(hub_id: StringName) -> bool:
	var first := not visited.has(hub_id)
	visited[hub_id] = true
	if not completed and caches_done() and visited.has(CROSSROADS) and hub_id == ANDEAN:
		completed = true
		completion_sec = elapsed_sec
	return first

func objective_text() -> String:
	if completed:
		return "Journey complete in %s — the road is yours. Free-roam or Reset to run it again." % format_time(completion_sec)
	if not caches_done():
		return "Collect the provision caches along the road south (%d/3). Follow the gold markers / minimap diamonds." % cache_count()
	if not visited.has(CROSSROADS):
		return "Caches gathered (3/3). Reach the Mesoamerican Crossroads, then continue south."
	return "Caches gathered (3/3), Crossroads reached. Climb to the Andean Roads to finish."

static func format_time(sec: float) -> String:
	if sec < 0.0:
		return "--:--"
	var s := int(sec)
	return "%d:%02d" % [s / 60, s % 60]

func to_dict() -> Dictionary:
	return {
		"collected": collected.keys().map(func(k): return str(k)),
		"visited": visited.keys().map(func(k): return str(k)),
		"completed": completed,
		"elapsed_sec": elapsed_sec,
		"completion_sec": completion_sec,
	}

static func from_dict(d: Dictionary):
	var o = load("res://scripts/core/objective_state.gd").new()
	for k in d.get("collected", []):
		if CACHE_IDS.has(StringName(k)):
			o.collected[StringName(k)] = true
	for k in d.get("visited", []):
		o.visited[StringName(k)] = true
	o.completed = bool(d.get("completed", false))
	o.elapsed_sec = float(d.get("elapsed_sec", 0.0))
	o.completion_sec = float(d.get("completion_sec", -1.0))
	return o

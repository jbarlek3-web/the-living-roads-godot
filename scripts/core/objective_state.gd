extends RefCounted
# Pure objective/quest state (headless-testable).
# Chapter 1: collect 3 provision caches, reach Crossroads, then Andean Roads.
# Chapter 2 "The Return Road": parcel Andean -> Crossroads market, gather 3
# supply bundles off-road, deliver to Northern, report to Crossroads guide.
# Optional viewpoints + journey stats. Save format v2; v1 dicts migrate.

const CACHE_IDS := [&"cache_north_road", &"cache_crossroads", &"cache_high_road"]
const BUNDLE_IDS := [&"bundle_river_bend", &"bundle_dry_gully", &"bundle_high_shelf"]
const VIEWPOINT_IDS := [&"view_northern_river", &"view_crossroads_basin", &"view_andean_climb"]
const CROSSROADS := &"mesoamerican_crossroads"
const ANDEAN := &"andean_roads"
const NORTHERN := &"northern_living_place"

const STAGE_NOT_STARTED := "not_started"
const STAGE_PARCEL_PICKUP := "parcel_pickup"
const STAGE_PARCEL_DELIVER := "parcel_deliver"
const STAGE_GATHER := "gather_bundles"
const STAGE_DELIVER_NORTHERN := "deliver_northern"
const STAGE_FINAL_GUIDE := "final_guide"
const STAGE_COMPLETE := "chapter2_complete"

var collected: Dictionary = {}
var visited: Dictionary = {}
var completed := false
var elapsed_sec := 0.0
var completion_sec := -1.0
var chapter2_stage := STAGE_NOT_STARTED
var bundles: Dictionary = {}
var viewpoints: Dictionary = {}
var chapter2_elapsed_sec := 0.0
var chapter2_completion_sec := -1.0
var distance_walked_m := 0.0
var deliveries := 0
var rests := 0
var resupplies := 0
var fast_travels := 0
var guide_talks := 0

func collect(cache_id: StringName) -> bool:
	if not CACHE_IDS.has(cache_id) or collected.has(cache_id):
		return false
	collected[cache_id] = true
	return true

func cache_count() -> int:
	return collected.size()

func caches_done() -> bool:
	return collected.size() >= CACHE_IDS.size()

func reach_hub(hub_id: StringName) -> bool:
	var first := not visited.has(hub_id)
	visited[hub_id] = true
	if not completed and caches_done() and visited.has(CROSSROADS) and hub_id == ANDEAN:
		completed = true
		completion_sec = elapsed_sec
		if chapter2_stage == STAGE_NOT_STARTED:
			chapter2_stage = STAGE_PARCEL_PICKUP
	return first

func start_chapter2() -> bool:
	if completed and chapter2_stage == STAGE_NOT_STARTED:
		chapter2_stage = STAGE_PARCEL_PICKUP
		return true
	return false

func pickup_parcel() -> bool:
	if chapter2_stage != STAGE_PARCEL_PICKUP:
		return false
	chapter2_stage = STAGE_PARCEL_DELIVER
	return true

func deliver_parcel() -> bool:
	if chapter2_stage != STAGE_PARCEL_DELIVER:
		return false
	chapter2_stage = STAGE_GATHER
	deliveries += 1
	return true

func collect_bundle(bundle_id: StringName) -> bool:
	if chapter2_stage != STAGE_GATHER:
		return false
	if not BUNDLE_IDS.has(bundle_id) or bundles.has(bundle_id):
		return false
	bundles[bundle_id] = true
	if bundles.size() >= BUNDLE_IDS.size():
		chapter2_stage = STAGE_DELIVER_NORTHERN
	return true

func bundle_count() -> int:
	return bundles.size()

func deliver_bundles() -> bool:
	if chapter2_stage != STAGE_DELIVER_NORTHERN:
		return false
	chapter2_stage = STAGE_FINAL_GUIDE
	deliveries += 1
	return true

func finish_chapter2() -> bool:
	if chapter2_stage != STAGE_FINAL_GUIDE:
		return false
	chapter2_stage = STAGE_COMPLETE
	chapter2_completion_sec = chapter2_elapsed_sec
	return true

func chapter2_done() -> bool:
	return chapter2_stage == STAGE_COMPLETE

func visit_viewpoint(view_id: StringName) -> bool:
	if not VIEWPOINT_IDS.has(view_id) or viewpoints.has(view_id):
		return false
	viewpoints[view_id] = true
	return true

func viewpoint_count() -> int:
	return viewpoints.size()

func record_rest() -> void:
	rests += 1

func record_resupply() -> void:
	resupplies += 1

func record_fast_travel() -> void:
	fast_travels += 1

func record_guide_talk() -> void:
	guide_talks += 1

func add_distance(m: float) -> void:
	if m > 0.0:
		distance_walked_m += m

func stats_summary() -> String:
	return "Walked %.2f km · caches %d/3 · deliveries %d · rests %d · viewpoints %d/3" % [
		distance_walked_m / 1000.0, cache_count(), deliveries, rests, viewpoint_count()]

func objective_text() -> String:
	if not completed:
		if not caches_done():
			return "Collect the provision caches along the road south (%d/3). Follow the gold markers / minimap diamonds." % cache_count()
		if not visited.has(CROSSROADS):
			return "Caches gathered (3/3). Reach the Mesoamerican Crossroads, then continue south."
		return "Caches gathered (3/3), Crossroads reached. Climb to the Andean Roads to finish."
	match chapter2_stage:
		STAGE_PARCEL_PICKUP:
			return "Chapter 2 — The Return Road: collect the parcel from the Andean guide."
		STAGE_PARCEL_DELIVER:
			return "Chapter 2: carry the parcel north to the Crossroads market stall."
		STAGE_GATHER:
			return "Chapter 2: gather the supply bundles off the road (%d/3). Follow the side trails / minimap squares." % bundle_count()
		STAGE_DELIVER_NORTHERN:
			return "Chapter 2: bundles gathered (3/3). Deliver them to the Northern Living Place crates."
		STAGE_FINAL_GUIDE:
			return "Chapter 2: return south and report to the Crossroads guide."
		STAGE_COMPLETE:
			return "The Return Road complete in %s. %s Free-roam or Reset to run it again." % [
				format_time(chapter2_completion_sec), stats_summary()]
	return "Journey complete in %s — the road is yours." % format_time(completion_sec)

static func format_time(sec: float) -> String:
	if sec < 0.0:
		return "--:--"
	var s := int(sec)
	return "%d:%02d" % [s / 60, s % 60]

func to_dict() -> Dictionary:
	return {
		"version": 2,
		"collected": collected.keys().map(func(k): return str(k)),
		"visited": visited.keys().map(func(k): return str(k)),
		"completed": completed,
		"elapsed_sec": elapsed_sec,
		"completion_sec": completion_sec,
		"chapter2_stage": chapter2_stage,
		"bundles": bundles.keys().map(func(k): return str(k)),
		"viewpoints": viewpoints.keys().map(func(k): return str(k)),
		"chapter2_elapsed_sec": chapter2_elapsed_sec,
		"chapter2_completion_sec": chapter2_completion_sec,
		"distance_walked_m": distance_walked_m,
		"deliveries": deliveries,
		"rests": rests,
		"resupplies": resupplies,
		"fast_travels": fast_travels,
		"guide_talks": guide_talks,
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
	o.chapter2_stage = str(d.get("chapter2_stage", STAGE_NOT_STARTED))
	for k in d.get("bundles", []):
		if BUNDLE_IDS.has(StringName(k)):
			o.bundles[StringName(k)] = true
	for k in d.get("viewpoints", []):
		if VIEWPOINT_IDS.has(StringName(k)):
			o.viewpoints[StringName(k)] = true
	o.chapter2_elapsed_sec = float(d.get("chapter2_elapsed_sec", 0.0))
	o.chapter2_completion_sec = float(d.get("chapter2_completion_sec", -1.0))
	o.distance_walked_m = float(d.get("distance_walked_m", 0.0))
	o.deliveries = int(d.get("deliveries", 0))
	o.rests = int(d.get("rests", 0))
	o.resupplies = int(d.get("resupplies", 0))
	o.fast_travels = int(d.get("fast_travels", 0))
	o.guide_talks = int(d.get("guide_talks", 0))
	o.start_chapter2()
	return o

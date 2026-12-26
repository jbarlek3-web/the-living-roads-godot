# travel_state.gd
extends RefCounted
# class_name TravelState
const Identifiers = preload("res://scripts/core/identifiers.gd")

var current_location_id: StringName
var active_route_id: StringName = &""
var progress_ticks: int = 0
var provisions: int = 12
var fatigue: int = 2
var season: StringName = Identifiers.SEASON_DRY
var weather: StringName = Identifiers.WEATHER_CLEAR
var tick: int = 0
var completed_route_ids: Dictionary = {} # StringName -> bool
var processed_command_ids: Dictionary = {} # StringName -> bool
var events: Array = []
# var events: Array[SimulationEvent] = []

func clone():
	var new_state = get_script().new()
	new_state.current_location_id = current_location_id
	new_state.active_route_id = active_route_id
	new_state.progress_ticks = progress_ticks
	new_state.provisions = provisions
	new_state.fatigue = fatigue
	new_state.season = season
	new_state.weather = weather
	new_state.tick = tick
	new_state.completed_route_ids = completed_route_ids.duplicate()
	new_state.processed_command_ids = processed_command_ids.duplicate()
	new_state.events = events.duplicate()
	return new_state

func to_dict() -> Dictionary:
	return {
		"current_location_id": str(current_location_id),
		"active_route_id": str(active_route_id),
		"progress_ticks": progress_ticks,
		"provisions": provisions, "fatigue": fatigue,
		"season": str(season), "weather": str(weather), "tick": tick,
		"completed_route_ids": completed_route_ids.keys().map(func(k): return str(k)),
	}

static func from_dict(d: Dictionary):
	var s = load("res://scripts/core/travel_state.gd").new()
	s.current_location_id = StringName(d.get("current_location_id", "northern_living_place"))
	s.active_route_id = StringName(d.get("active_route_id", ""))
	s.progress_ticks = int(d.get("progress_ticks", 0))
	s.provisions = int(d.get("provisions", 12))
	s.fatigue = int(d.get("fatigue", 2))
	s.season = StringName(d.get("season", "dry"))
	s.weather = StringName(d.get("weather", "clear"))
	s.tick = int(d.get("tick", 0))
	for k in d.get("completed_route_ids", []):
		s.completed_route_ids[StringName(k)] = true
	return s

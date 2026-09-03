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

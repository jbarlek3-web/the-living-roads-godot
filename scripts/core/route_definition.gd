# route_definition.gd
extends Resource
# class_name RouteDefinition

@export var route_id: StringName
@export var origin_id: StringName
@export var destination_id: StringName
@export var duration_ticks: int
@export var provision_cost: int
@export var fatigue_cost: int
@export var permitted_seasons: Array[StringName] = [&"dry", &"wet"]
@export var permitted_weather: Array[StringName] = [&"clear", &"storm", &"rain", &"snow"]

func is_available(season, weather):
	return permitted_seasons.has(season) and permitted_weather.has(weather)

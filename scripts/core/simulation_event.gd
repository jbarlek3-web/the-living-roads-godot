# simulation_event.gd
extends RefCounted
# class_name SimulationEvent

var kind: StringName
var tick: int
var payload: Dictionary

func _init(p_kind: StringName, p_tick: int, p_payload: Dictionary = {}):
	kind = p_kind
	tick = p_tick
	payload = p_payload

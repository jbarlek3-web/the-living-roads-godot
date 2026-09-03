# npc_policy.gd
extends RefCounted
# class_name NpcPolicy
const Identifiers = preload("res://scripts/core/identifiers.gd")
const SimulationEvent = preload("res://scripts/core/simulation_event.gd")

func get_proposal(state):
	var action_id: StringName = &"no_action"
	var display_copy: String = ""
	
	if state.active_route_id != &"":
		action_id = &"offer_route_context"
		display_copy = "The road ahead is well-traveled by many who came before us."
	elif state.fatigue > 10:
		action_id = &"offer_rest_reminder"
		display_copy = "The journey has been long. Perhaps a rest is needed before the next path."
	elif state.weather == Identifiers.WEATHER_STORM:
		action_id = &"offer_weather_warning"
		display_copy = "The clouds gather. It may be wise to wait for clearer skies."
	else:
		action_id = &"offer_trade_tip"
		display_copy = "Greetings, traveler. The crossroads are busy today."
		
	return SimulationEvent.new(
		Identifiers.EVENT_NPC_PROPOSAL,
		state.tick,
		{
			&"npc_id": &"guide_01",
			&"action_id": action_id,
			&"display_copy": display_copy
		}
	)

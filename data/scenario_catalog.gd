# scenario_catalog.gd
extends Node

static func get_routes():
	var RouteDefinition = load("res://scripts/core/route_definition.gd")
	var Identifiers = load("res://scripts/core/identifiers.gd")
	var defs = [
		[&"n_to_m", Identifiers.NORTHERN_LIVING_PLACE, Identifiers.MESOAMERICAN_CROSSROADS, 10, 4, 4],
		[&"m_to_n", Identifiers.MESOAMERICAN_CROSSROADS, Identifiers.NORTHERN_LIVING_PLACE, 10, 4, 4],
		[&"m_to_a", Identifiers.MESOAMERICAN_CROSSROADS, Identifiers.ANDEAN_ROADS, 14, 6, 6],
		[&"a_to_m", Identifiers.ANDEAN_ROADS, Identifiers.MESOAMERICAN_CROSSROADS, 14, 6, 6],
	]
	var routes: Array = []
	for d in defs:
		var r = RouteDefinition.new()
		r.route_id = d[0]; r.origin_id = d[1]; r.destination_id = d[2]
		r.duration_ticks = d[3]; r.provision_cost = d[4]; r.fatigue_cost = d[5]
		routes.append(r)
	return routes

static func region_label(id) -> String:
	match str(id):
		"northern_living_place": return "Northern Living Place"
		"mesoamerican_crossroads": return "Mesoamerican Crossroads"
		"andean_roads": return "Andean Roads"
	return str(id).replace("_", " ").capitalize()

# scenario_catalog.gd
extends Node

static func get_routes():
	var RouteDefinition = load("res://scripts/core/route_definition.gd")
	var Identifiers = load("res://scripts/core/identifiers.gd")
	var routes: Array = []
	
	# Northern -> Mesoamerican
	var n_to_m = RouteDefinition.new()
	n_to_m.route_id = &"n_to_m"
	n_to_m.origin_id = Identifiers.NORTHERN_LIVING_PLACE
	n_to_m.destination_id = Identifiers.MESOAMERICAN_CROSSROADS
	n_to_m.duration_ticks = 4
	n_to_m.provision_cost = 4
	n_to_m.fatigue_cost = 4
	routes.append(n_to_m)
	
	# Mesoamerican -> Andean
	var m_to_a = RouteDefinition.new()
	m_to_a.route_id = &"m_to_a"
	m_to_a.origin_id = Identifiers.MESOAMERICAN_CROSSROADS
	m_to_a.destination_id = Identifiers.ANDEAN_ROADS
	m_to_a.duration_ticks = 6
	m_to_a.provision_cost = 6
	m_to_a.fatigue_cost = 6
	routes.append(m_to_a)
	
	# Andean -> Mesoamerican
	var a_to_m = RouteDefinition.new()
	a_to_m.route_id = &"a_to_m"
	a_to_m.origin_id = Identifiers.ANDEAN_ROADS
	a_to_m.destination_id = Identifiers.MESOAMERICAN_CROSSROADS
	a_to_m.duration_ticks = 6
	a_to_m.provision_cost = 6
	a_to_m.fatigue_cost = 6
	routes.append(a_to_m)
	
	return routes

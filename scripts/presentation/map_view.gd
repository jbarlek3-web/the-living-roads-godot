# map_view.gd
extends Control

var current_snapshot
const Identifiers = preload("res://scripts/core/identifiers.gd")

# Regional coordinates (normalized 0-1)
var region_positions = {
	Identifiers.NORTHERN_LIVING_PLACE: Vector2(0.5, 0.2),
	Identifiers.MESOAMERICAN_CROSSROADS: Vector2(0.4, 0.5),
	Identifiers.ANDEAN_ROADS: Vector2(0.6, 0.8)
}

func update_view(snapshot):
	current_snapshot = snapshot
	queue_redraw()

func _draw():
	if not current_snapshot:
		return
		
	var size = get_rect().size
	
	# Draw connections
	var routes = ScenarioCatalog.get_routes()
	for route in routes:
		var p1 = region_positions[route.origin_id] * size
		var p2 = region_positions[route.destination_id] * size
		draw_line(p1, p2, Color.DARK_GRAY, 2.0)
		
	# Draw active travel
	if current_snapshot.active_route_id != &"":
		var route = GameState.simulation.routes[current_snapshot.active_route_id]
		var p1 = region_positions[route.origin_id] * size
		var p2 = region_positions[route.destination_id] * size
		var t = float(current_snapshot.progress_ticks) / route.duration_ticks
		var pos = p1.lerp(p2, t)
		draw_circle(pos, 10.0, Color.ORANGE)
		
	# Draw regions
	for id in region_positions:
		var pos = region_positions[id] * size
		var color = Color.GRAY
		if id == current_snapshot.current_location_id:
			color = Color.GREEN
		
		draw_circle(pos, 15.0, color)
		draw_string(ThemeDB.fallback_font, pos + Vector2(20, 5), str(id).replace("_", " ").capitalize())

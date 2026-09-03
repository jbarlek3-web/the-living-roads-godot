# hud.gd
extends Control

@onready var status_label: Label = %StatusLabel
@onready var log_text: RichTextLabel = %LogText
@onready var route_container: VBoxContainer = %RouteContainer

func update_hud(state):
	var Identifiers = load("res://scripts/core/identifiers.gd")
	var status = "Location: %s\n" % _format_id(state.current_location_id)
	status += "Provisions: %d | Fatigue: %d\n" % [state.provisions, state.fatigue]
	status += "Season: %s | Weather: %s\n" % [_format_id(state.season), _format_id(state.weather)]
	
	if state.active_route_id != &"":
		status += "ACTIVE TRAVEL: %s (%d ticks)" % [_format_id(state.active_route_id), state.progress_ticks]
	else:
		status += "IDLE"
		
	status_label.text = status
	_refresh_route_buttons(state)

func add_log_entry(event):
	var Identifiers = load("res://scripts/core/identifiers.gd")
	var msg = "[%d] " % event.tick
	match event.kind:
		Identifiers.EVENT_TRAVEL_STARTED:
			msg += "Started journey to %s." % _format_id(event.payload.destination_id)
		Identifiers.EVENT_TRAVEL_PROGRESSED:
			msg += "Traveling... (%d/%d)" % [event.payload.progress, event.payload.duration]
		Identifiers.EVENT_TRAVEL_COMPLETED:
			msg += "Arrived at %s!" % _format_id(event.payload.destination_id)
		Identifiers.EVENT_TRAVEL_PAUSED:
			msg += "Travel paused: %s." % _format_id(event.payload.reason)
		Identifiers.EVENT_COMMAND_REJECTED:
			msg += "REJECTED: %s." % _format_id(event.payload.reason)
		Identifiers.EVENT_NPC_PROPOSAL:
			msg += "GUIDE: %s" % event.payload.display_copy
			
	log_text.append_text(msg + "\n")

func _refresh_route_buttons(state):
	# Clear existing
	for child in route_container.get_children():
		child.queue_free()
		
	if state.active_route_id != &"":
		return # No new routes during travel
		
	var routes = ScenarioCatalog.get_routes()
	for route in routes:
		if route.origin_id == state.current_location_id:
			var btn = Button.new()
			btn.text = "Travel to %s (%d prov)" % [_format_id(route.destination_id), route.provision_cost]
			btn.pressed.connect(owner._on_travel_button_pressed.bind(route.route_id))
			route_container.add_child(btn)

func _format_id(id: StringName) -> String:
	return str(id).replace("_", " ").capitalize()

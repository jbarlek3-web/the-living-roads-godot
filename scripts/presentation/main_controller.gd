# main_controller.gd
extends Control

@onready var map_view: Control = %MapView
@onready var hud: Control = %HUD

func _ready():
	GameState.state_changed.connect(_on_state_changed)
	GameState.event_recorded.connect(_on_event_recorded)
	
	# Initial UI sync
	_on_state_changed(GameState.current_state)

func _on_state_changed(snapshot):
	# Orchestrate sub-views
	map_view.update_view(snapshot)
	hud.update_hud(snapshot)

func _on_event_recorded(event):
	hud.add_log_entry(event)

func _on_travel_button_pressed(route_id: StringName):
	GameState.execute_travel_command(route_id)

func _on_npc_button_pressed():
	GameState.request_npc_proposal()

func _on_reset_button_pressed():
	GameState.reset_scenario()

func _process(delta):
	# Advance simulation at fixed intervals if travel is active
	if GameState.current_state.active_route_id != &"":
		_sim_timer += delta
		if _sim_timer >= 0.25: # 4 ticks per second
			_sim_timer = 0.0
			GameState.advance_time()

var _sim_timer: float = 0.0

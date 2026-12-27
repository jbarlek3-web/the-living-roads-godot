extends RefCounted
# Player settings persisted to user://living_roads_settings.cfg.
# Missing/corrupt file -> defaults (headless-testable).

const PATH := "user://living_roads_settings.cfg"
const DEFAULTS := {
	"master_db": -3.0,
	"cam_sensitivity": 1.0,
	"invert_y": false,
	"shadows": true,
	"minimap_default": true,
	"weather_effects": true,
	"gusts": true,
	# Local-LLM guide: OFF by default (privacy/first-run). Game never
	# downloads models; player installs Ollama + pulls a model themselves.
	"ai_guide": false,
	"ai_endpoint": "http://127.0.0.1:11434",
	"ai_model": "llama3.2:3b",
}

var values: Dictionary = DEFAULTS.duplicate()

func load_settings(path := PATH) -> Dictionary:
	values = DEFAULTS.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(path) == OK:
		for k in DEFAULTS:
			values[k] = cfg.get_value("settings", k, DEFAULTS[k])
	return values

func save_settings(path := PATH) -> bool:
	var cfg := ConfigFile.new()
	for k in values:
		cfg.set_value("settings", k, values[k])
	return cfg.save(path) == OK

func getv(key: String):
	return values.get(key, DEFAULTS.get(key))

func setv(key: String, v) -> void:
	values[key] = v

extends RefCounted
# Pure guide-dialogue state (headless-testable): a small choice list with a
# cursor. Presentation renders it; choosing returns the action id.

var speaker := ""
var line := ""
var choices: Array = [] # [{id: String, text: String}]
var selected := 0
var open := false

func start(p_speaker: String, p_line: String, p_choices: Array) -> void:
	speaker = p_speaker
	line = p_line
	choices = p_choices.duplicate()
	selected = 0
	open = true

func close() -> void:
	open = false
	choices = []
	selected = 0

func move(delta: int) -> int:
	if not open or choices.is_empty():
		return selected
	selected = wrapi(selected + delta, 0, choices.size())
	return selected

func current_id() -> String:
	if not open or choices.is_empty():
		return ""
	return str(choices[selected].get("id", ""))

# Choose the highlighted option; returns its id ("" if closed). Dialogue
# stays open unless the caller closes it (e.g. goodbye / quest action).
func choose() -> String:
	return current_id()

func choose_index(i: int) -> String:
	if not open or i < 0 or i >= choices.size():
		return ""
	selected = i
	return current_id()

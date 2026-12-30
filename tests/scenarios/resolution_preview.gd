extends "res://tests/scenarios/scenario_launcher.gd"
## Open a specific decision on the full roster for visual checks.

@export var pad := false


func _ready() -> void:
	if pad:
		InputPrompt.set_device(InputPrompt.Device.GAMEPAD)
	super()
	var screen: ResolutionScreen = get_node("Main").resolution_screen
	screen.end_input_guard()
	screen.select_row(Roster.ZONE_CANDIDATE, 0)
	screen.select_row(Roster.ZONE_PARTY, 0)
	if pad:
		screen.row_buttons[1].grab_focus()

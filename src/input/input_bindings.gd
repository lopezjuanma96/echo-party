class_name InputBindings
extends RefCounted
## Every default binding in the game, in one table. `install` adds whatever an action
## is missing and never replaces what is there, so a remapped action keeps its own
## events. Keys are physical keycodes: the same place on the keyboard on every layout.
## Code asks for actions, never for a key or a button, so nothing else needs to change
## when one is remapped (`InputPrompt` reads the map too).

## An event with this device matches input from any pad, not only the first one.
const ALL_DEVICES := -1
const STICK_DEADZONE := 0.25
const TRIGGER_DEADZONE := 0.4
const BUTTON_DEADZONE := 0.5

## Keys, mouse buttons, pad buttons and pad axes (axis, direction) per action.
const DEFAULTS := {
	&"move_left": {"keys": [KEY_A, KEY_LEFT], "axes": [[JOY_AXIS_LEFT_X, -1.0]]},
	&"move_right": {"keys": [KEY_D, KEY_RIGHT], "axes": [[JOY_AXIS_LEFT_X, 1.0]]},
	&"move_up": {"keys": [KEY_W, KEY_UP], "axes": [[JOY_AXIS_LEFT_Y, -1.0]]},
	&"move_down": {"keys": [KEY_S, KEY_DOWN], "axes": [[JOY_AXIS_LEFT_Y, 1.0]]},
	&"aim_left": {"axes": [[JOY_AXIS_RIGHT_X, -1.0]]},
	&"aim_right": {"axes": [[JOY_AXIS_RIGHT_X, 1.0]]},
	&"aim_up": {"axes": [[JOY_AXIS_RIGHT_Y, -1.0]]},
	&"aim_down": {"axes": [[JOY_AXIS_RIGHT_Y, 1.0]]},
	&"dodge": {"keys": [KEY_SPACE], "buttons": [JOY_BUTTON_A]},
	&"basic_attack": {"mouse": [MOUSE_BUTTON_LEFT], "axes": [[JOY_AXIS_TRIGGER_RIGHT, 1.0]]},
	&"secondary_attack": {"mouse": [MOUSE_BUTTON_RIGHT], "axes": [[JOY_AXIS_TRIGGER_LEFT, 1.0]]},
	&"spell_1": {"keys": [KEY_1], "buttons": [JOY_BUTTON_X]},
	&"spell_2": {"keys": [KEY_2], "buttons": [JOY_BUTTON_Y]},
	&"spell_3": {"keys": [KEY_3], "buttons": [JOY_BUTTON_B]},
	&"spell_4": {"keys": [KEY_4], "buttons": [JOY_BUTTON_RIGHT_SHOULDER]},
	&"use_item": {"keys": [KEY_F], "buttons": [JOY_BUTTON_LEFT_SHOULDER]},
	&"echo_strategy": {"keys": [KEY_E], "buttons": [JOY_BUTTON_DPAD_UP]},
	&"echo_hold": {"keys": [KEY_Q], "buttons": [JOY_BUTTON_DPAD_DOWN]},
	&"echo_regroup": {"keys": [KEY_R], "buttons": [JOY_BUTTON_LEFT_STICK]},
	&"echo_focus": {"mouse": [MOUSE_BUTTON_MIDDLE], "buttons": [JOY_BUTTON_RIGHT_STICK]},
	&"address_previous": {"mouse": [MOUSE_BUTTON_WHEEL_UP], "buttons": [JOY_BUTTON_DPAD_LEFT]},
	&"address_next": {"mouse": [MOUSE_BUTTON_WHEEL_DOWN], "buttons": [JOY_BUTTON_DPAD_RIGHT]},
	&"level_up": {"keys": [KEY_C], "buttons": [JOY_BUTTON_BACK]},
	&"pause": {"keys": [KEY_ESCAPE], "buttons": [JOY_BUTTON_START]},
	&"hud_detail": {"keys": [KEY_F10]},
	&"interact": {"keys": [KEY_E], "buttons": [JOY_BUTTON_A]},
}
## Godot leaves A and B off its menu actions, so a pad could not accept or go back.
const MENU_BUTTONS := {&"ui_accept": JOY_BUTTON_A, &"ui_cancel": JOY_BUTTON_B}


static func install() -> void:
	for action: StringName in DEFAULTS:
		var entry: Dictionary = DEFAULTS[action]
		if not InputMap.has_action(action):
			InputMap.add_action(action, _deadzone(entry))
		_add_missing(action, entry)
	for action: StringName in MENU_BUTTONS:
		if InputMap.has_action(action) and not _has_button(action, MENU_BUTTONS[action]):
			var event := InputEventJoypadButton.new()
			event.device = ALL_DEVICES
			event.button_index = MENU_BUTTONS[action]
			InputMap.action_add_event(action, event)


static func _deadzone(entry: Dictionary) -> float:
	if entry.has("axes"):
		var axis: int = entry["axes"][0][0]
		return TRIGGER_DEADZONE if axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] else STICK_DEADZONE
	return BUTTON_DEADZONE


## Keyboard and mouse events are added only when the action has none, and pad events
## only when it has no pad event, so remapping one device leaves the other alone.
static func _add_missing(action: StringName, entry: Dictionary) -> void:
	var has_desktop := false
	var has_pad := false
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			has_pad = true
		else:
			has_desktop = true
	if not has_desktop:
		for code: Key in entry.get("keys", []):
			var key := InputEventKey.new()
			key.device = ALL_DEVICES
			key.physical_keycode = code
			InputMap.action_add_event(action, key)
		for button: MouseButton in entry.get("mouse", []):
			var click := InputEventMouseButton.new()
			click.device = ALL_DEVICES
			click.button_index = button
			InputMap.action_add_event(action, click)
	if has_pad:
		return
	for button: JoyButton in entry.get("buttons", []):
		var press := InputEventJoypadButton.new()
		press.device = ALL_DEVICES
		press.button_index = button
		InputMap.action_add_event(action, press)
	for pair: Array in entry.get("axes", []):
		var motion := InputEventJoypadMotion.new()
		motion.device = ALL_DEVICES
		motion.axis = pair[0]
		motion.axis_value = pair[1]
		InputMap.action_add_event(action, motion)


static func _has_button(action: StringName, button: JoyButton) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == button:
			return true
	return false

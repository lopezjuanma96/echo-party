class_name InputPrompt
extends RefCounted
## Which device the player used last, and the text that names a control on it. Screens
## ask `for_action` and get `[E]` on a keyboard or `(A)` on a pad, read from the live
## input map, so a remapped control is named correctly. `revision` changes whenever the
## device does, so a screen that draws prompts only has to compare it each frame.

enum Device { KEYBOARD_MOUSE, GAMEPAD }

## A mouse has to travel this far (pixels) within `MOUSE_WINDOW` physics frames to take
## over from a pad, so a nudged desk or a resting hand changes nothing.
const MOUSE_CLAIM_PIXELS := 24.0
const MOUSE_WINDOW := 12
## A stick has to be pushed this far to count as use rather than drift.
const STICK_CLAIM := 0.5
const BUTTON_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Back", JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-Up", JOY_BUTTON_DPAD_DOWN: "D-Down",
	JOY_BUTTON_DPAD_LEFT: "D-Left", JOY_BUTTON_DPAD_RIGHT: "D-Right",
}
const MOUSE_NAMES := {
	MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "MMB",
	MOUSE_BUTTON_WHEEL_UP: "Wheel Up", MOUSE_BUTTON_WHEEL_DOWN: "Wheel Down",
}

static var device := Device.KEYBOARD_MOUSE
static var revision := 0
## The pad that was used last, for rumble.
static var joypad_id := 0
static var _mouse_travel := 0.0
static var _mouse_frame := -1000


## `[E]` or `(A)`: the first control of the action on the device in use, falling back
## to the other device when the action has nothing there (the mouse wheel has no pad twin).
static func for_action(action: StringName) -> String:
	var pad := device == Device.GAMEPAD
	var text := label_on(action, device)
	if text.is_empty():
		pad = not pad
		text = label_on(action, Device.GAMEPAD if pad else Device.KEYBOARD_MOUSE)
	if text.is_empty():
		return ""
	return "(%s)" % text if pad else "[%s]" % text


## The control's name without brackets, `E` or `A`.
static func label(action: StringName, for_device := device) -> String:
	var text := label_on(action, for_device)
	if text.is_empty():
		text = label_on(action, Device.GAMEPAD if for_device == Device.KEYBOARD_MOUSE else Device.KEYBOARD_MOUSE)
	return text


## One of two texts, by the device in use, for prompts that are not an action (a screen
## that still reads a fixed key).
static func by_device(keyboard_mouse: String, gamepad: String) -> String:
	return gamepad if device == Device.GAMEPAD else keyboard_mouse


static func set_device(new_device: Device, pad := -1) -> void:
	if pad >= 0:
		joypad_id = pad
	if new_device == device:
		return
	device = new_device
	_mouse_travel = 0.0
	revision += 1


## Fed every input event by the `InputObserver` autoload; tests can call it directly.
static func observe(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton:
		if event.is_pressed():
			set_device(Device.KEYBOARD_MOUSE)
	elif event is InputEventMouseMotion:
		var frame := Engine.get_physics_frames()
		if frame - _mouse_frame > MOUSE_WINDOW:
			_mouse_travel = 0.0
		_mouse_frame = frame
		_mouse_travel += (event as InputEventMouseMotion).relative.length()
		if _mouse_travel >= MOUSE_CLAIM_PIXELS:
			set_device(Device.KEYBOARD_MOUSE)
	elif event is InputEventJoypadButton:
		if event.is_pressed():
			set_device(Device.GAMEPAD, event.device)
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) >= STICK_CLAIM:
			set_device(Device.GAMEPAD, event.device)


## The control on exactly this device, or empty.
static func label_on(action: StringName, for_device: Device) -> String:
	if not InputMap.has_action(action):
		return ""
	for event in InputMap.action_get_events(action):
		var pad := event is InputEventJoypadButton or event is InputEventJoypadMotion
		if pad != (for_device == Device.GAMEPAD):
			continue
		var text := event_label(event)
		if not text.is_empty():
			return text
	return ""


static func event_label(event: InputEvent) -> String:
	if event is InputEventKey:
		var key := event as InputEventKey
		var code: Key = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		# The key's name on the player's own layout; a headless server has none.
		var shown := code if DisplayServer.get_name() == "headless" else DisplayServer.keyboard_get_keycode_from_physical(code)
		var text := OS.get_keycode_string(shown if shown != KEY_NONE else code)
		return "Esc" if text == "Escape" else text
	if event is InputEventMouseButton:
		return MOUSE_NAMES.get((event as InputEventMouseButton).button_index, "Mouse")
	if event is InputEventJoypadButton:
		var button := (event as InputEventJoypadButton).button_index
		return BUTTON_NAMES.get(button, "Pad %d" % button)
	if event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		match motion.axis:
			JOY_AXIS_TRIGGER_LEFT:
				return "LT"
			JOY_AXIS_TRIGGER_RIGHT:
				return "RT"
			JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y:
				return "Left stick"
			JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y:
				return "Right stick"
	return ""

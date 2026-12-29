extends "res://tests/scenarios/scenario_launcher.gd"
## Frames for the input slice: the reticle and hint, then the pause menu, the controls
## guide and the sheets with a pad. Record with --write-movie; the frame numbers are
## printed (FRAME n what).
##
##   godot --path . --write-movie /tmp/frames/f.png --fixed-fps 60 --quit-after 520 \
##     res://tests/scenarios/input_frames.tscn

var _main: Node
var _hero: Node
var _frame := 0


func _ready() -> void:
	player_job = &"mender"
	echo_jobs.assign([&"vanguard", &"arcanist"])
	party_slots = 2
	level = 6
	enemy_population = 0
	debug_enemies = [&"drifter", &"slinger"]
	player_health_fraction = 0.6
	echo_health_fraction = 0.5
	super()
	_main = get_node("Main")
	_hero = _main.player
	_play()


func _physics_process(_delta: float) -> void:
	_frame += 1


func _play() -> void:
	await _wait(40)
	for enemy in get_tree().get_nodes_in_group(&"enemies"):
		enemy.set_physics_process(false)
	_main.echoes[0].global_position = _hero.global_position + Vector2(130, -40)
	_hero.spell_aim_override = _hero.global_position + Vector2(130, -40)
	await _tap_key(KEY_1)
	await _wait(10)
	print("FRAME ", Engine.get_frames_drawn(), " click casting armed with the mouse: Mend, hint")
	await _wait(5)
	_mouse(MOUSE_BUTTON_RIGHT, true)
	await _wait(3)
	_mouse(MOUSE_BUTTON_RIGHT, false)
	await _wait(5)
	_pad_button(JOY_BUTTON_X, true)
	await _wait(3)
	_pad_button(JOY_BUTTON_X, false)
	await _wait(15)
	print("FRAME ", Engine.get_frames_drawn(), " pad armed: Mend snapped to the wounded friend")
	await _wait(5)
	_axis(JOY_AXIS_RIGHT_Y, -1.0)
	await _wait(10)
	_axis(JOY_AXIS_RIGHT_Y, 0.0)
	await _wait(10)
	print("FRAME ", Engine.get_frames_drawn(), " pointing up: no friend there, so the reticle returns to the hero")
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _wait(4)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _wait(8)
	_pad_button(JOY_BUTTON_Y, true)
	await _wait(3)
	_pad_button(JOY_BUTTON_Y, false)
	_axis(JOY_AXIS_RIGHT_X, 0.8)
	await _wait(20)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	await _wait(5)
	print("FRAME ", Engine.get_frames_drawn(), " pad armed: Sanctuary reticle moved right by the stick")
	await _wait(5)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _wait(4)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _wait(30)
	print("FRAME ", Engine.get_frames_drawn(), " Sanctuary cast with RT; hotbar shows pad prompts")
	await _wait(10)
	_pad_button(JOY_BUTTON_START, true)
	await _wait(3)
	_pad_button(JOY_BUTTON_START, false)
	await _wait(10)
	print("FRAME ", Engine.get_frames_drawn(), " pause menu with a pad")
	await _wait(5)
	for button: JoyButton in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_A]:
		_pad_button(button, true)
		await _wait(2)
		_pad_button(button, false)
		await _wait(4)
	await _wait(8)
	print("guide visible ", _main.pause_menu.guide.visible, " focus ", get_viewport().gui_get_focus_owner())
	print("FRAME ", Engine.get_frames_drawn(), " the controls guide, opened with A")
	_pad_button(JOY_BUTTON_B, true)
	await _wait(2)
	_pad_button(JOY_BUTTON_B, false)
	await _wait(6)
	for i in 5:
		_pad_button(JOY_BUTTON_DPAD_DOWN, true)
		await _wait(2)
		_pad_button(JOY_BUTTON_DPAD_DOWN, false)
		await _wait(2)
	await _wait(5)
	print("FRAME ", Engine.get_frames_drawn(), " pause menu, focus on the Casting setting")
	await _wait(5)
	_pad_button(JOY_BUTTON_START, true)
	await _wait(3)
	_pad_button(JOY_BUTTON_START, false)
	await _wait(5)
	_pad_button(JOY_BUTTON_BACK, true)
	await _wait(3)
	_pad_button(JOY_BUTTON_BACK, false)
	await _wait(10)
	print("FRAME ", Engine.get_frames_drawn(), " character sheets with a pad")
	await _wait(5)
	_pad_button(JOY_BUTTON_B, true)
	await _wait(3)
	_pad_button(JOY_BUTTON_B, false)
	await _wait(10)
	get_tree().quit(0)


func _pad_button(button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _mouse(button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap_key(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await _wait(3)


func _wait(frames: int) -> void:
	for _n in frames:
		await get_tree().physics_frame

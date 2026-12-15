class_name LevelUpHotkey
extends Node
## Reads the `level_up` action while the tree is paused, so the same key that
## opens the choice panel also closes it. `Esc`, controller Start and `B` close it
## too, but only while it is open, so they never swallow the pause menu's key.

signal toggle_requested
signal close_requested

var panel: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"level_up"):
		get_viewport().set_input_as_handled()
		toggle_requested.emit()
	elif panel != null and panel.visible and _is_cancel(event):
		get_viewport().set_input_as_handled()
		close_requested.emit()


func _is_cancel(event: InputEvent) -> bool:
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		return true
	# Godot only adds B to ui_cancel when a controller is attached at startup.
	var button := event as InputEventJoypadButton
	return button != null and button.pressed and button.button_index == JOY_BUTTON_B

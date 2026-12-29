extends Control
## Shared controls page, menu focus trim and controller shortcuts.

@onready var menu: VBoxContainer = $Menu
@onready var controls: Button = $Menu/Controls
@onready var guide: Control = $Guide
@onready var columns: HBoxContainer = $Guide/Panel/Content/Columns
@onready var back: Button = $Guide/Panel/Content/Back


func _ready() -> void:
	for button: Button in find_children("*", "Button"):
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.draw.connect(_draw_selection.bind(button))
	controls.pressed.connect(_show_controls.bind(true))
	back.pressed.connect(_show_controls.bind(false))
	_build_guide()


func _show_controls(open: bool) -> void:
	menu.visible = not open
	guide.visible = open
	if open:
		back.grab_focus()
	else:
		controls.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	# Godot supplies D-pad navigation, but this project's built-in UI actions
	# only map accept and cancel to the keyboard. Keep pad shortcuts local.
	var pad := event as InputEventJoypadButton
	if pad and pad.pressed and pad.button_index == JOY_BUTTON_A:
		var button := get_viewport().gui_get_focus_owner() as Button
		if button and is_ancestor_of(button):
			get_viewport().set_input_as_handled()
			button.pressed.emit()
		return
	var pad_back := pad != null and pad.pressed and pad.button_index == JOY_BUTTON_B
	if event.is_action_pressed(&"ui_cancel") or pad_back:
		get_viewport().set_input_as_handled()
		_go_back()


func _go_back() -> void:
	if guide.visible:
		_show_controls(false)


func _draw_selection(button: Button) -> void:
	if button.has_focus():
		var gold := button.get_theme_color(&"font_focus_color")
		for row in 5:
			var inset := absi(2 - row) * 4
			for x in [34 - inset, button.size.x - 42 + inset]:
				button.draw_rect(Rect2(x, 18 + row * 4, 8, 4), gold)


func _build_guide() -> void:
	var left := _column()
	_section(left, "Combat", [
		["WASD / Arrows", "Move"], ["Space", "Dodge roll"],
		["Mouse", "Aim"], ["Left click", "Attack, first weapon"],
		["Right click", "Attack, second weapon"],
		["1 – 4", "Spells: hold to aim, release to cast"],
		["Right click / Esc", "While aiming: cancel"],
		["F / LB", "Use held item"],
		["Esc / Start", "Pause or resume"],
	])
	_section(left, "Level up", [
		["C / RB", "Character sheets"], ["Arrows / D-pad", "Move between choices"],
		["1 / 2 / 3", "Choose attribute or job"],
	])
	var right := _column()
	_section(right, "Echo commands", [
		["Wheel", "Cycle All / Echo 1 / Echo 2"], ["Middle click", "Focus nearby enemy"],
		["R", "Regroup and clear orders"], ["Q", "Toggle hold / follow"],
		["E", "Cycle follow / press / keep back"],
	])
	_section(right, "Roster", [
		["1 – 5", "Select a row"], ["Backspace / Esc", "Cancel selection"],
		["X", "Discard with an Echo Anchor"], ["Enter", "Confirm or start run"],
	])
	_section(right, "Selection", [
		["Enter / A", "Confirm focused button"], ["Left click", "Select a choice or roster action"],
	])


func _column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	columns.add_child(column)
	return column


func _section(column: VBoxContainer, heading: String, rows: Array) -> void:
	_label(column, heading, &"Heading")
	for pair: Array in rows:
		var row := HBoxContainer.new()
		column.add_child(row)
		_label(row, pair[0], &"GuideKey").custom_minimum_size.x = 174
		_label(row, pair[1], &"GuideText")


func _label(parent: Container, text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	parent.add_child(label)
	return label

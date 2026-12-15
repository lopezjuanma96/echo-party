extends Control

const Main := preload("res://src/main/main.gd")
const GOLD := Color("ffe376")
const MINT := Color("c0ffef")
const INK := Color("17172d")

@onready var menu: VBoxContainer = $Menu
@onready var start: Button = $Menu/Start
@onready var controls: Button = $Menu/Controls
@onready var guide: Control = $Guide
@onready var columns: HBoxContainer = $Guide/Panel/Content/Columns
@onready var back: Button = $Guide/Panel/Content/Back


func _ready() -> void:
	# Only Main should open, migrate or recover the save.
	if FileAccess.file_exists(Main.DEFAULT_SAVE_PATH):
		start.text = "Continue"
	for button: Button in [start, controls, $Menu/Quit, back]:
		_style_button(button)
	start.pressed.connect(_start)
	controls.pressed.connect(_show_controls.bind(true))
	back.pressed.connect(_show_controls.bind(false))
	$Menu/Quit.pressed.connect(get_tree().quit)
	$Guide/Panel.add_theme_stylebox_override("panel", _box(INK, Color("667694")))
	_build_guide()
	start.grab_focus()


func _start() -> void:
	get_tree().change_scene_to_file("res://src/main/main.tscn")


func _show_controls(open: bool) -> void:
	menu.visible = not open
	guide.visible = open
	if open:
		back.grab_focus()
	else:
		controls.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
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
	if guide.visible and (event.is_action_pressed(&"ui_cancel") or pad_back):
		get_viewport().set_input_as_handled()
		_show_controls(false)


func _box(fill: Color, edge: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(3)
	box.border_width_bottom = 6
	return box


func _style_button(button: Button) -> void:
	button.custom_minimum_size = Vector2(300, 60)
	button.add_theme_font_size_override("font_size", 24)
	button.add_theme_color_override("font_color", MINT)
	button.add_theme_color_override("font_focus_color", GOLD)
	button.add_theme_color_override("font_hover_color", GOLD)
	button.add_theme_stylebox_override("normal", _box(Color("242547"), Color("505879")))
	button.add_theme_stylebox_override("hover", _box(Color("174964"), MINT))
	button.add_theme_stylebox_override("pressed", _box(Color("188c9b"), MINT))
	button.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, GOLD))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.draw.connect(_draw_selection.bind(button))


func _draw_selection(button: Button) -> void:
	if button.has_focus():
		for row in 5:
			var inset := absi(2 - row) * 4
			for x in [34 - inset, button.size.x - 42 + inset]:
				button.draw_rect(Rect2(x, 18 + row * 4, 8, 4), GOLD)


func _build_guide() -> void:
	var left := _column()
	_section(left, "Combat", [
		["WASD / Arrows", "Move"], ["Space", "Dodge roll"],
		["Mouse", "Aim"], ["Left click", "Basic attack"],
		["1 / 2", "Select weapon slot"], ["E", "Job ability (Mend)"],
	])
	_section(left, "Level up", [["1 / 2 / 3", "Choose attribute or job"], ["Left click", "Select a choice or roster action"]])
	var right := _column()
	_section(right, "Echo commands", [
		["Wheel", "Cycle All / Echo 1 / Echo 2"], ["Right click", "Focus nearby enemy"],
		["R", "Regroup and clear orders"], ["Q", "Toggle hold / follow"],
	])
	_section(right, "Roster", [
		["1 – 5", "Select a row"], ["Backspace / Esc", "Cancel selection"],
		["X", "Discard with an Echo Anchor"], ["Enter", "Confirm or start run"],
	])


func _column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	columns.add_child(column)
	return column


func _section(column: VBoxContainer, heading: String, rows: Array) -> void:
	_label(column, heading, GOLD, 24)
	for pair: Array in rows:
		var row := HBoxContainer.new()
		column.add_child(row)
		_label(row, pair[0], Color("4ce2dc"), 19).custom_minimum_size.x = 174
		_label(row, pair[1], MINT, 19)


func _label(parent: Container, text: String, color: Color, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label

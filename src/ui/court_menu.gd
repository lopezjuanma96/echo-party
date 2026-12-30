extends Control
## Shared controls page and menu focus trim. The pad reaches menus through the
## ui_* actions, which `InputBindings` completes with A and B.

var _prompt_revision := -1

@onready var menu: VBoxContainer = $Menu
@onready var controls: Button = $Menu/Controls
@onready var options_button: Button = $Menu/Options
@onready var options: ColorRect = $Options
@onready var guide: Control = $Guide
@onready var columns: HBoxContainer = $Guide/Panel/Content/Columns
@onready var back: Button = $Guide/Panel/Content/Back
@onready var _hud_note: Label = $Guide/Panel/Content/HudDetail


func _ready() -> void:
	for button: Button in find_children("*", "Button"):
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if button.focus_mode != FOCUS_NONE:
			button.draw.connect(_draw_selection.bind(button))
	_link_column(menu)
	controls.pressed.connect(_show_controls.bind(true))
	back.pressed.connect(_show_controls.bind(false))
	options_button.pressed.connect(_show_options)
	options.back.pressed.connect(_go_back)
	_refresh_prompts()


func _process(_delta: float) -> void:
	if visible and _prompt_revision != InputPrompt.revision:
		_refresh_prompts()


func _refresh_prompts() -> void:
	_prompt_revision = InputPrompt.revision
	$Menu/Prompt.text = InputPrompt.for_action(&"ui_accept") + "  Select"
	back.text = "Back  " + InputPrompt.for_action(&"ui_cancel")
	var detail := InputPrompt.for_action(&"hud_detail") + "  Compact / Full HUD     ·     "
	_hud_note.text = InputPrompt.by_device(detail, "") + "Options for HUD size, detail, camera, screen shake, casting and rumble"
	options.refresh_prompts()


func show_preferences(settings: HudSettings) -> void:
	options.settings = settings
	if options.visible:
		options.refresh()


func _show_options() -> void:
	menu.hide()
	options.present()


## Up and down walk the buttons in order and wrap, whatever the layout has measured.
func _link_column(column: Container) -> void:
	var buttons: Array[Button] = []
	for child in column.get_children():
		if child is Button:
			buttons.append(child)
	for i in buttons.size():
		buttons[i].focus_neighbor_top = buttons[i].get_path_to(buttons[posmod(i - 1, buttons.size())])
		buttons[i].focus_neighbor_bottom = buttons[i].get_path_to(buttons[(i + 1) % buttons.size()])


func _show_controls(open: bool) -> void:
	menu.visible = not open
	guide.visible = open
	if open:
		_build_guide()
		back.grab_focus()
	else:
		controls.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	# A and B reach the menu through ui_accept and ui_cancel (see InputBindings).
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()


func _go_back() -> void:
	if guide.visible:
		_show_controls(false)
	elif options.visible:
		options.hide()
		menu.show()
		options_button.grab_focus()


func _draw_selection(button: Button) -> void:
	if button.has_focus():
		var gold := button.get_theme_color(&"font_focus_color")
		for row in 5:
			var inset := absi(2 - row) * 4
			for x in [34 - inset, button.size.x - 42 + inset]:
				button.draw_rect(Rect2(x, 18 + row * 4, 8, 4), gold)


func _build_guide() -> void:
	for column in columns.get_children():
		column.free()
	var left := _column()
	_section(left, "Combat", [
		["Move", "WASD / Arrows", "Left stick"], ["Aim", "Mouse", "Right stick"],
		["First weapon", &"basic_attack", &"basic_attack"],
		["Second weapon", &"secondary_attack", &"secondary_attack"],
		["Dodge roll", &"dodge", &"dodge"],
		["Spells", "1  2  3  4", "X  Y  B  RB"],
		["Use held item", &"use_item", &"use_item"], ["Pause or resume", &"pause", &"pause"],
		["Interact", &"interact", &"interact"],
	])
	var click: bool = options.settings.click_casting
	_section(left, "Click casting" if click else "Quick casting", [
		["Aim a spell", "Press its key" if click else "Hold its key", "Press its button" if click else "Hold its button"],
		["Cast it", &"basic_attack" if click else "Release key", &"basic_attack" if click else "Release button"],
		["Cancel", "RMB / Esc / same key" if click else "RMB / Esc", "LT / Start / same" if click else "LT / Start"],
		["Self spells", "Cast on the press", "Cast on the press"],
	])
	var right := _column()
	_section(right, "Echoes", [
		["Address echoes", "Wheel", "D-Left / D-Right"],
		["Focus enemy", &"echo_focus", &"echo_focus"], ["Regroup", &"echo_regroup", &"echo_regroup"],
		["Hold / follow", &"echo_hold", &"echo_hold"], ["Strategy", &"echo_strategy", &"echo_strategy"],
	])
	_section(right, "Sheets", [
		["Character sheets", &"level_up", &"level_up"],
		["Move", "Arrows", "D-pad / stick"],
		["Choose or select", "1 – 5", "A"], ["Undo / discard", "Z / X", "X"],
		["Echo pages", "PgUp / PgDn", "LB / RB"],
		["Close or cancel", "Esc", "B"], ["Start run", "Enter", "Start"],
	])


func _column() -> GridContainer:
	var column := GridContainer.new()
	column.columns = 3
	column.add_theme_constant_override("h_separation", 18)
	column.add_theme_constant_override("v_separation", 3)
	columns.add_child(column)
	return column


func _section(column: GridContainer, heading: String, rows: Array) -> void:
	var first := column.get_child_count() == 0
	_label(column, heading, &"Heading")
	_label(column, "Keys · Mouse" if first else "", &"GuideText")
	_label(column, "Controller" if first else "", &"GuideText")
	for entry: Array in rows:
		_label(column, entry[0], &"GuideText")
		_label(column, _cell(entry[1], InputPrompt.Device.KEYBOARD_MOUSE), &"GuideKey")
		_label(column, _cell(entry[2], InputPrompt.Device.GAMEPAD), &"GuideKey")


## An action is named from the live input map; any other text is shown as written.
func _cell(value: Variant, device: InputPrompt.Device) -> String:
	if value is StringName:
		var text := InputPrompt.label_on(value, device)
		return text if not text.is_empty() else "—"
	return value


func _label(parent: Container, text: String, variation: StringName) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	parent.add_child(label)

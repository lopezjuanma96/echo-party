extends ColorRect
## One focus stop per setting. A click picks the value under the pointer directly.
signal toggle_requested(property: StringName)
signal size_changed

@onready var content: VBoxContainer = $Panel/Margin/Content
@onready var back: Button = $Panel/Margin/Content/Back
@onready var help: Label = $Panel/Margin/Content/Help

var sizes: Array = HudSettings.SIZES
var settings: HudSettings
var rows: Dictionary[StringName, HBoxContainer] = {}


func _ready() -> void:
	_add_row($Panel/Margin/Content/Size, &"size_index", "HUD size", sizes)
	_add_row($Panel/Margin/Content/Detail, &"full", "HUD detail", ["Compact", "Full"])
	_add_row($Panel/Margin/Content/Camera, &"camera_near", "Camera", ["Far", "Near"])
	_add_row($Panel/Margin/Content/Shake, &"shake", "Screen shake", ["Off", "On"])
	_add_row($Panel/Margin/Content/Casting, &"click_casting", "Casting", ["Click", "Quick"])
	_add_row($Panel/Margin/Content/Rumble, &"rumble", "Rumble", ["Off", "On"])
	back.focus_entered.connect(_explain.bind(&""))
	var order: Array[Control] = []
	order.assign(rows.values())
	order.append(back)
	for i in order.size():
		var stop: Control = order[i]
		stop.focus_neighbor_top = stop.get_path_to(order[i - 1])
		stop.focus_neighbor_bottom = stop.get_path_to(order[(i + 1) % order.size()])


func _add_row(row: HBoxContainer, property: StringName, title: String, values: Array) -> void:
	rows[property] = row
	row.focus_mode = FOCUS_ALL
	row.add_theme_constant_override("separation", 8)
	row.gui_input.connect(_navigate.bind(property))
	row.focus_entered.connect(_explain.bind(property))
	row.draw.connect(_draw_focus.bind(row))
	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 210
	label.add_theme_font_size_override("font_size", 22)
	row.add_child(label)
	for value: String in values:
		var button := Button.new()
		button.text = value
		button.custom_minimum_size.y = 46
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.focus_mode = FOCUS_NONE
		button.toggle_mode = true
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		button.add_theme_font_size_override("font_size", 20)
		button.pressed.connect(_pick.bind(property, row.get_child_count() - 1))
		row.add_child(button)


func present() -> void:
	show()
	refresh()
	rows[&"size_index"].grab_focus()


func refresh_prompts() -> void:
	back.text = "Back  " + InputPrompt.for_action(&"ui_cancel")
	content.get_node("Navigation").text = InputPrompt.by_device(
		"↑ ↓  Move      ← →  Change      ·      Click a value",
		"D-pad up / down  Move      D-pad left / right  Change"
	)
	if visible:
		_explain(_focused_property())


func _focused_property() -> StringName:
	for property: StringName in rows:
		if rows[property].has_focus():
			return property
	return &""


func _selected(property: StringName) -> int:
	if property == &"click_casting":
		return int(not settings.click_casting)
	return int(settings.get(property))


func refresh() -> void:
	for property: StringName in rows:
		var row := rows[property]
		for i in range(1, row.get_child_count()):
			var button := row.get_child(i) as Button
			var selected := i - 1 == _selected(property)
			button.set_pressed_no_signal(selected)
			button.text = ("✓ " if selected else "") + button.text.trim_prefix("✓ ")
	_explain(_focused_property())


func _navigate(event: InputEvent, property: StringName) -> void:
	var direction := int(event.is_action_pressed(&"ui_right")) - int(event.is_action_pressed(&"ui_left"))
	if direction == 0:
		return
	accept_event()
	# A stick sends more motion events while held beyond the dead zone.
	if event is InputEventJoypadMotion:
		var action := &"ui_right" if direction > 0 else &"ui_left"
		if not Input.is_action_just_pressed_by_event(action, event):
			return
	_pick(property, posmod(_selected(property) + direction, rows[property].get_child_count() - 1))


func _pick(property: StringName, index: int) -> void:
	rows[property].grab_focus()
	if index != _selected(property):
		if property == &"size_index":
			settings.size_index = index
			settings.save()
			size_changed.emit()
		else:
			toggle_requested.emit(property)
	refresh()


## The whole focused row is framed: gold headings sit close by, so colour is not enough.
func _draw_focus(row: HBoxContainer) -> void:
	if not row.has_focus():
		return
	var gold := row.get_theme_color(&"font_focus_color", &"Button")
	row.draw_rect(Rect2(Vector2(-26, -5), row.size + Vector2(33, 10)), gold, false, 2.0)
	for i in 5:
		row.draw_rect(Rect2(-14 - absi(2 - i) * 3, (row.size.y - 15) * 0.5 + i * 3, 6, 3), gold)


func _explain(property: StringName) -> void:
	for key: StringName in rows:
		var label := rows[key].get_child(0) as Label
		label.theme_type_variation = &"Heading" if key == property else &""
		rows[key].queue_redraw()
	match property:
		&"size_index":
			help.text = ("Auto adjusts the HUD to your window." if settings.size_index == 0
				else "Resize the HUD and pickup cards without changing the court.")
		&"full":
			help.text = "Full adds exact XP, echo targets and Trial reports."
		&"camera_near":
			var window := Vector2(get_window().size)
			if is_equal_approx(CameraDistance.zoom_for(window, false), CameraDistance.zoom_for(window, true)):
				help.text = "Far and Near look the same at this window size."
			elif settings.camera_near:
				help.text = "Near keeps the fight large on screen."
			else:
				help.text = "Far shows more of the room around your party."
		&"shake":
			help.text = "Shake the camera when you take damage or land a heavy hit."
		&"click_casting":
			if settings.click_casting:
				help.text = InputPrompt.by_device("Press the spell key, then click the target.",
					"Press the spell button, aim and press %s to cast." % InputPrompt.for_action(&"basic_attack"))
			else:
				help.text = InputPrompt.by_device("Hold the spell key to aim, release to cast.",
					"Hold the spell button to aim, release to cast.")
		&"rumble":
			help.text = "Vibrate the controller when you take damage."
		_:
			help.text = "Changes are saved as you make them."

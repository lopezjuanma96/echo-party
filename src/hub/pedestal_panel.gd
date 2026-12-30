class_name PedestalPanel
extends Control
## The lending pedestal: pick a job and a level and the hero fights as that build
## until walking out of the hub. It changes neither the saved hero nor the save;
## `HubController` applies it and takes it back.

const THEME := preload("res://assets/ui/echo_party_theme.tres")

signal lend_requested(job_id: StringName, level: int)
signal return_requested
signal closed

var job_id: StringName = HeroProgression.JOB_VANGUARD
## Starts where a class has both its first spells.
var level := HubRules.LEND_LEVELS[1]
var lent := false:
	set(value):
		lent = value
		if _return != null:
			_return.visible = value
var _job_buttons: Dictionary = {}
var _level_buttons: Dictionary = {}
var _lend: Button
var _return: Button
var _close: Button
var _summary: Label
var _prompt_revision := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = THEME
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.04, 0.045, 0.12, 0.88)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	ArmouryScreen.keep_even(panel, margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	margin.add_child(column)
	var title := Label.new()
	title.text = "LENDING PEDESTAL"
	title.theme_type_variation = &"DisplayHeading"
	title.add_theme_font_size_override(&"font_size", 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var note := Label.new()
	note.text = "Fight as a job at a level until you leave the hub. Your hero and your save are not touched."
	note.theme_type_variation = &"Caption"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 560.0
	column.add_child(note)
	var jobs := HBoxContainer.new()
	jobs.add_theme_constant_override(&"separation", ArmouryScreen.GAP)
	column.add_child(jobs)
	for job in HeroProgression.JOB_IDS:
		var button := _choice_button(JobCatalog.get_display_name(job), 170.0)
		button.pressed.connect(_pick_job.bind(job))
		jobs.add_child(button)
		_job_buttons[job] = button
	var levels := HBoxContainer.new()
	levels.add_theme_constant_override(&"separation", ArmouryScreen.GAP)
	column.add_child(levels)
	for lend_level in HubRules.LEND_LEVELS:
		var button := _choice_button("Level %d" % lend_level, 125.0)
		button.pressed.connect(_pick_level.bind(lend_level))
		levels.add_child(button)
		_level_buttons[lend_level] = button
	_summary = Label.new()
	_summary.theme_type_variation = &"GuideText"
	column.add_child(_summary)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override(&"separation", ArmouryScreen.GAP)
	column.add_child(actions)
	_lend = Button.new()
	_lend.custom_minimum_size = Vector2(220.0, 42.0)
	_lend.pressed.connect(_on_lend)
	ArmouryScreen.ring(_lend)
	actions.add_child(_lend)
	_return = Button.new()
	_return.text = "Give it back"
	_return.custom_minimum_size = Vector2(170.0, 42.0)
	_return.pressed.connect(_on_return)
	ArmouryScreen.ring(_return)
	_return.visible = lent
	actions.add_child(_return)
	_close = Button.new()
	_close.custom_minimum_size = Vector2(150.0, 42.0)
	_close.pressed.connect(close)
	ArmouryScreen.ring(_close)
	actions.add_child(_close)
	_link()
	_refresh_prompts()


func _choice_button(text: String, width: float) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(width, 40.0)
	ArmouryScreen.ring(button)
	return button


func _link() -> void:
	var rows: Array = [_job_buttons.values(), _level_buttons.values(), [_lend, _return, _close]]
	for row_index in rows.size():
		var row: Array = rows[row_index]
		for index in row.size():
			var button: Button = row[index]
			button.focus_neighbor_left = button.get_path_to(row[maxi(index - 1, 0)])
			button.focus_neighbor_right = button.get_path_to(row[mini(index + 1, row.size() - 1)])
			var above: Array = rows[maxi(row_index - 1, 0)]
			var below: Array = rows[mini(row_index + 1, rows.size() - 1)]
			button.focus_neighbor_top = button.get_path_to(above[mini(index, above.size() - 1)])
			button.focus_neighbor_bottom = button.get_path_to(below[mini(index, below.size() - 1)])


func _process(_delta: float) -> void:
	if visible and _prompt_revision != InputPrompt.revision:
		_refresh_prompts()


## The Back button names the device used last. The focus and the choices stay as they are.
func _refresh_prompts() -> void:
	_prompt_revision = InputPrompt.revision
	_close.text = "Back %s" % InputPrompt.by_device("[Esc]", "(B)")


func present(is_lent: bool) -> void:
	lent = is_lent
	show()
	_refresh()
	_refresh_prompts()
	(_job_buttons[job_id] as Button).grab_focus()


func close() -> void:
	if not visible:
		return
	hide()
	closed.emit()


func _pick_job(job: StringName) -> void:
	job_id = job
	_refresh()


func _pick_level(value: int) -> void:
	level = value
	_refresh()


func _refresh() -> void:
	for job: StringName in _job_buttons:
		ArmouryScreen.dress(_job_buttons[job], job == job_id, false)
		(_job_buttons[job] as Button).text = ("▶ " if job == job_id else "") + JobCatalog.get_display_name(job)
	for value: int in _level_buttons:
		ArmouryScreen.dress(_level_buttons[value], value == level, false)
		(_level_buttons[value] as Button).text = ("▶ " if value == level else "") + "Level %d" % value
	_summary.text = "%s, level %d: the spells it has by then, and its weapons." % [JobCatalog.get_display_name(job_id), level]
	_lend.text = "Lend %s Lv %d" % [JobCatalog.get_display_name(job_id), level]


func _on_lend() -> void:
	lend_requested.emit(job_id, level)
	close()


func _on_return() -> void:
	return_requested.emit()
	close()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var pad := event as InputEventJoypadButton
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause") or (pad != null and pad.pressed and pad.button_index == JOY_BUTTON_B):
		get_viewport().set_input_as_handled()
		close()

class_name RunSummaryPanel
extends PanelContainer
## The short account of the run just ended, at the top of the hub. It does not stop
## play: moving or pressing any key puts it away, and the board brings it back.

const THEME := preload("res://assets/ui/echo_party_theme.tres")
## Keys and movement held through the moment of death must not dismiss it.
const GUARD_SECONDS := 0.8

signal dismissed

var _title: Label
var _body: Label
var _hint: Label
var _guard := 0.0


func _ready() -> void:
	theme = THEME
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_top = 14.0
	custom_minimum_size = Vector2(700.0, 0.0)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 4)
	margin.add_child(column)
	_title = Label.new()
	_title.theme_type_variation = &"DisplayHeading"
	_title.add_theme_font_size_override(&"font_size", 24)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_body = Label.new()
	_body.theme_type_variation = &"GuideText"
	_body.add_theme_font_size_override(&"font_size", 16)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size.x = 660.0
	column.add_child(_body)
	_hint = Label.new()
	_hint.theme_type_variation = &"Caption"
	_hint.add_theme_font_size_override(&"font_size", 14)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_hint)


func _process(delta: float) -> void:
	_guard = maxf(_guard - delta, 0.0)


func show_summary(summary: RunSummary) -> void:
	_title.text = summary.title()
	_body.text = "\n".join(summary.lines())
	_hint.text = "Move or press any key to put this away. The board by the Gate keeps it."
	_guard = GUARD_SECONDS
	show()
	reset_size()
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 14)


## Called with each key, button and step of movement the hub sees.
func input_seen() -> void:
	if visible and _guard <= 0.0:
		dismiss()


func dismiss() -> void:
	if not visible:
		return
	hide()
	dismissed.emit()


func get_text() -> String:
	return "%s\n%s" % [_title.text, _body.text]

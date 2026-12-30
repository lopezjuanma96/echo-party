class_name RunSummaryPanel
extends PanelContainer
## The short account of the run just ended, at the foot of the hub. It does not stop
## play: moving or pressing any key puts it away, and the board brings it back. It
## sits in the free band below the stations, clear of the Echo Stones, the figures
## that wait, their labels and the HUD at the top right.

const THEME := preload("res://assets/ui/echo_party_theme.tres")
## Keys and movement held through the moment of death must not dismiss it.
const GUARD_SECONDS := 0.8
const WIDTH := 520.0
const BOTTOM_GAP := 14.0

signal dismissed

var _title: Label
var _body: Label
var _next: Label
var _hint: Label
var _guard := 0.0
var _summary: RunSummary
var _next_step := ""
var _revision := -1


func _ready() -> void:
	theme = THEME
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	custom_minimum_size = Vector2(WIDTH, 0.0)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 3)
	margin.add_child(column)
	_title = Label.new()
	_title.theme_type_variation = &"DisplayHeading"
	_title.add_theme_font_size_override(&"font_size", 22)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_body = Label.new()
	_body.theme_type_variation = &"GuideText"
	_body.add_theme_font_size_override(&"font_size", 15)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size.x = WIDTH - 32.0
	column.add_child(_body)
	_next = Label.new()
	_next.theme_type_variation = &"Covered"
	_next.add_theme_font_size_override(&"font_size", 17)
	_next.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_next.custom_minimum_size.x = WIDTH - 32.0
	column.add_child(_next)
	_hint = Label.new()
	_hint.theme_type_variation = &"Caption"
	_hint.add_theme_font_size_override(&"font_size", 14)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_hint)
	# Wrapped lines settle a frame late; the bottom edge stays put as the panel grows.
	minimum_size_changed.connect(_place)


func _process(delta: float) -> void:
	_guard = maxf(_guard - delta, 0.0)
	if visible and _revision != InputPrompt.revision:
		_write()
		_place()


## `next_step` ends the account with what to do now ("Hero 4 needs a place. Go to
## the Echo Stones."); empty when nobody waits.
func show_summary(summary: RunSummary, next_step := "") -> void:
	_summary = summary
	_next_step = next_step
	_guard = GUARD_SECONDS
	_write()
	show()
	_place()


func _write() -> void:
	_revision = InputPrompt.revision
	_title.text = _summary.title()
	_body.text = "\n".join(_summary.lines())
	_next.text = _next_step
	_next.visible = not _next_step.is_empty()
	_hint.text = "Move or press %s to put this away. The board keeps it." % InputPrompt.by_device("any key", "any button")


## Bottom edge fixed, growing upward, so a longer account never reaches the stones.
func _place() -> void:
	reset_size()
	var view := get_viewport_rect().size
	position = Vector2(HubRules.BAND_LEFT, view.y - BOTTOM_GAP - size.y)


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
	return "%s\n%s\n%s" % [_title.text, _body.text, _next.text]

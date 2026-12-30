class_name HubLine
extends PanelContainer
## The hub's own short line at the foot of the screen: the next step, said plainly. It
## is a panel like the prompt card and the tips, so the words never sit bare on the
## floor. Only one hub message shows at a time (see `HubRules.message`).

const THEME := preload("res://assets/ui/echo_party_theme.tres")

var text := "":
	set(value):
		text = value
		if _label != null:
			_label.text = value
var _label: Label
var _placed := ""


func _ready() -> void:
	theme = THEME
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	add_child(margin)
	_label = Label.new()
	_label.theme_type_variation = &"Covered"
	_label.add_theme_font_size_override(&"font_size", 17)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size.x = 440.0
	_label.text = text
	margin.add_child(_label)
	minimum_size_changed.connect(_place)


## Shows or hides the line and keeps it at the foot of the screen.
func show_line(on: bool) -> void:
	if not on:
		_placed = ""
		hide()
		return
	if visible and _placed == text:
		return
	_placed = text
	show()
	_place()


## Bottom edge fixed in the hub's free band, growing upward.
func _place() -> void:
	reset_size()
	position = Vector2(HubRules.BAND_LEFT, get_viewport_rect().size.y - 14.0 - size.y)

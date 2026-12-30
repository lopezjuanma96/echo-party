class_name HubPrompt
extends PanelContainer
## What the hero stands near: a name, what it is, and the key that uses it. One card
## at the foot of the screen, shown only while something is close.

const THEME := preload("res://assets/ui/echo_party_theme.tres")

var _title: Label
var _body: Label
var _action: Label
var _shown_key := ""


func _ready() -> void:
	theme = THEME
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	custom_minimum_size = Vector2(560.0, 0.0)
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
	_title.theme_type_variation = &"Heading"
	_title.add_theme_font_size_override(&"font_size", 20)
	column.add_child(_title)
	_body = Label.new()
	_body.theme_type_variation = &"GuideText"
	_body.add_theme_font_size_override(&"font_size", 16)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size.x = 520.0
	column.add_child(_body)
	_action = Label.new()
	_action.theme_type_variation = &"Covered"
	_action.add_theme_font_size_override(&"font_size", 17)
	column.add_child(_action)
	minimum_size_changed.connect(_place)


## `key_hint` names the interact key; an empty `action` shows information only.
func present(title: String, body: String, action: String, key_hint: String) -> void:
	var signature := "%s|%s|%s|%s" % [title, body, action, key_hint]
	if signature == _shown_key and visible:
		return
	_shown_key = signature
	_title.text = title
	_body.text = body
	_body.visible = not body.is_empty()
	_action.text = "[%s]  %s" % [key_hint, action] if not action.is_empty() else ""
	_action.visible = not action.is_empty()
	show()
	_place()


## Bottom edge fixed in the hub's free band, growing upward, so the card never covers
## a station's name.
func _place() -> void:
	reset_size()
	position = Vector2(HubRules.BAND_LEFT, get_viewport_rect().size.y - 14.0 - size.y)


func clear() -> void:
	_shown_key = ""
	hide()


func get_text() -> String:
	return "%s\n%s\n%s" % [_title.text, _body.text, _action.text]

class_name LootCallout
extends Node2D
## A short rising word where a charm fired or an item was used. Placeholder for
## the visual pass.


const THEME := preload("res://assets/ui/echo_party_theme.tres")
const DURATION := 0.9
const RISE := 14.0
const WIDTH := 220.0

var _age := 0.0
var _label := Label.new()


func _init(text: String = "") -> void:
	z_index = 6
	_label.text = text
	_label.theme = THEME
	_label.theme_type_variation = &"Heading"
	_label.add_theme_font_size_override(&"font_size", 16)
	_label.add_theme_color_override(&"font_outline_color", Color("17172d"))
	_label.add_theme_constant_override(&"outline_size", 6)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.position = Vector2(-WIDTH / 2.0, 0.0)
	_label.size = Vector2(WIDTH, 22.0)
	add_child(_label)


func _ready() -> void:
	scale = Vector2.ONE * CameraDistance.readable(self)


func _process(delta: float) -> void:
	_age += delta
	_label.position.y = -snappedf(RISE * _age / DURATION, 2.0)
	_label.modulate.a = clampf(2.0 * (1.0 - _age / DURATION), 0.0, 1.0)
	if _age >= DURATION:
		queue_free()

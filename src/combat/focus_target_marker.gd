class_name FocusTargetMarker
extends Node2D


const MARKER_COLOR := Color("c9a1ff")
const MARKER_RADIUS := 40.0
const DIGIT_FONT_SIZE := 18
const DIGIT_SLOT_SPACING := 14.0
const DIGIT_OUTLINE_COLOR := Color(0.08, 0.06, 0.12, 1.0)

var target: Node2D
var slot_index := 0


func _ready() -> void:
	add_to_group(CameraDistance.REDRAW_GROUP)


func _process(_delta: float) -> void:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		visible = false
		return
	visible = true
	global_position = target.global_position


func _draw() -> void:
	# Detached corners leave the caster's white interrupt ring visible.
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var edge := corner * (MARKER_RADIUS - 8.0)
		for width in [8, 4]:
			var color := PixelFX.INK if width == 8 else MARKER_COLOR
			draw_line(edge, edge - Vector2(corner.x * 12, 0), color, width)
			draw_line(edge, edge - Vector2(0, corner.y * 12), color, width)
	var spacing := DIGIT_SLOT_SPACING * slot_index * CameraDistance.readable(self)
	CameraDistance.draw_at(self, Vector2(MARKER_RADIUS + spacing, -24))
	draw_string_outline(
		ThemeDB.fallback_font,
		Vector2.ZERO,
		str(slot_index + 1),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		DIGIT_FONT_SIZE,
		4,
		DIGIT_OUTLINE_COLOR
	)
	draw_string(
		ThemeDB.fallback_font,
		Vector2.ZERO,
		str(slot_index + 1),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		DIGIT_FONT_SIZE,
		MARKER_COLOR
	)
	draw_set_transform(Vector2.ZERO)

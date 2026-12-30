class_name EnemyPopup
extends Label
## A short floating word over an enemy ("BLOCKED", "WARDED"). Presentation only.

const WARD_COLOR := Color("ffd24a")
const BLOCK_COLOR := Color("b9c6d6")
const BREAK_COLOR := Color("ffffff")


static func show_on(enemy: Node2D, text: String, color: Color) -> void:
	if not enemy.is_inside_tree():
		return
	var label := EnemyPopup.new()
	label.text = text
	label.z_index = 4
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	label.size = Vector2(100.0, 20.0)
	enemy.add_child(label)
	CameraDistance.pin(label, Vector2(0.0, -56.0), Vector2(-50.0, -20.0))
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y - 24.0 * label.scale.y, 0.5)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.5)
	tween.tween_callback(label.queue_free)

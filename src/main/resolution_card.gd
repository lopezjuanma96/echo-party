extends Button
## Draw the slot and portrait in the theme's left gutter. The native button
## keeps its normal click target, ellipsis and text alignment.

var _number: int
var _heading: String
var _accent: StringName
var _mark: String
var _note := ""
var _portrait: Texture2D


func present(
	number: int, heading: String, zone: StringName, content: String,
	job_id: StringName, selected: bool, losing: bool, note: String = ""
) -> void:
	_number = number
	_note = note
	_heading = heading
	_mark = "▶ " if selected else ("✖ " if losing else "")
	_accent = zone
	theme_type_variation = &"RosterCard"
	if losing:
		theme_type_variation = &"LossCard"
		_accent = &"loss"
	elif selected:
		theme_type_variation = &"SelectedCard"
		_accent = &"candidate"
	elif zone == Roster.ZONE_CANDIDATE and not job_id.is_empty():
		theme_type_variation = &"CandidateCard"
	elif job_id.is_empty() and zone == Roster.ZONE_CANDIDATE:
		_accent = &"empty"
	text = content
	accessibility_name = full_text() if note.is_empty() else "%s · %s" % [full_text(), note]
	_portrait = null
	if job_id.is_empty():
		add_theme_color_override(&"font_color", get_theme_color(&"empty"))
	else:
		remove_theme_color_override(&"font_color")
		var path := "res://assets/art/%s.png" % job_id
		if ResourceLoader.exists(path):
			_portrait = load(path)
	queue_redraw()


func full_text() -> String:
	return "%s[%d] %s · %s" % [_mark, _number, _heading, text]


func _draw() -> void:
	if _number == 0:
		return
	var color := get_theme_color(_accent)
	var mid := floori(size.y * 0.5) - 1
	draw_rect(Rect2(2, 2, 6, size.y - 6), color)
	draw_rect(Rect2(22, mid - 17, 36, 34), get_theme_color(&"ink"))
	draw_rect(Rect2(22, mid - 17, 36, 34), color, false, 2.0)
	draw_string(get_theme_font(&"key"), Vector2(33, mid + 8), str(_number), 0, -1, 24, color)
	draw_string(get_theme_font(&"font"), Vector2(72, mid + 6), _mark + _heading, 0, -1, 16, color)
	if not _note.is_empty():
		var font := get_theme_font(&"font")
		var width := font.get_string_size(_note, 0, -1, 16).x
		draw_string(font, Vector2(size.x - width - 18, mid + 6), _note, 0, -1, 16, get_theme_color(&"empty"))
	if _portrait:
		var half := 48 if size.y >= 100 else 32
		var dest := Rect2(232 - half, mid - half, half * 2, half * 2)
		draw_texture_rect_region(_portrait, dest, Rect2(0, 0, 32, 32))

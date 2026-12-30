extends Button
## Draw the slot and portrait in the theme's left gutter. The native button
## keeps its normal click target, ellipsis and text alignment.

const ICONS := "res://assets/art/roster_icons.png"
const ICON_FRAMES := {&"anchor": 0, &"interrupt": 1, &"area": 2, &"sustain": 3, &"range": 4}

var _number: int
var _heading: String
var _accent: StringName
var _mark: String
var _prefix := ""
var _tags: Array[Dictionary] = []
var _portrait: Texture2D


func present(
	number: int, heading: String, zone: StringName, content: String,
	job_id: StringName, selected: bool, losing: bool, note: String
) -> void:
	_number = number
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
	text = content if note.is_empty() else content + "\n" + note
	_prefix = "Covers" if zone == Roster.ZONE_PARTY else "If in party"
	_portrait = null
	if job_id.is_empty():
		add_theme_color_override(&"font_color", get_theme_color(&"empty"))
	else:
		remove_theme_color_override(&"font_color")
		var path := "res://assets/art/%s.png" % job_id
		if ResourceLoader.exists(path):
			_portrait = load(path)
	queue_redraw()


static func icon_texture(id: StringName) -> Texture2D:
	if ICON_FRAMES.has(id) and ResourceLoader.exists(ICONS):
		var frame := AtlasTexture.new()
		frame.atlas = load(ICONS)
		frame.region = Rect2(16 * int(ICON_FRAMES[id]), 0, 16, 16)
		return frame
	return null


## Trial needs are boxed capitals. A star marks a gap this hero could fill.
## Return whether the screen needs the star legend.
func show_coverage(provider: StringName, needs: Array, missing: Array) -> bool:
	_tags.clear()
	var fills_gap := false
	for need: StringName in PartyNeeds.provides_of(provider):
		var tag := PartyNeeds.need_label(need) if needs.has(need) else String(need).capitalize()
		if missing.has(need):
			tag = "★ " + tag
			fills_gap = true
		_tags.append({
			"text": tag, "icon": icon_texture(need),
			"lit": needs.has(need), "gap": missing.has(need),
		})
	accessibility_name = full_text().replace("★ ", "Fills missing ")
	queue_redraw()
	return fills_gap


func full_text() -> String:
	var line := "%s[%d] %s · %s" % [_mark, _number, _heading, text]
	if not _tags.is_empty():
		var words: Array[String] = []
		for tag in _tags:
			words.append(tag["text"])
		line += " · %s %s" % [_prefix, " · ".join(words)]
	return line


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
	_draw_coverage(mid)
	if _portrait:
		var half := 48 if size.y >= 100 else 32
		var dest := Rect2(232 - half, mid - half, half * 2, half * 2)
		draw_texture_rect_region(_portrait, dest, Rect2(0, 0, 32, 32))


func _draw_coverage(mid: int) -> void:
	if _tags.is_empty():
		return
	var font := get_theme_font(&"font")
	var right := floori(size.x) - 16
	var quiet := get_theme_color(&"empty")
	var ink := get_theme_color(&"ink")
	var gold := get_theme_color(&"candidate")
	for index in range(_tags.size() - 1, -1, -1):
		var tag: String = _tags[index]["text"]
		var icon: Texture2D = _tags[index]["icon"]
		var lit: bool = _tags[index]["lit"]
		var gap: bool = _tags[index]["gap"]
		var width := ceili(font.get_string_size(tag, 0, -1, 16).x) + 56
		var left := right - width
		if lit:
			var box := Rect2(left, mid - 18, width, 36)
			draw_rect(box, ink)
			if gap:
				draw_rect(box, gold, false, 2.0)
		if icon:
			draw_texture_rect(icon, Rect2(left + 6, mid - 16, 32, 32), false, Color.WHITE if lit else quiet * 0.8)
		var color := gold if gap else (get_theme_color(&"font_color") if lit else quiet)
		draw_string(font, Vector2(left + 44, mid + 6), tag, 0, -1, 16, color)
		right = left - 10
	var prefix_width := font.get_string_size(_prefix, 0, -1, 16).x
	draw_string(font, Vector2(right - prefix_width - 4, mid + 6), _prefix, 0, -1, 16, quiet)

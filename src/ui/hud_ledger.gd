class_name HudLedger
extends RefCounted
## Draws a HUD control's strings and remembers where each one landed, so a test can
## measure every string against its box and against the other marks. Text that does not
## fit its room first shrinks (never under `MIN_PIXELS`), then loses its tail to "…".

const MIN_PIXELS := 13
const ELLIPSIS := "…"

## One entry per text or mark: `rect`, `box` (the room it must stay inside), `text`,
## `pixels`, `trimmed`, `nested` for a string that sits inside a mark on purpose, and
## `container` for a mark that holds other entries.
var entries: Array[Dictionary] = []


func clear() -> void:
	entries.clear()


## Draws `value` with its baseline at `at.y` and its left edge at `at.x`; returns the
## width drawn. `room` is the width available (negative: no limit) and `box` the area it
## must stay in (empty: the whole control). `shrink` allows 15 → 13 before trimming.
func text(canvas: Control, at: Vector2, value: String, color: Color, pixels := 15, room := -1.0,
		box := Rect2(), shrink := true, font: Font = null) -> float:
	if font == null:
		font = canvas.get_theme_default_font()
	var fitted := _fit(font, value, pixels, room, shrink)
	canvas.draw_string(font, at, fitted.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted.pixels, color)
	_record(font, at, fitted, box if box.has_area() else Rect2(Vector2.ZERO, canvas.size), false)
	return fitted.width


## Same, centred on `center_x`.
func text_centered(canvas: Control, center_x: float, baseline: float, value: String, color: Color,
		pixels := 15, room := -1.0, box := Rect2()) -> float:
	var font := canvas.get_theme_default_font()
	var fitted := _fit(font, value, pixels, room, true)
	var at := Vector2(center_x - fitted.width / 2.0, baseline)
	canvas.draw_string(font, at, fitted.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted.pixels, color)
	_record(font, at, fitted, box if box.has_area() else Rect2(Vector2.ZERO, canvas.size), false)
	return fitted.width


## Same, with the string's right edge at `right`.
func text_right(canvas: Control, right: float, baseline: float, value: String, color: Color,
		pixels := 15, room := -1.0, box := Rect2()) -> float:
	var font := canvas.get_theme_default_font()
	var fitted := _fit(font, value, pixels, room, true)
	var at := Vector2(right - fitted.width, baseline)
	canvas.draw_string(font, at, fitted.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted.pixels, color)
	_record(font, at, fitted, box if box.has_area() else Rect2(Vector2.ZERO, canvas.size), false)
	return fitted.width


## A text drawn on top of a mark that is already recorded (the L inside a trigger).
func nested_text(canvas: Control, at: Vector2, value: String, color: Color, pixels: int, box: Rect2) -> void:
	var font := canvas.get_theme_default_font()
	var fitted := _fit(font, value, pixels, -1.0, false)
	canvas.draw_string(font, at, fitted.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted.pixels, color)
	_record(font, at, fitted, box, true)


## A mark that is not text: an icon, a glyph, a meter. A `container` (a slot's box) holds
## other entries on purpose, so it is only measured against its own surroundings.
func mark(rect: Rect2, label: String, box := Rect2(), container := false) -> void:
	entries.append({"rect": rect, "box": box, "text": label, "pixels": 0, "trimmed": false,
		"nested": false, "container": container})


func _fit(font: Font, value: String, pixels: int, room: float, shrink: bool) -> Dictionary:
	var size := pixels
	var shown := value
	var width := font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if room >= 0.0 and width > room and shrink:
		size = MIN_PIXELS
		width = font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var trimmed := false
	while room >= 0.0 and width > room and shown.length() > 1:
		shown = shown.left(shown.length() - (2 if trimmed else 1)).strip_edges(false, true) + ELLIPSIS
		trimmed = true
		width = font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	return {"text": shown, "pixels": size, "width": width, "trimmed": trimmed}


func _record(_font: Font, at: Vector2, fitted: Dictionary, box: Rect2, nested: bool) -> void:
	var size: int = fitted.pixels
	# The pixel font reports a tall line box; the glyphs themselves stand about 0.8 em
	# over the baseline, with descenders 0.2 em under it.
	entries.append({"rect": Rect2(at.x, at.y - size * 0.8, fitted.width, size), "box": box,
		"text": fitted.text, "pixels": size, "trimmed": fitted.trimmed, "nested": nested, "container": false})

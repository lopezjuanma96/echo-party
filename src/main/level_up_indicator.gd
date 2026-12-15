class_name LevelUpIndicator
extends Control
## Only the chevrons pulse. Main owns the whole HUD's proximity fade.

const GOLD := Color("ffe376")
const GLASS := Color("4ce2dc")
const INK := Color("101126")
const STEEL := Color("adc7dc")
const POP_SECONDS := 0.28

var count := 0
var has_echo := false
var locked := false
var _hint := ""
var _age := 0.0


func _process(delta: float) -> void:
	if visible and not locked:
		_age += delta
		queue_redraw()


func present(total: int, key_hint: String, waiting_reason: String, echo_pending: bool) -> void:
	var hint := key_hint if waiting_reason.is_empty() else waiting_reason
	if total == count and _hint == hint and has_echo == echo_pending:
		return
	if total > count:
		_age = 0.0
	count = total
	visible = count > 0
	_hint = hint
	locked = not waiting_reason.is_empty()
	has_echo = echo_pending
	accessibility_name = text_for(count, key_hint, waiting_reason) if visible else ""
	if has_echo:
		accessibility_name += " · Echo choice pending"
	queue_redraw()


## Leave space for the hero and rising loot text near the bottom wall.
func place(notice_top: float, hero: Vector2, callout: Rect2) -> void:
	var viewport := get_viewport_rect().size
	var y := minf(viewport.y - 64.0, notice_top - 8.0) - size.y
	var center := (viewport.x - size.x) * 0.5
	for x: float in [center, viewport.x - size.x - 24, 24.0]:
		position = Vector2(x, y)
		var bounds := Rect2(position, size)
		if not bounds.grow(44).has_point(hero) and not bounds.intersects(callout):
			break


func _draw() -> void:
	draw_style_box(get_theme_stylebox(&"panel", &"HudPanel"), Rect2(Vector2.ZERO, size))
	var font := get_theme_default_font()
	var color := STEEL if locked else GOLD
	draw_rect(Rect2(53, 10, 42, 34), color)
	draw_string(font, Vector2(53, 34), str(count), HORIZONTAL_ALIGNMENT_CENTER, 42, 20, INK)
	if has_echo:
		# A tiny sea-glass diamond on the count identifies an echo extension.
		for row in range(-3, 4):
			var half := 8 - absi(row) * 2
			draw_rect(Rect2(94 - half, 42 + row * 2, half * 2, 2), INK)
			draw_rect(Rect2(95 - half, 42 + row * 2, half * 2 - 2, 2), STEEL if locked else GLASS)
	if locked:
		draw_rect(Rect2(20, 12, 18, 22), STEEL, false, 4)
		draw_rect(Rect2(15, 23, 28, 18), STEEL)
		draw_rect(Rect2(27, 28, 4, 8), INK)
		draw_string(font, Vector2(109, 33), _hint, HORIZONTAL_ALIGNMENT_CENTER, 192, 18, STEEL)
		return
	var pulse := 0.5 + 0.5 * cos(_age * TAU)
	var bright := Color("b8a560").lerp(GOLD, pulse)
	for row in 5:
		for side: int in [-1, 1]:
			var x := 26 + side * row * 3
			draw_rect(Rect2(x, 12 + row * 3, 6, 6), bright)
			draw_rect(Rect2(x, 24 + row * 3, 6, 6), bright)
	if _age < POP_SECONDS:
		var rise := floorf(_age / POP_SECONDS * 9) * 2
		for x in [10, 46]:
			draw_rect(Rect2(x - 4, 18 - rise, 10, 2), GOLD)
			draw_rect(Rect2(x, 14 - rise, 2, 10), GOLD)
	draw_string(get_theme_font(&"font", &"DisplayHeading"), Vector2(110, 36), "LEVEL UP",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 24, GOLD)
	draw_string(font, Vector2(232, 33), _hint, HORIZONTAL_ALIGNMENT_CENTER, 80, 17, GOLD)


static func text_for(count: int, key_hint: String, waiting_reason: String) -> String:
	var title := "LEVEL UP" if count == 1 else "LEVEL UP ×%d" % count
	return "%s · %s" % [title, key_hint if waiting_reason.is_empty() else waiting_reason]

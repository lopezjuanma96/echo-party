class_name LevelUpIndicator
extends Control
## Only the chevrons pulse. The party counts stay legible over combat.

const GOLD := Color("ffe376")
const GLASS := Color("4ce2dc")
const INK := Color("101126")
const STEEL := Color("adc7dc")
const POP_SECONDS := 0.28

var count := 0
var has_echo := false
var locked := false
var _hint := ""
var _owners := ""
var _age := 0.0
## Every string of the last draw; `HudLedger` lets a test measure them.
var ledger := HudLedger.new()


func _process(delta: float) -> void:
	if visible and not locked:
		_age += delta
		queue_redraw()


func present(total: int, key_hint: String, waiting_reason: String, echo_pending: bool, owners := "") -> void:
	var hint := key_hint if waiting_reason.is_empty() else waiting_reason
	if total == count and _hint == hint and has_echo == echo_pending and _owners == owners:
		return
	if total > count:
		_age = 0.0
	count = total
	visible = count > 0
	_hint = hint
	_owners = owners
	locked = not waiting_reason.is_empty()
	has_echo = echo_pending
	accessibility_name = text_for(count, key_hint, waiting_reason) if visible else ""
	if has_echo:
		accessibility_name += " · Echo choice pending"
	if not owners.is_empty():
		accessibility_name += " · " + owners
	queue_redraw()


## Leave space for the hero and rising loot text near the bottom wall.
func place(notice_top: float, hero: Vector2, callout: Rect2, layout: HudLayout = null) -> void:
	var viewport := get_viewport_rect().size
	if not layout:
		layout = HudLayout.new(get_viewport_rect())
	var around := 44.0 * CameraDistance.zoom_of(self)
	layout.actors.append(Rect2(hero - Vector2.ONE * around, Vector2.ONE * around * 2.0))
	layout.actors.append(callout)
	# A crowded large HUD can leave no gap for the scaled card. A normal-sized one then
	# reads better than one lying over another panel.
	for factor: float in ([scale.x, 1.0] if scale.x > 1.0 else [scale.x]):
		scale = Vector2.ONE * factor
		var spot := _free_spot(viewport, notice_top, layout)
		if factor <= 1.0 or not layout.panels.any(func(panel: Rect2) -> bool: return panel.intersects(spot)):
			position = spot.position
			layout.panels.append(spot.grow(3))
			return


## The usual places first, then a sweep along the same row and the bottom edge, nearest
## the middle first. Overlaps only when nothing is clear.
func _free_spot(viewport: Vector2, notice_top: float, layout: HudLayout) -> Rect2:
	var extent := size * scale
	var y := minf(viewport.y - 10.0, notice_top - 8.0) - extent.y
	var center := (viewport.x - extent.x) * 0.5
	var spots: Array[Vector2] = [Vector2(center, y), Vector2(viewport.x - extent.x - 24, y),
		Vector2(24, y), Vector2(center, 112)]
	var sweep: Array[Vector2] = []
	for row: float in [y, viewport.y - 10.0 - extent.y]:
		for x in range(8, int(viewport.x - extent.x - 7), 24):
			sweep.append(Vector2(x, row))
	sweep.sort_custom(func(a: Vector2, b: Vector2) -> bool: return absf(a.x - center) < absf(b.x - center))
	return layout.best(extent, spots + sweep)


func _draw() -> void:
	ledger.clear()
	draw_style_box(get_theme_stylebox(&"panel", &"HudPanel"), Rect2(Vector2.ZERO, size))
	var color := STEEL if locked else GOLD
	draw_rect(Rect2(53, 10, 42, 34), color)
	ledger.text_centered(self, 74, 34, str(count), INK, 20, 42.0)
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
		ledger.text_centered(self, 205, 24, _hint, STEEL, 17, 192.0)
		ledger.text_centered(self, 205, 43, _owners, STEEL, 14, 192.0)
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
	ledger.text(self, Vector2(110, 27), "LEVEL UP", GOLD, 24, -1.0, Rect2(), false,
		get_theme_font(&"font", &"DisplayHeading"))
	ledger.text_centered(self, 272, 25, _hint, GOLD, 17, 80.0)
	ledger.text_centered(self, 209, 45, _owners, GLASS if has_echo else STEEL, 14, 198.0)


static func text_for(count: int, key_hint: String, waiting_reason: String) -> String:
	var title := "LEVEL UP" if count == 1 else "LEVEL UP ×%d" % count
	return "%s · %s" % [title, key_hint if waiting_reason.is_empty() else waiting_reason]

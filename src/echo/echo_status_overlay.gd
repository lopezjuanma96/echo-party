class_name EchoStatusOverlay
extends Node2D


## Glyph shape and colour per displayed intent. Shapes differ so intent does not
## depend on colour alone. `idle` draws nothing.
const INTENT_STYLES := {
	&"attack": {"glyph": &"cross", "color": Color("e5484d")},
	&"approach": {"glyph": &"chevron_toward", "color": Color("1bb6e0")},
	&"retreat": {"glyph": &"chevron_away", "color": Color("ff8a1f")},
	&"hold": {"glyph": &"bars", "color": Color("8a929e")},
	&"follow": {"glyph": &"dots", "color": Color("4d8bff")},
	&"regroup": {"glyph": &"ring_dot", "color": Color("4d8bff")},
	&"heal": {"glyph": &"plus", "color": Color("5bd98a")},
	&"cast": {"glyph": &"burst", "color": Color("4ce2dc")},
	&"interrupt": {"glyph": &"zigzag", "color": Color("ffd23f")},
	&"evade": {"glyph": &"diamond", "color": Color("ff6ad5")},
	&"block": {"glyph": &"shield", "color": Color("adc7dc")},
}
## Intents that draw a line from the echo to its target.
const LINE_INTENTS: Array[StringName] = [&"attack", &"approach", &"retreat", &"interrupt", &"heal", &"cast"]
const BAR_WIDTH := 48.0
const HALF_HEIGHT := 24.0
const HEALTH_BAR_Y := 30.0
const HEALTH_BAR_HEIGHT := 6.0
const COOLDOWN_BAR_Y := 37.0
const COOLDOWN_BAR_HEIGHT := 3.0
const GLYPH_CENTER := Vector2(-35.0, 34.0)
const PIP_CENTER := Vector2(36.0, 34.0)
const PIP_RADIUS := 5.0
const PIP_SPACING := 13.0
const BACKING_COLOR := Color(0.04, 0.06, 0.1, 0.85)
const TRACK_COLOR := Color(0.2, 0.23, 0.29, 1.0)
const COOLDOWN_COLOR := Color("f4a259")
const COOLDOWN_READY_COLOR := Color(0.72, 0.78, 0.88, 1.0)
const LINE_WIDTH := 2.0

var echo: EchoActor
var addressed := true
var full := true
var badge_rect := Rect2()
var track_rect := Rect2()
var _badge_at := Vector2.ZERO
var _track_offset := Vector2.ZERO


func place(layout: HudLayout, detailed: bool, recipient: int) -> void:
	# Suppress the standalone label even when actor physics is frozen.
	echo.get_node("EchoLabel").hide()
	full = detailed
	addressed = recipient in [PartyCommander.ADDRESS_ALL, echo.slot_index]
	# Everything here is in screen pixels about the echo, whose body shrinks with the camera.
	var at := echo.get_global_transform_with_canvas().origin
	var half := HALF_HEIGHT * CameraDistance.zoom_of(echo)
	var extent := Vector2((78 if full else 24) + (24 if echo.is_holding_position else 0), 24)
	var above := at - Vector2(extent.x / 2, half + 31.0)
	var past := 2.0 * half + 57.0
	badge_rect = layout.choose(extent, [above, above - Vector2(0, 31),
		above + Vector2(0, past), above - Vector2(0, 62), above + Vector2(0, past + 31.0)])
	_badge_at = badge_rect.position - at
	var below := at + Vector2(-44, half + 3.0)
	track_rect = layout.choose(Vector2(88, 18), [below, below + Vector2(0, 22),
		below + Vector2(0, 44), below - Vector2(0, 2.0 * half + 58.0), below + Vector2(0, 66)])
	# The track draws 26 px under the echo at zoom 1.0; keep it that close to the feet.
	_track_offset = track_rect.position - at - Vector2(-44, half + 2.0) - Vector2(0, HALF_HEIGHT - half)


static func draw_number(canvas: CanvasItem, box: Rect2, value: String, active: bool, enabled := true) -> void:
	canvas.draw_rect(box.grow(1), Color("101126"))
	canvas.draw_rect(box, Color("fffefa") if active else Color("174964") if enabled else Color("343451"))
	var color := Color("101126") if active else Color("c0ffef") if enabled else Color("adc7dc")
	canvas.draw_string(ThemeDB.fallback_font, box.position + Vector2(0, 18), value,
		HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 16, color)


func _ready() -> void:
	z_index = 4
	echo = get_parent() as EchoActor


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if echo == null:
		return
	if full:
		_draw_intent_line()
	var grow := CameraDistance.readable(self)
	CameraDistance.draw_at(self, Vector2.ZERO)
	if badge_rect.has_area():
		draw_rect(Rect2(_badge_at, badge_rect.size), BACKING_COLOR)
		draw_number(self, Rect2(_badge_at, Vector2(24, 24)), str(echo.slot_index + 1), addressed)
		if echo.is_holding_position:
			for x in [30, 38]:
				draw_rect(Rect2(_badge_at + Vector2(x, 5), Vector2(4, 14)), Color("ffe376"))
		if full:
			var level := "Lv %d" % echo.progression.level
			if not echo.get_pending_extension_levels().is_empty():
				level += "*"
			draw_string(ThemeDB.fallback_font, _badge_at + Vector2(53 if echo.is_holding_position else 29, 17), level,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("c0ffef"))
	CameraDistance.draw_at(self, _track_offset * grow)
	_draw_health_bar()
	_draw_cooldown_bar()
	_draw_ability_pip()
	_draw_intent_glyph()


static func health_color(fraction: float) -> Color:
	if fraction > 0.6:
		return Color("5bd98a")
	if fraction > 0.3:
		return Color("ffd23f")
	return Color("e5484d")


func _draw_bar(y: float, height: float, fraction: float, color: Color) -> void:
	var left := -BAR_WIDTH / 2.0
	draw_rect(Rect2(left - 1.0, y - 1.0, BAR_WIDTH + 2.0, height + 2.0), BACKING_COLOR)
	draw_rect(Rect2(left, y, BAR_WIDTH, height), TRACK_COLOR)
	var fill_width := roundf(BAR_WIDTH * clampf(fraction, 0.0, 1.0))
	if fill_width > 0.0:
		draw_rect(Rect2(left, y, fill_width, height), color)


func _draw_health_bar() -> void:
	var fraction := echo.health / maxf(echo.max_health, 1.0)
	_draw_bar(HEALTH_BAR_Y, HEALTH_BAR_HEIGHT, fraction, health_color(fraction))


func _draw_cooldown_bar() -> void:
	var remaining := echo.get_weapon_cooldown_fraction()
	var color := COOLDOWN_READY_COLOR if remaining <= 0.0 else COOLDOWN_COLOR
	_draw_bar(COOLDOWN_BAR_Y, COOLDOWN_BAR_HEIGHT, 1.0 - remaining, color)


## One pip per known spell, the first nearest the centre, each charging in its colour.
func _draw_ability_pip() -> void:
	var index := 0
	for spell_id in echo.get_spell_slots():
		var spell := echo.get_spell_definition(spell_id)
		if spell == null:
			continue
		_draw_spell_pip(PIP_CENTER + Vector2(PIP_SPACING * index, 0.0), spell)
		index += 1


func _draw_spell_pip(center: Vector2, spell: SpellDefinition) -> void:
	var charge := 1.0 - echo.get_spell_cooldown_fraction(spell.id)
	draw_circle(center, PIP_RADIUS + 1.0, BACKING_COLOR)
	if charge >= 1.0:
		draw_circle(center, PIP_RADIUS, spell.color)
		draw_arc(center, PIP_RADIUS, 0.0, TAU, 20, Color("c0ffef"), 1.0)
		return
	draw_circle(center, PIP_RADIUS, TRACK_COLOR)
	if charge > 0.02:
		var points := PackedVector2Array([center])
		var steps := maxi(int(ceil(charge * 24.0)), 2)
		for step in range(steps + 1):
			var angle := -PI / 2.0 + TAU * charge * float(step) / float(steps)
			points.append(center + Vector2.from_angle(angle) * PIP_RADIUS)
		draw_colored_polygon(points, spell.color)
	draw_arc(center, PIP_RADIUS, 0.0, TAU, 20, spell.color, 1.0)


func _draw_intent_line() -> void:
	var intent := echo.get_display_intent()
	var target := echo.get_display_target()
	if target == null or not LINE_INTENTS.has(intent):
		return
	var end := to_local(target.global_position)
	if end.length() < 24.0:
		return
	# Keep the centreline clear for the aim marker and incoming Slinger fire.
	var axis := end.normalized()
	var offset := axis.orthogonal() * 6.0
	var start := axis * minf(16.0, end.length() * 0.25) + offset
	end += offset - axis * minf(10.0, end.length() * 0.25)
	var color: Color = INTENT_STYLES[intent]["color"]
	draw_line(start, end, Color(BACKING_COLOR, 0.4), LINE_WIDTH + 2.0)
	draw_line(start, end, Color(color, 0.9), LINE_WIDTH)
	draw_circle(end, 4.0, Color(color, 0.9))


func _draw_intent_glyph() -> void:
	var intent := echo.get_display_intent()
	if not INTENT_STYLES.has(intent):
		return
	draw_circle(GLYPH_CENTER, 8.0, BACKING_COLOR)
	var toward := Vector2.RIGHT
	var target := echo.get_display_target()
	if target != null:
		toward = (target.global_position - echo.global_position).normalized()
	elif not echo.aim_direction.is_zero_approx():
		toward = echo.aim_direction
	draw_glyph(self, GLYPH_CENTER, intent, toward)


static func draw_glyph(canvas: CanvasItem, center: Vector2, intent: StringName, toward: Vector2) -> void:
	if not INTENT_STYLES.has(intent):
		return
	var style: Dictionary = INTENT_STYLES[intent]
	var color: Color = style["color"]
	match style["glyph"]:
		&"cross":
			canvas.draw_line(center + Vector2(-4, -4), center + Vector2(4, 4), color, 2.0)
			canvas.draw_line(center + Vector2(-4, 4), center + Vector2(4, -4), color, 2.0)
		&"chevron_toward":
			_draw_chevron(canvas, center, toward, color)
		&"chevron_away":
			_draw_chevron(canvas, center, -toward, color)
		&"bars":
			canvas.draw_line(center + Vector2(-2.5, -4), center + Vector2(-2.5, 4), color, 2.0)
			canvas.draw_line(center + Vector2(2.5, -4), center + Vector2(2.5, 4), color, 2.0)
		&"dots":
			for x in [-4.0, 0.0, 4.0]:
				canvas.draw_circle(center + Vector2(x, 0), 1.3, color)
		&"ring_dot":
			canvas.draw_arc(center, 4.5, 0.0, TAU, 16, color, 1.5)
			canvas.draw_circle(center, 1.3, color)
		&"plus":
			canvas.draw_line(center + Vector2(-4, 0), center + Vector2(4, 0), color, 2.0)
			canvas.draw_line(center + Vector2(0, -4), center + Vector2(0, 4), color, 2.0)
		&"burst":
			for index in 4:
				var axis := Vector2.from_angle(index * TAU / 4.0 + PI / 4.0)
				canvas.draw_line(center + axis * 1.5, center + axis * 5.5, color, 2.0)
			canvas.draw_circle(center, 1.5, color)
		&"diamond":
			var diamond := PackedVector2Array([
				center + Vector2(0, -5), center + Vector2(5, 0), center + Vector2(0, 5),
				center + Vector2(-5, 0), center + Vector2(0, -5),
			])
			canvas.draw_polyline(diamond, color, 2.0)
		&"shield":
			var outline := PackedVector2Array([
				center + Vector2(-4, -4), center + Vector2(4, -4), center + Vector2(4, 1),
				center + Vector2(0, 5), center + Vector2(-4, 1), center + Vector2(-4, -4),
			])
			canvas.draw_polyline(outline, color, 2.0)
		&"zigzag":
			var zigzag := PackedVector2Array([
				center + Vector2(-5, 3), center + Vector2(-2, -3), center + Vector2(1, 3),
				center + Vector2(5, -3),
			])
			canvas.draw_polyline(zigzag, color, 2.0)


static func _draw_chevron(canvas: CanvasItem, center: Vector2, direction: Vector2, color: Color) -> void:
	var side := direction.orthogonal()
	var tip := center + direction * 4.0
	var points := PackedVector2Array([
		center - direction * 3.0 + side * 4.0,
		tip,
		center - direction * 3.0 - side * 4.0,
	])
	canvas.draw_polyline(points, color, 2.0)

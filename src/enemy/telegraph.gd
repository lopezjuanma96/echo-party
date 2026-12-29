class_name Telegraph
extends Node2D
## Ground telegraph. Keep it as the first child of its enemy at z 0 so it draws
## above the arena floor and below the enemy body.


## White means "interruptible" elsewhere, and white vanishes on the light floor,
## so the last-moment flash is a dark, saturated crimson.
const FINAL_OUTLINE_COLOR := Color("40040c")
const FINAL_OUTLINE_WIDTH := 4.0

## Set for casts that can be interrupted. They are drawn with a dashed rim and a
## diagonal hatch over the fill; solid ground damage (a slam, a burst) never is,
## so the two read apart where they overlap.
var hex_field := false
var edge_override := Color.TRANSPARENT
var accent_override := Color.TRANSPARENT
var radius := 88.0
var fill_color := Color("db1a21")
var progress := 0.0
var outline_active := false
var active := false


func _process(_delta: float) -> void:
	if active:
		queue_redraw()


## `edge` and `accent` (when not transparent) replace the rim colours, so a cast
## that is not the Hexcaller's can still wear the interruptible pattern.
func show_area(
	area_radius: float,
	color: Color,
	is_hex := false,
	edge: Color = Color.TRANSPARENT,
	accent: Color = Color.TRANSPARENT
) -> void:
	edge_override = edge
	accent_override = accent
	hex_field = is_hex
	radius = area_radius
	fill_color = color
	progress = 0.0
	outline_active = false
	active = true
	visible = true
	queue_redraw()


func set_progress(value: float, show_outline: bool = false) -> void:
	progress = clampf(value, 0.0, 1.0)
	outline_active = show_outline
	active = true
	queue_redraw()


func clear() -> void:
	active = false
	visible = false
	queue_redraw()


func _draw() -> void:
	if not active:
		return
	# The outer edge never moves. An inner front grows from the locked centre.
	PixelFX.ring(self, radius * 0.5, radius, Color(fill_color, 0.14))
	var front := snappedf(radius * progress, 2.0)
	PixelFX.ring(self, front * 0.5, front, Color(fill_color, 0.28))
	var edge := Color("812567") if hex_field else Color("a12543")
	var accent := Color("ff87cd") if hex_field else Color("ff8471")
	if edge_override.a > 0.0:
		edge = edge_override
	if accent_override.a > 0.0:
		accent = accent_override
	if hex_field:
		_draw_dashed_rim(edge, accent)
		_draw_hatch(accent)
	else:
		PixelFX.ring(self, radius - 2, 4.0, edge)
		PixelFX.ring(self, radius - 5, 2.0, accent)
	var count := 6 if hex_field else 4
	for i in count:
		var axis := Vector2.from_angle(i * TAU / count)
		var point := (axis * (radius - 8)).snapped(Vector2(2, 2))
		if hex_field:
			# Six floating lozenges echo the caster's shell.
			for y in range(-6, 7, 2):
				var half := 8 - absi(y)
				draw_rect(Rect2(point + Vector2(-half, y), Vector2(half * 2, 2)), edge)
			draw_rect(Rect2(point - Vector2(2, 2), Vector2(4, 6)), accent)
		else:
			# Four blunt teeth point inward around a slam.
			for j in range(4):
				var tip := point - axis * (j * 2)
				var span := axis.orthogonal() * (10 - 2 * j)
				draw_line(tip - span, tip + span, edge, 2.0)
	if outline_active:
		PixelFX.ring(self, radius, FINAL_OUTLINE_WIDTH, FINAL_OUTLINE_COLOR)


const DASHES := 20
const DASH_FILL := 0.55
const HATCH_SPACING := 20.0


func _draw_dashed_rim(edge: Color, accent: Color) -> void:
	for index in DASHES:
		var start := TAU * float(index) / float(DASHES)
		var points := PackedVector2Array()
		for step in 5:
			var angle := start + TAU / float(DASHES) * DASH_FILL * float(step) / 4.0
			points.append((Vector2.from_angle(angle) * (radius - 3.0)).snapped(Vector2(2, 2)))
		draw_polyline(points, edge, 5.0)
		draw_polyline(points, accent, 2.0)


func _draw_hatch(accent: Color) -> void:
	var line_color := Color(accent, 0.5)
	var reach := radius - 8.0
	var along := Vector2(1.0, -1.0).normalized()
	var across := Vector2(1.0, 1.0).normalized()
	var offset := -reach
	while offset <= reach:
		var half := sqrt(maxf(reach * reach - offset * offset, 0.0))
		if half > 4.0:
			var centre := across * offset
			draw_line(
				(centre - along * half).snapped(Vector2(2, 2)),
				(centre + along * half).snapped(Vector2(2, 2)),
				line_color, 2.0
			)
		offset += HATCH_SPACING

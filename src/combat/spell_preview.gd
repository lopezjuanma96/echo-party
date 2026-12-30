class_name SpellPreview
extends Node2D
## World-space aim feedback. The caller supplies the resolved point or unit,
## including validity. No cursor sampling or targeting decisions live here.

const GRID := Vector2(2, 2)
const GOLD := Color("ffe376")
const INVALID := Color("adc7dc")

var _id: StringName
var _origin: Vector2
var _range := 0.0
var _center: Vector2
var _radius := 0.0
var _target: Node2D
var _unit := false
var _valid := true
var _reticle := Vector2.INF
var _reticle_valid := true
var _hint := ""
var _hint_at := Vector2.ZERO


func _ready() -> void:
	top_level = true
	z_as_relative = false
	set_process(false)


func show_range(origin: Vector2, cast_range: float) -> void:
	_origin = origin
	_range = cast_range
	visible = true
	queue_redraw()


func show_area(center: Vector2, radius: float, valid: bool, id: StringName = &"") -> void:
	_id = id
	_center = center
	_radius = radius
	_target = null
	_unit = false
	_valid = valid
	set_process(false)
	visible = true
	queue_redraw()


func show_target(target: Node2D, valid: bool, id: StringName = &"") -> void:
	_id = id
	_target = target
	_unit = true
	_valid = valid
	_radius = 0.0
	set_process(is_instance_valid(target))
	visible = true
	queue_redraw()


## A pad's reticle: a small cross on the point the stick has chosen.
func show_reticle(point: Vector2, valid: bool) -> void:
	_reticle = point
	_reticle_valid = valid
	visible = true
	queue_redraw()


## One line of what the buttons do, under the caster.
func show_hint(at: Vector2, text: String) -> void:
	_hint_at = at
	_hint = text
	visible = true
	queue_redraw()


func clear() -> void:
	_reticle = Vector2.INF
	_hint = ""
	_target = null
	_unit = false
	_radius = 0.0
	_range = 0.0
	_valid = true
	set_process(false)
	hide()
	queue_redraw()


func _process(_delta: float) -> void:
	if not is_instance_valid(_target):
		set_process(false)
	queue_redraw()


func _draw() -> void:
	if _range > 0.0:
		_dots(to_local(_origin).snapped(GRID), _range, PixelFX.SEA)
	if _unit:
		if not is_instance_valid(_target):
			_cross_out(to_local(_origin).snapped(GRID) + Vector2(0, 44))
			return
		var friend := _target.is_in_group(&"friendly_actors")
		var point := to_local(_target.global_position).snapped(GRID)
		var tint := PixelFX.SEA if friend else GOLD
		_brackets(point, tint if _valid else INVALID, 36 if friend else 48)
		if not _valid:
			_cross_out(point + Vector2(0, 44))
		elif _id in [&"chain_spark", &"blessing"]:
			CourtIcon.draw_spell(self, _id, point + Vector2(0, 48))
		elif friend:
			PixelFX.cross(self, point + Vector2(0, 42), tint)
	elif _radius > 0.0:
		var point := to_local(_center).snapped(GRID)
		if _valid:
			PixelFX.ring(self, _radius / 2, _radius, Color(PixelFX.SEA, 0.06), point)
			PixelFX.ring(self, _radius - 2, 4, PixelFX.INK, point)
			PixelFX.ring(self, _radius - 1, 2, GOLD, point)
			if _id in [&"challenge", &"bell_breaker", &"ember_wall", &"still_air"]:
				CourtIcon.draw_spell(self, _id, point + Vector2(0, -_radius), 2)
			if _range > 0.0:
				# Only a placed area marks its centre; around the caster it hides them.
				_brackets(point, GOLD, 20)
		else:
			_dots(point, _radius, INVALID)
			_cross_out(point)
			_cross_out(point + Vector2(0, _radius))
	if _reticle != Vector2.INF:
		_draw_reticle()
	if not _hint.is_empty():
		_draw_hint()


func _draw_reticle() -> void:
	CameraDistance.draw_at(self, to_local(_reticle).snapped(GRID))
	var tint := GOLD if _reticle_valid else INVALID
	var arms := [
		Rect2(-16, -2, 10, 4), Rect2(6, -2, 10, 4), Rect2(-2, -16, 4, 10), Rect2(-2, 6, 4, 10),
		Rect2(-2, -2, 4, 4),
	]
	for border in [2, 0]:
		for arm: Rect2 in arms:
			draw_rect(arm.grow(border), PixelFX.INK if border else tint)
	draw_set_transform(Vector2.ZERO)


## Under the caster's feet, 76 px below its middle at zoom 1.0.
func _draw_hint() -> void:
	var font := ThemeDB.fallback_font
	CameraDistance.draw_at(self, to_local(_hint_at).snapped(GRID) + Vector2(0, 24))
	var at := Vector2(-110, 52)
	draw_string_outline(font, at, _hint, HORIZONTAL_ALIGNMENT_CENTER, 220, 14, 4, PixelFX.INK)
	draw_string(font, at, _hint, HORIZONTAL_ALIGNMENT_CENTER, 220, 14, GOLD)
	draw_set_transform(Vector2.ZERO)


func _dots(center: Vector2, radius: float, tint: Color) -> void:
	var count := maxi(12, roundi(TAU * radius / 64.0) * 4)
	for i in count:
		var at := center + (Vector2.from_angle(i * TAU / count) * radius).snapped(GRID)
		var dot := Rect2(at - GRID, GRID * 2) if i % 4 == 0 else Rect2(at, GRID)
		draw_rect(dot.grow(2), Color(PixelFX.INK, 0.76))
		draw_rect(dot, tint)


func _brackets(point: Vector2, tint: Color, offset: int) -> void:
	# Square side brackets leave the interrupt ring and numbered focus corners free.
	for side in [-1, 1]:
		var at := point + Vector2(offset * side, 0)
		for border in [2, 0]:
			var color := PixelFX.INK if border else tint
			draw_rect(Rect2(at - Vector2(2, 16), Vector2(4, 32)).grow(border), color)
			for end in [-16, 12]:
				var bar := Rect2(at + Vector2(-10 if side > 0 else -2, end), Vector2(12, 4))
				draw_rect(bar.grow(border), color)


func _cross_out(point: Vector2) -> void:
	for border in [2, 0]:
		for i in range(-8, 10, 2):
			for side in [-1, 1]:
				var dot := Rect2(point + Vector2(i, i * side) - GRID, GRID * 2)
				draw_rect(dot.grow(border), PixelFX.INK if border else INVALID)

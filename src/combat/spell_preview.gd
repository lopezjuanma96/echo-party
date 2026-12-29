class_name SpellPreview
extends Node2D
## World-space aim feedback. The caller supplies the resolved point or unit,
## including validity. No cursor sampling or targeting decisions live here.

const GRID := Vector2(2, 2)
const GOLD := Color("ffe376")
const INVALID := Color("adc7dc")

var _origin: Vector2
var _range := 0.0
var _center: Vector2
var _radius := 0.0
var _target: Node2D
var _unit := false
var _valid := true


func _ready() -> void:
	top_level = true
	z_as_relative = false
	set_process(false)


func show_range(origin: Vector2, cast_range: float) -> void:
	_origin = origin
	_range = cast_range
	visible = true
	queue_redraw()


func show_area(center: Vector2, radius: float, valid: bool) -> void:
	_center = center
	_radius = radius
	_target = null
	_unit = false
	_valid = valid
	set_process(false)
	visible = true
	queue_redraw()


func show_target(target: Node2D, valid: bool) -> void:
	_target = target
	_unit = true
	_valid = valid
	_radius = 0.0
	set_process(is_instance_valid(target))
	visible = true
	queue_redraw()


func clear() -> void:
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
		elif friend:
			PixelFX.cross(self, point + Vector2(0, 42), tint)
	elif _radius > 0.0:
		var point := to_local(_center).snapped(GRID)
		if _valid:
			PixelFX.ring(self, _radius / 2, _radius, Color(PixelFX.SEA, 0.06), point)
			PixelFX.ring(self, _radius - 2, 4, PixelFX.INK, point)
			PixelFX.ring(self, _radius - 1, 2, GOLD, point)
			if _range > 0.0:
				# Only a placed area marks its centre; around the caster it hides them.
				_brackets(point, GOLD, 20)
		else:
			_dots(point, _radius, INVALID)
			_cross_out(point)
			_cross_out(point + Vector2(0, _radius))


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

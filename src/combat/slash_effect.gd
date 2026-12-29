extends Node2D


const CourtEffects := preload("res://src/combat/court_effects.gd")
const LIFETIME := 0.14
var _id: StringName
var thrust := false
var time_left := LIFETIME
var arc_radius := 72.0
var arc_half_angle := deg_to_rad(10.0)


func _ready() -> void:
	z_index = 1
	queue_redraw()


func configure(attack_range: float, arc_degrees: float, weapon_id: StringName) -> void:
	_id = weapon_id
	thrust = weapon_id == &"lance"
	arc_radius = attack_range
	arc_half_angle = deg_to_rad(arc_degrees / 2.0)
	queue_redraw()


func _process(delta: float) -> void:
	time_left -= delta
	if _id in [&"greatsword_whirl", &"storm_burst", &"shield"]:
		queue_redraw()
	modulate.a = maxf(time_left / LIFETIME, 0.0)
	if time_left <= 0.0:
		queue_free()


func _draw() -> void:
	if thrust:
		# Leave the centre of the attacker clear. The point ends at actual reach.
		var tip := Vector2(arc_radius, 0)
		draw_line(Vector2(30, 0), tip, PixelFX.INK, 8.0)
		draw_line(Vector2(30, 0), tip, PixelFX.SEA, 4.0)
		for side in [-1, 1]:
			var wing := tip + Vector2(-24, 12 * side)
			draw_line(wing, tip, PixelFX.INK, 8.0)
			draw_line(wing, tip, PixelFX.SEA, 4.0)
		draw_line(tip - Vector2(32, 0), tip, PixelFX.LIGHT, 2.0)
		return
	# Stamp a tapered crescent on the world grid, irrespective of aim angle.
	draw_set_transform(Vector2.ZERO, -rotation)
	if _id in [&"greatsword_whirl", &"storm_burst", &"shield"]:
		CourtEffects.swing(self, _id, rotation, arc_half_angle, arc_radius, 1.0 - time_left / LIFETIME)
		return
	var steps := maxi(1, ceili(arc_radius * 2.0 * arc_half_angle))
	for i in steps + 1:
		var t := float(i) / steps
		var axis := Vector2.from_angle(rotation + lerpf(-arc_half_angle, arc_half_angle, t))
		var width := roundi(4.0 * sin(t * PI))
		for j in width + 2:
			var point := (axis * (arc_radius - j * 2)).snapped(Vector2(2, 2))
			var color := PixelFX.SEA
			if j == 0 or j == width + 1:
				color = PixelFX.INK
			elif j == 1 and width >= 2:
				color = PixelFX.LIGHT
			draw_rect(Rect2(point, Vector2(2, 2)), color)

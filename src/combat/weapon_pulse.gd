class_name WeaponPulse
extends Node2D
## A ring that spreads out from where a weapon rang, with a blocky spoke every few
## degrees so it reads without its colour. Presentation only.

const LIFETIME := 0.35

var radius := 100.0
var tint := PixelFX.SEA
var time_left := LIFETIME


static func spawn(actor: Node2D, ring_radius: float, color: Color) -> void:
	var parent := actor.get_tree().current_scene
	if parent == null:
		return
	var pulse := WeaponPulse.new()
	pulse.radius = ring_radius
	pulse.tint = color
	pulse.z_index = 1
	parent.add_child(pulse)
	pulse.add_to_group(HeroActor.TRANSIENT_COMBAT_GROUP)
	pulse.global_position = actor.global_position


func _process(delta: float) -> void:
	time_left -= delta
	if time_left <= 0.0:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var progress := 1.0 - time_left / LIFETIME
	var distance := radius * (0.3 + 0.7 * progress)
	modulate.a = time_left / LIFETIME
	PixelFX.ring(self, distance, 6.0, PixelFX.INK)
	PixelFX.ring(self, distance, 2.0, tint)
	for index in 8:
		var axis := Vector2.from_angle(index * TAU / 8.0)
		var tip := (axis * distance).snapped(Vector2(2, 2))
		draw_rect(Rect2(tip - Vector2(3, 3), Vector2(6, 6)), PixelFX.INK)
		draw_rect(Rect2(tip - Vector2(1, 1), Vector2(2, 2)), tint)

class_name HitEffect
extends Node2D
## Short, deterministic sparks. A Staff hit also traces the splash boundary.

const LIFETIME := 0.18

var time_left := LIFETIME
var incoming := false
var splash_radius := 0.0


static func spawn(actor: Node2D, hostile: bool, radius := 0.0) -> void:
	if not actor.is_inside_tree():
		return
	var parent := actor.get_tree().current_scene
	if parent == null:
		return
	var effect := HitEffect.new()
	effect.incoming = hostile
	effect.splash_radius = radius
	effect.z_index = 1
	parent.add_child(effect)
	effect.add_to_group(HeroActor.TRANSIENT_COMBAT_GROUP)
	effect.global_position = actor.global_position


func _process(delta: float) -> void:
	time_left -= delta
	if time_left <= 0.0:
		queue_free()
		return
	modulate.a = minf(1.0, time_left / LIFETIME * 2.0)
	queue_redraw()


func _draw() -> void:
	var progress := 1.0 - time_left / LIFETIME
	var color := Color("ff8471") if incoming else PixelFX.SEA
	var distance := 14.0 + progress * 20.0
	if splash_radius > 0.0:
		distance = splash_radius * (0.4 + 0.6 * progress)
		PixelFX.ring(self, splash_radius, 2.0, Color("4a3381"))
		PixelFX.ring(self, distance, 4.0, PixelFX.SEA)
		color = Color("c9a1ff")
	for i in 6:
		var axis := Vector2.from_angle((i + 0.5) * TAU / 6.0)
		var tip := (axis * distance).snapped(Vector2(2, 2))
		var base := tip - axis * (12.0 - 8.0 * progress)
		draw_line(base, tip, PixelFX.INK, 6.0)
		draw_line(base, tip, color, 3.0)

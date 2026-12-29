class_name LostClapper
extends Node2D
## The `find` objective's prop. The hero picks it up by walking onto it; it draws a
## ring that pulses once the hero is near, so an exploring player sees it in time.

const CourtProps := preload("res://src/main/court_props.gd")

signal found(clapper: LostClapper)

const PICKUP_RADIUS := 44.0
const GLOW_RADIUS := 380.0
const GOLD := Color("ffe376")
const INK := Color("17172d")

var hero: HeroActor
var is_found := false
var _age := 0.0


func _ready() -> void:
	add_to_group(&"lost_clappers")
	z_index = 1


func _process(delta: float) -> void:
	_age += delta
	queue_redraw()


func step() -> void:
	if is_found or not is_instance_valid(hero) or hero.is_defeated:
		return
	if hero.global_position.distance_to(global_position) <= PICKUP_RADIUS:
		is_found = true
		found.emit(self)


## A bell on a stem: a dome with a clapper below it, ringed when the hero is close.
func _draw() -> void:
	if is_found:
		return
	var near := is_instance_valid(hero) and hero.global_position.distance_to(global_position) < GLOW_RADIUS
	if near:
		var pulse := fmod(_age, 1.2) / 1.2
		draw_arc(Vector2.ZERO, 24.0 + pulse * 30.0, 0.0, TAU, 24, Color(GOLD, 1.0 - pulse), 3.0)
	if CourtProps.draw(self, &"lost_clapper"):
		return
	var dome := PackedVector2Array([
		Vector2(-14, 8), Vector2(-12, -6), Vector2(0, -16), Vector2(12, -6), Vector2(14, 8),
	])
	draw_colored_polygon(dome, GOLD)
	draw_polyline(PackedVector2Array(Array(dome) + [dome[0]]), INK, 3.0)
	draw_circle(Vector2(0, 14), 4.0, INK)

class_name EliteMark
extends Node2D
## A diamond with a ring over the `hunt` objective's marked enemy. It is a child of
## the enemy, so it leaves with it.

const GOLD := Color("ffe376")
const INK := Color("17172d")

var _age := 0.0


func _ready() -> void:
	position = Vector2(0.0, -58.0)
	z_index = 4


func _process(delta: float) -> void:
	_age += delta
	queue_redraw()


func _draw() -> void:
	var bob := sin(_age * 4.0) * 3.0
	var diamond := PackedVector2Array([
		Vector2(0, -12 + bob), Vector2(10, bob), Vector2(0, 12 + bob), Vector2(-10, bob),
	])
	draw_colored_polygon(diamond, GOLD)
	draw_polyline(PackedVector2Array(Array(diamond) + [diamond[0]]), INK, 3.0)
	draw_arc(Vector2(0, 58), 38.0, 0.0, TAU, 28, GOLD, 3.0)

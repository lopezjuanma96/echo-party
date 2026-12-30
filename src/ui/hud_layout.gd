class_name HudLayout
extends RefCounted
## All reservations are in logical viewport coordinates, including camera motion.
var screen: Rect2
var panels: Array[Rect2] = []
var actors: Array[Rect2] = []


func _init(view: Rect2) -> void:
	screen = view.grow(-4)


## Prefer the first clear position. Never cover another panel to dodge an actor.
func choose(extent: Vector2, candidates: Array[Vector2]) -> Rect2:
	var rect := best(extent, candidates)
	panels.append(rect.grow(3))
	return rect


## The same choice without reserving the place.
func best(extent: Vector2, candidates: Array[Vector2]) -> Rect2:
	var found := Rect2()
	var score := INF
	for at in candidates:
		var rect := Rect2(at.round().clamp(screen.position, screen.end - extent), extent)
		var cost := 0.0
		for panel in panels:
			if panel.intersects(rect):
				cost += 1000000.0 + panel.intersection(rect).get_area()
		for actor in actors:
			if actor.intersects(rect):
				cost += actor.intersection(rect).get_area()
		if cost < score:
			found = rect
			score = cost
		if cost == 0:
			break
	return found

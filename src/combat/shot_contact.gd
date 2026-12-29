class_name ShotContact
extends RefCounted
## Which of several bodies a projectile hits when it reaches them in the same
## physics frame. The engine reports them in an order that depends on what ran
## earlier in the process, so the choice is made here: something that can be hurt
## before a wall, then the first one along the flight, then spawn order, then name.


static func first(touched: Array[Node2D], direction: Vector2) -> Node2D:
	var best: Node2D
	for body: Variant in touched:
		if not is_instance_valid(body) or (body as Node2D).is_queued_for_deletion():
			continue
		if best == null or _comes_before(body, best, direction):
			best = body
	return best


static func _comes_before(a: Node2D, b: Node2D, direction: Vector2) -> bool:
	var a_hurts := a.has_method(&"take_damage")
	if a_hurts != b.has_method(&"take_damage"):
		return a_hurts
	var a_along := a.global_position.dot(direction)
	var b_along := b.global_position.dot(direction)
	if not is_equal_approx(a_along, b_along):
		return a_along < b_along
	if a is EnemyActor and b is EnemyActor and a.stable_spawn_order != b.stable_spawn_order:
		return a.stable_spawn_order < b.stable_spawn_order
	return a.name.naturalnocasecmp_to(b.name) < 0

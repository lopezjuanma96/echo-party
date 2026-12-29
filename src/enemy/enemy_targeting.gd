class_name EnemyTargeting
extends RefCounted
## Who an enemy picks and what it may hit. Every enemy asks here (never the group
## directly), so a rule that changes targets, such as a taunt, hooks in once:
## `nearest_friendly` and `weakest_friendly` choose, `_is_valid_target` filters,
## and `friendlies_in_circle` is the one place area damage looks for victims.

## Half of the area the player can see around the hero, in world pixels. Ranged
## enemies only begin an attack inside it, so nothing hits from off screen.
const VIEW_HALF_EXTENT := Vector2(600.0, 320.0)


static func nearest_friendly(source: Node2D) -> Node2D:
	if source == null or not source.is_inside_tree():
		return null
	var taunter := Taunt.holder(source)
	if taunter != null:
		return taunter
	var best: Node2D
	var best_distance_squared := INF
	for actor_node in source.get_tree().get_nodes_in_group(&"friendly_actors"):
		var actor := actor_node as Node2D
		if not _is_valid_target(actor):
			continue
		var distance_squared := source.global_position.distance_squared_to(actor.global_position)
		if (
			distance_squared < best_distance_squared
			or (
				is_equal_approx(distance_squared, best_distance_squared)
				and (best == null or actor.name.naturalnocasecmp_to(best.name) < 0)
			)
		):
			best = actor
			best_distance_squared = distance_squared
	return best


## Lowest health fraction within `max_dist`; ties go to the nearer actor, then
## to natural node-name order.
static func weakest_friendly(source: Node2D, max_dist: float) -> Node2D:
	if source == null or not source.is_inside_tree():
		return null
	var taunter := Taunt.holder(source)
	if taunter != null:
		return taunter
	var best: Node2D
	var best_fraction := INF
	var best_distance_squared := INF
	for actor_node in source.get_tree().get_nodes_in_group(&"friendly_actors"):
		var actor := actor_node as Node2D
		if not _is_valid_target(actor):
			continue
		var distance_squared := source.global_position.distance_squared_to(actor.global_position)
		if distance_squared > max_dist * max_dist:
			continue
		var maximum_health := float(actor.get("max_health"))
		if maximum_health <= 0.0:
			continue
		var health_fraction := float(actor.get("health")) / maximum_health
		var is_tie := is_equal_approx(health_fraction, best_fraction)
		if (
			health_fraction < best_fraction and not is_tie
			or (
				is_tie
				and (
					distance_squared < best_distance_squared
					or (
						is_equal_approx(distance_squared, best_distance_squared)
						and actor.name.naturalnocasecmp_to(best.name) < 0
					)
				)
			)
		):
			best = actor
			best_fraction = health_fraction
			best_distance_squared = distance_squared
	return best


## The active hero: the friendly that is not an echo. Null when there is none.
static func active_hero(source: Node) -> Node2D:
	if source == null or not source.is_inside_tree():
		return null
	for actor_node in source.get_tree().get_nodes_in_group(&"friendly_actors"):
		var actor := actor_node as Node2D
		if actor != null and not actor is EchoActor and not actor.is_queued_for_deletion():
			return actor
	return null


## Whether `source` stands inside the area visible around the hero. Without a
## hero (a bare fixture) everything counts as visible.
static func in_hero_view(source: Node2D) -> bool:
	var hero := active_hero(source)
	if hero == null:
		return true
	var offset := source.global_position - hero.global_position
	return absf(offset.x) <= VIEW_HALF_EXTENT.x and absf(offset.y) <= VIEW_HALF_EXTENT.y


## Every living friendly whose centre is within `radius` of `center`, in node-name
## order, so area damage lands the same way every time.
static func friendlies_in_circle(source: Node, center: Vector2, radius: float) -> Array[Node2D]:
	var found: Array[Node2D] = []
	if source == null or not source.is_inside_tree():
		return found
	for actor_node in source.get_tree().get_nodes_in_group(&"friendly_actors"):
		var actor := actor_node as Node2D
		if _is_valid_target(actor) and center.distance_to(actor.global_position) <= radius:
			found.append(actor)
	found.sort_custom(func(a: Node2D, b: Node2D) -> bool: return a.name.naturalnocasecmp_to(b.name) < 0)
	return found


static func _is_valid_target(actor: Node2D) -> bool:
	return (
		actor != null
		and not actor.is_queued_for_deletion()
		and not bool(actor.get("is_defeated"))
	)

class_name ObjectivePriority
extends RefCounted
## What an echo prefers to hit when the room has an objective prop. Only frontline
## echoes (the Vanguard) are steered; every other echo keeps its usual choice, and
## a holding echo already hits whatever reaches its post, the totem or the bell's
## attackers included. Pure in the candidates and positions: no random numbers.

## A Vanguard goes for the totem once nothing else is this close to it.
const TOTEM_ENGAGE_CLEARANCE := 220.0
## It guards the bell against attackers within this of the bell.
const BELL_GUARD_RADIUS := 700.0


## A target from `pool` the echo should take instead of the nearest, or null.
static func target_for(echo: EchoActor, pool: Array[Node2D]) -> Node2D:
	if pool.is_empty() or echo.is_holding_position:
		return null
	if JobCatalog.get_posture(echo.job_id) != &"frontline":
		return null
	var bell := _bell(echo)
	if bell != null:
		return _nearest_to(bell.global_position, pool, BELL_GUARD_RADIUS, false)
	var nearest_totem: Node2D
	for candidate in pool:
		if candidate is HexTotem:
			if nearest_totem == null or _closer(echo, candidate, nearest_totem):
				nearest_totem = candidate
		elif echo.global_position.distance_to(candidate.global_position) <= TOTEM_ENGAGE_CLEARANCE:
			return null
	return nearest_totem


static func _closer(echo: Node2D, a: Node2D, b: Node2D) -> bool:
	return echo.global_position.distance_squared_to(a.global_position) < echo.global_position.distance_squared_to(b.global_position)


static func _bell(echo: EchoActor) -> OldBell:
	for node in echo.get_tree().get_nodes_in_group(&"friendly_actors"):
		if node is OldBell and not (node as OldBell).is_defeated:
			return node
	return null


## The enemy nearest `point` within `radius`, ties to the lower spawn order.
static func _nearest_to(point: Vector2, pool: Array[Node2D], radius: float, include_props: bool) -> Node2D:
	var best: Node2D
	var best_distance := radius
	for candidate in pool:
		if candidate is HexTotem and not include_props:
			continue
		var distance := point.distance_to(candidate.global_position)
		if distance < best_distance or (best != null and is_equal_approx(distance, best_distance) and _order(candidate) < _order(best)):
			best = candidate
			best_distance = distance
	return best


static func _order(node: Node2D) -> int:
	var order: Variant = node.get("stable_spawn_order")
	return int(order) if order != null else 0

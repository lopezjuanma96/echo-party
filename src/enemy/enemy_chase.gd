class_name EnemyChase
extends RefCounted
## Steering shared by every chaser: stop at body contact with the target, take a
## stable place around it, and keep off other enemies instead of stacking on the
## same pixel. No clock and no random draws, so the same positions always give
## the same step.

const GOLDEN_ANGLE := 2.39996323
## How far inside the target's body a chaser stops. Its contact area still
## overlaps the target there, so it keeps hitting, but it no longer sits under it.
const CONTACT_INSET := 16.0
## Chasers closer than this many gaps start curving toward their own place, and
## are on it from 1.5 gaps away.
const SLOT_BLEND_GAPS := 4.0
const SEPARATION_SLACK := 4.0


## Where around the target this enemy prefers to stand, as a unit vector.
static func slot_direction(enemy: EnemyActor) -> Vector2:
	return Vector2.from_angle(float(enemy.stable_spawn_order) * GOLDEN_ANGLE)


static func contact_gap(enemy: EnemyActor) -> float:
	return enemy.get_body_radius() + CONTACT_INSET


static func in_contact(enemy: EnemyActor, target: Node2D) -> bool:
	return enemy.global_position.distance_to(target.global_position) <= contact_gap(enemy) + 2.0


## The velocity for one chase step toward `target` at `speed`.
static func velocity(enemy: EnemyActor, target: Node2D, speed: float) -> Vector2:
	var gap := contact_gap(enemy)
	var aim := target.global_position
	var distance := enemy.global_position.distance_to(aim)
	var blend := clampf((gap * SLOT_BLEND_GAPS - distance) / (gap * (SLOT_BLEND_GAPS - 1.5)), 0.0, 1.0)
	var goal := aim + slot_direction(enemy) * gap
	goal = aim.lerp(goal, blend)
	var to_goal := goal - enemy.global_position
	if distance <= gap + 2.0 and to_goal.length() < 6.0:
		return Vector2.ZERO
	var direction := to_goal.normalized() if not to_goal.is_zero_approx() else Vector2.ZERO
	var push := separation(enemy)
	var combined := direction + push
	if combined.is_zero_approx():
		return Vector2.ZERO
	var arrive := minf(1.0, to_goal.length() / 24.0) if push.is_zero_approx() else 1.0
	return combined.normalized() * speed * arrive


## A push away from every other enemy this one overlaps, stronger the deeper the
## overlap. Zero when nobody is that close.
static func separation(enemy: EnemyActor) -> Vector2:
	var push := Vector2.ZERO
	if not enemy.is_inside_tree():
		return push
	var own_radius := enemy.get_body_radius()
	for other_node in enemy.get_tree().get_nodes_in_group(&"enemies"):
		var other := other_node as EnemyActor
		if other == null or other == enemy or other.is_queued_for_deletion():
			continue
		var reach := own_radius + other.get_body_radius() + SEPARATION_SLACK
		var offset := enemy.global_position - other.global_position
		var distance := offset.length()
		if distance >= reach:
			continue
		var away := offset / distance if distance > 0.001 else slot_direction(enemy)
		push += away * (1.0 - distance / reach)
	return push

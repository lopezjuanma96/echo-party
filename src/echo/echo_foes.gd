class_name EchoFoes
extends RefCounted
## What an echo does about the newer enemies, as pure functions of the actors it is
## given: no clock, no random draws. Which of them to go for first, how to reach a
## guarded Shieldbearer's flank, and the threats an echo cannot see in the ground.

## An echo goes for a Chanter or Bellringer only when one is this close to it.
const PRIORITY_REACH := 520.0
## Attacks from beyond the guard's arc plus this much get through.
const FLANK_MARGIN := deg_to_rad(15.0)
const FLANK_DISTANCE_SHARE := 0.8
const FLANK_MIN_DISTANCE := 60.0
const PRIORITY_IDS: Array[StringName] = [&"chanter", &"bellringer"]


## Narrows a target pool to the enemies worth going for first: a Chanter that is
## shielding something, else a Bellringer, when one stands within reach.
static func prefer(echo: Node2D, pool: Array[Node2D]) -> Array[Node2D]:
	for priority_id in PRIORITY_IDS:
		var chosen: Array[Node2D] = []
		for candidate in pool:
			var enemy := candidate as EnemyActor
			if (
				enemy != null
				and enemy.enemy_id == priority_id
				and echo.global_position.distance_to(enemy.global_position) <= PRIORITY_REACH
				and (priority_id != &"chanter" or _has_wards(enemy))
			):
				chosen.append(enemy)
		if not chosen.is_empty():
			return chosen
	return pool


static func _has_wards(chanter: EnemyActor) -> bool:
	var linked: Variant = chanter.get(&"linked")
	return linked is Array and not (linked as Array).is_empty()


## What to do about a guarded target, or {} when nothing special: attack as usual.
## {"weapon": id} means break the guard with that interrupting weapon (in range and
## ready); {"direction": unit} means walk around to its flank and hold fire.
static func guard_step(actor: EchoActor, target: Node2D, distance: float) -> Dictionary:
	var bearer := target as EnemyActor
	if bearer == null or not bearer.has_method(&"guards_against") or not bool(bearer.call(&"is_guard_up")):
		return {}
	var facing: Vector2 = bearer.get(&"facing")
	var offset := actor.global_position - target.global_position
	if offset.is_zero_approx():
		return {}
	var half_arc: float = bearer.call(&"get_guard_half_arc")
	if absf(facing.angle_to(offset)) > half_arc + FLANK_MARGIN:
		return {}
	var breaker := actor.get_interrupt_weapon_id()
	if breaker != &"" and actor.can_attack_with(breaker):
		var weapon := WeaponCatalog.get_weapon(breaker)
		if weapon != null and distance <= weapon.attack_range:
			return {"weapon": breaker}
	var radial := offset.normalized()
	var back_side := signf(angle_difference(offset.angle(), (-facing).angle()))
	var tangent := radial.rotated(back_side * PI * 0.5)
	var reach := _preferred_reach(actor)
	var pull := clampf((offset.length() - reach) / reach, -0.5, 0.5)
	return {"direction": (tangent - radial * pull).normalized()}


static func _preferred_reach(actor: EchoActor) -> float:
	var longest := 0.0
	for weapon_id in actor.weapon_loadout:
		var weapon := WeaponCatalog.get_weapon(weapon_id)
		if weapon != null:
			longest = maxf(longest, weapon.attack_range)
	return maxf(longest * FLANK_DISTANCE_SHARE, FLANK_MIN_DISTANCE)


## The threats of enemies that are underground: they are out of the `enemies` group,
## but an echo still has to see where they will come up.
static func hidden_threats(tree: SceneTree) -> Array[Dictionary]:
	var threats: Array[Dictionary] = []
	for node in tree.get_nodes_in_group(&"hidden_enemies"):
		var enemy := node as EnemyActor
		if enemy == null or enemy.is_queued_for_deletion() or enemy.is_defeated:
			continue
		var threat := enemy.get_threat()
		if not threat.is_empty():
			threats.append(threat)
	return threats

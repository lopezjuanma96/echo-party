class_name EchoWeapons
extends RefCounted
## How an AI hero uses the weapons its set gives beyond plain hits: one small,
## readable rule per weapon, no clock and no randomness. It works on any HeroActor,
## so the bot that plays the hero in the matrices uses the same rules.
##
## `pick_attack` names a weapon the fight should swing instead of the one chosen by
## distance; `support` names the weapon to use or hold this tick without attacking.
##
## - whirl: three or more enemies inside its circle.
## - burst (a knock-back cone): an enemy inside its reach.
## - shield: held while a telegraph or dart is about to land on the echo, or while a
##   badly hurt friend stands near with enemies on the echo; it never holds longer
##   than BLOCK_HOLD_MAX, then rests so the sword gets its turn.
## - ward: raised whenever it is down and an enemy is within WARD_ENGAGE_DISTANCE.
## - toll: friends inside the ring miss at least a toll's worth of health.
## - smoke: thrown where the most enemies stand together, when none is smoking there.
## Range and interrupt choices stay with the echo: any set that has a weapon with
## `interrupts` answers a cast with it.

const IMMINENT_SECONDS := 0.5
const BLOCK_HOLD_MAX := 1.4
const BLOCK_REST := 0.9
const PROTECT_HEALTH := 0.5
const PROTECT_FRIEND_DISTANCE := 160.0
const PROTECT_ENEMY_DISTANCE := 110.0
const WHIRL_CROWD := 3
const WARD_ENGAGE_DISTANCE := 320.0
const TOLL_HURT := 0.9
const CLOUD_CROWD := 2
const BRUTE := &"brute"


static func pick_attack(actor: HeroActor, target: Node2D, distance: float) -> StringName:
	if actor.is_defeated or not actor.is_inside_tree():
		return &""
	for weapon_id in actor.weapon_loadout:
		var weapon := actor.get_weapon_definition(weapon_id)
		if weapon == null or not actor.can_attack_with(weapon_id):
			continue
		if weapon.attack_kind == WeaponDefinition.AttackKind.WHIRL:
			if _enemies_within(actor, weapon.attack_range).size() >= WHIRL_CROWD:
				return weapon_id
		elif weapon.attack_kind == WeaponDefinition.AttackKind.MELEE and weapon.knockback > 0.0 and not weapon.interrupts:
			if distance <= weapon.attack_range and is_instance_valid(target):
				return weapon_id
	return &""


## {weapon, hold} to hold a shield, {weapon, point} to use another, or {}.
static func support(actor: HeroActor, evading: bool) -> Dictionary:
	if evading or actor.is_defeated or not actor.is_inside_tree():
		return {}
	for weapon_id in actor.weapon_loadout:
		var weapon := actor.get_weapon_definition(weapon_id)
		if weapon == null:
			continue
		match weapon.attack_kind:
			WeaponDefinition.AttackKind.BLOCK:
				if _should_block(actor, weapon):
					return {"weapon": weapon_id, "hold": true}
			WeaponDefinition.AttackKind.WARD:
				if actor.can_attack_with(weapon_id) and actor.weapon_state.ward_hits_left <= 0 and not _enemies_within(actor, WARD_ENGAGE_DISTANCE).is_empty():
					return {"weapon": weapon_id, "point": actor.global_position}
			WeaponDefinition.AttackKind.TOLL:
				if actor.can_attack_with(weapon_id) and _toll_is_worth_it(actor, weapon):
					return {"weapon": weapon_id, "point": actor.global_position}
			WeaponDefinition.AttackKind.CLOUD:
				if actor.can_attack_with(weapon_id):
					var point: Variant = _cloud_point(actor, weapon)
					if point is Vector2:
						return {"weapon": weapon_id, "point": point}
	return {}


static func _should_block(actor: HeroActor, weapon: WeaponDefinition) -> bool:
	var state := actor.weapon_state
	if state.block_rest_left > 0.0:
		return false
	if state.blocking_for >= BLOCK_HOLD_MAX:
		state.block_rest_left = BLOCK_REST
		return false
	for node in actor.get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as EnemyActor
		if enemy == null or enemy.is_defeated or enemy.is_queued_for_deletion():
			continue
		var threat := enemy.get_threat()
		if not threat.is_empty() and _reaches(actor.global_position, threat):
			return true
	for node in actor.get_tree().get_nodes_in_group(EnemyShot.SHOT_GROUP):
		var shot := node as EnemyShot
		var threat := shot.get_threat() if shot != null else {}
		if not threat.is_empty() and _reaches(actor.global_position, threat):
			return true
	if _enemies_within(actor, PROTECT_ENEMY_DISTANCE).is_empty():
		return false
	for friend in SpellCasting.friends_in_range(actor, PROTECT_FRIEND_DISTANCE):
		if friend != actor and friend.health / maxf(friend.max_health, 1.0) < PROTECT_HEALTH:
			return true
	return false


static func _reaches(position: Vector2, threat: Dictionary) -> bool:
	if threat["kind"] == &"circle":
		return (
			position.distance_to(threat["center"]) <= float(threat["radius"])
			and float(threat["time_left"]) <= IMMINENT_SECONDS
		)
	return (
		EchoTactics.line_hits(position, threat, 0.0)
		and EchoTactics.line_arrival(position, threat) <= IMMINENT_SECONDS
	)


static func _toll_is_worth_it(actor: HeroActor, weapon: WeaponDefinition) -> bool:
	var missing := 0.0
	for friend in SpellCasting.friends_in_range(actor, weapon.attack_range):
		if friend.health / maxf(friend.max_health, 1.0) <= TOLL_HURT:
			missing += minf(friend.max_health - friend.health, weapon.heal_amount)
	return missing >= weapon.heal_amount


## The enemy whose surroundings hold the most others, if smoke there would reach
## CLOUD_CROWD of them (one Brute is enough) and no cloud already covers the spot.
static func _cloud_point(actor: HeroActor, weapon: WeaponDefinition) -> Variant:
	var enemies := _enemies_within(actor, weapon.attack_range)
	var best: EnemyActor
	var best_count := 0
	for centre in enemies:
		var count := 0
		for other in enemies:
			if centre.global_position.distance_to(other.global_position) <= weapon.cloud_radius:
				count += 1
		if count > best_count:
			best = centre
			best_count = count
	if best == null:
		return null
	if best_count < CLOUD_CROWD and best.enemy_id != BRUTE:
		return null
	if SmokeCloud.damage_scale_at(best.global_position) < 1.0:
		return null
	return best.global_position


## Live enemies that can be hurt, nearest first, so every tie breaks the same way.
static func _enemies_within(actor: HeroActor, reach: float) -> Array[EnemyActor]:
	var found: Array[EnemyActor] = []
	for node in actor.get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as EnemyActor
		if (
			enemy != null and not enemy.is_defeated and not enemy.is_queued_for_deletion()
			and enemy.spawn_grace <= 0.0
			and actor.global_position.distance_to(enemy.global_position) <= reach
		):
			found.append(enemy)
	found.sort_custom(func(a: EnemyActor, b: EnemyActor) -> bool:
		var da := actor.global_position.distance_squared_to(a.global_position)
		var db := actor.global_position.distance_squared_to(b.global_position)
		if not is_equal_approx(da, db):
			return da < db
		if a.stable_spawn_order != b.stable_spawn_order:
			return a.stable_spawn_order < b.stable_spawn_order
		return a.name.naturalnocasecmp_to(b.name) < 0)
	return found

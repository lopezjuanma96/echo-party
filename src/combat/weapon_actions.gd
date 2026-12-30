class_name WeaponActions
extends RefCounted
## What each weapon kind does when its button is pressed, beyond a plain swing or
## shot (those stay in HeroActor). The caller has already spent the cooldown.


static func perform(actor: HeroActor, weapon: WeaponDefinition) -> void:
	match weapon.attack_kind:
		WeaponDefinition.AttackKind.BLOCK:
			actor.swing_melee(weapon)
		WeaponDefinition.AttackKind.WHIRL:
			actor.weapon_state.begin_windup(weapon)
		WeaponDefinition.AttackKind.WARD:
			actor.weapon_state.raise_ward(weapon)
			WeaponPulse.spawn(actor, 40.0, WeaponAura.WARD_COLOR)
		WeaponDefinition.AttackKind.TOLL:
			toll(actor, weapon)
		WeaponDefinition.AttackKind.CLOUD:
			SmokeCloud.spawn(actor, weapon, cloud_point(actor, weapon))


## Rings the bell: every enemy in reach takes a little damage, every friend in reach
## (the ringer too) a little healing.
static func toll(actor: HeroActor, weapon: WeaponDefinition) -> void:
	var damage := actor.get_power(weapon.scaling) * weapon.damage_multiplier
	for node in actor.get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as EnemyActor
		if enemy != null and not enemy.is_defeated and actor.global_position.distance_to(enemy.global_position) <= weapon.attack_range:
			enemy.take_damage(SkillEffects.damage_against(actor, enemy, damage), false)
	for friend in SpellCasting.friends_in_range(actor, weapon.attack_range):
		actor.total_healing_done += friend.heal(weapon.heal_amount)
	SpellVisual.spawn(actor.get_tree().current_scene, &"bell_toll", actor.global_position, weapon.attack_range, 0.35)


## Where the smoke lands: the aimed point, no farther than the throw reaches.
static func cloud_point(actor: HeroActor, weapon: WeaponDefinition) -> Vector2:
	var offset := actor.get_attack_point() - actor.global_position
	if offset.length() > weapon.attack_range:
		offset = offset.normalized() * weapon.attack_range
	var point := actor.global_position + offset
	var bounds := SpellCasting.room_bounds()
	return Vector2(clampf(point.x, bounds.position.x, bounds.end.x), clampf(point.y, bounds.position.y, bounds.end.y))


## Pushes an enemy straight away from `from`, stopping at walls.
static func push(enemy: Node2D, from: Vector2, distance: float) -> void:
	var enemy_actor := enemy as EnemyActor
	if enemy_actor == null or enemy_actor.is_defeated or enemy_actor.is_queued_for_deletion() or enemy_actor.spawn_grace > 0.0:
		return
	var away := enemy.global_position - from
	if away.is_zero_approx():
		return
	enemy_actor.shove(away.normalized() * distance)

class_name SpellCasting
extends RefCounted
## What a spell targets and what it does, as rules with no input and no drawing.
## `resolve` is a pure look (the preview, an echo's check and the real cast all use
## it); `apply` spends nothing itself: the caster starts the cooldown.

const ArenaScript := preload("res://src/main/arena.gd")
const SANCTUARY_ZONE := preload("res://src/combat/sanctuary_zone.gd")
const METEOR_STRIKE := preload("res://src/combat/meteor_strike.gd")
const HEAL_PULSE_EFFECT := preload("res://src/combat/heal_pulse_effect.gd")
const HEAL_TARGET_EFFECT := preload("res://src/combat/heal_target_effect.gd")
const TAUNT := preload("res://src/combat/taunt.gd")
const EMBER_WALL_ZONE := preload("res://src/combat/ember_wall_zone.gd")
const STILL_AIR_ZONE := preload("res://src/combat/still_air_zone.gd")
## Spells whose circle around the caster does nothing, and so is not cast, with no enemy in it.
const NEEDS_ENEMY_IN_RANGE: Array[StringName] = [
	SpellDefinition.EFFECT_FREEZE, SpellDefinition.EFFECT_CHALLENGE, SpellDefinition.EFFECT_BELL_BREAKER,
]
## A friend or enemy this close to the cursor is the one the player meant.
const FRIEND_AIM_RADIUS := 60.0
const ENEMY_AIM_RADIUS := 80.0
## A ground spell lands at least this far inside the room edge.
const ROOM_MARGIN := 24.0


static func room_bounds() -> Rect2:
	return ArenaScript.room_rect.grow(-ROOM_MARGIN)


## {valid, reason, target, point, radius}. `aim` is the cursor (Vector2), a chosen
## target (Node2D, as an echo passes), or null for none. An invalid result carries
## the reason to show, and nothing is spent.
static func resolve(caster: HeroActor, spell: SpellDefinition, aim: Variant = null) -> Dictionary:
	var result := {
		"valid": true, "reason": "", "target": null,
		"point": caster.global_position, "radius": spell.radius,
	}
	match spell.targeting:
		SpellDefinition.TARGET_SELF:
			result["target"] = caster
		SpellDefinition.TARGET_AROUND_SELF:
			if NEEDS_ENEMY_IN_RANGE.has(spell.effect) and enemies_within(caster.global_position, spell.radius).is_empty():
				return _invalid(result, "No enemies in range")
		SpellDefinition.TARGET_FRIEND:
			var friend := _pick_friend(caster, spell, aim)
			if friend == null:
				return _invalid(result, _no_friend_reason(spell, aim))
			result["target"] = friend
			result["point"] = friend.global_position
		SpellDefinition.TARGET_ENEMY:
			var enemy := _pick_enemy(caster, spell, aim)
			if enemy == null:
				return _invalid(result, "No enemy in range" if not aim is Node2D else "Out of range")
			result["target"] = enemy
			result["point"] = enemy.global_position
		SpellDefinition.TARGET_GROUND:
			result["point"] = ground_point(caster, spell, aim)
		_:
			return _invalid(result, "Unknown targeting")
	return result


static func _invalid(result: Dictionary, reason: String) -> Dictionary:
	result["valid"] = false
	result["reason"] = reason
	return result


## The cursor clamped to cast range from the caster, then inside the room. Without
## an aim, the spot the caster faces.
static func ground_point(caster: HeroActor, spell: SpellDefinition, aim: Variant) -> Vector2:
	var origin := caster.global_position
	var point := origin + caster.aim_direction * minf(spell.cast_range, 200.0)
	if aim is Vector2:
		point = aim
	elif aim is Node2D:
		point = (aim as Node2D).global_position
	var offset := point - origin
	if offset.length() > spell.cast_range:
		point = origin + offset.normalized() * spell.cast_range
	var bounds := room_bounds()
	return Vector2(clampf(point.x, bounds.position.x, bounds.end.x), clampf(point.y, bounds.position.y, bounds.end.y))


static func _no_friend_reason(spell: SpellDefinition, aim: Variant) -> String:
	if aim is Node2D:
		return "Out of range" if spell.effect != SpellDefinition.EFFECT_HEAL else "No one needs healing"
	return "No one needs healing" if spell.effect == SpellDefinition.EFFECT_HEAL else "No friend in range"


static func friends_in_range(caster: HeroActor, cast_range: float) -> Array[HeroActor]:
	var found: Array[HeroActor] = []
	if not caster.is_inside_tree():
		return found
	for node in caster.get_tree().get_nodes_in_group(&"friendly_actors"):
		var actor := node as HeroActor
		if (
			actor == null
			or actor.is_queued_for_deletion()
			or actor.is_defeated
			or caster.global_position.distance_to(actor.global_position) > cast_range
		):
			continue
		found.append(actor)
	return found


static func _needs_healing(actor: HeroActor) -> bool:
	return actor.max_health > 0.0 and actor.health < actor.max_health


static func _pick_friend(caster: HeroActor, spell: SpellDefinition, aim: Variant) -> HeroActor:
	var heals := spell.effect == SpellDefinition.EFFECT_HEAL
	var in_range := friends_in_range(caster, spell.cast_range)
	if aim is Node2D:
		var chosen := aim as HeroActor
		return chosen if chosen != null and in_range.has(chosen) and (not heals or _needs_healing(chosen)) else null
	if aim is Vector2:
		var best: HeroActor
		var best_distance := FRIEND_AIM_RADIUS
		for actor in in_range:
			var distance: float = actor.global_position.distance_to(aim)
			if distance < best_distance or (
				best != null and is_equal_approx(distance, best_distance)
				and actor.name.naturalnocasecmp_to(best.name) < 0
			):
				best = actor
				best_distance = distance
		if best != null and (not heals or _needs_healing(best)):
			return best
	# A tap with nothing aimed at: today's rule, the most wounded friend in range.
	if heals:
		return caster.get_wounded_friend(1.0, spell.cast_range)
	return caster if in_range.has(caster) else null


static func enemies_within(point: Vector2, radius: float, caster: Node = null) -> Array[EnemyActor]:
	var found: Array[EnemyActor] = []
	var tree := (caster.get_tree() if caster != null else Engine.get_main_loop() as SceneTree)
	if tree == null:
		return found
	for node in tree.get_nodes_in_group(&"enemies"):
		var enemy := node as EnemyActor
		if (
			enemy == null
			or enemy.is_queued_for_deletion()
			or enemy.is_defeated
			or point.distance_to(enemy.global_position) > radius
		):
			continue
		found.append(enemy)
	return found


static func _enemy_order(a: EnemyActor, b: EnemyActor) -> bool:
	return a.stable_spawn_order < b.stable_spawn_order or (
		a.stable_spawn_order == b.stable_spawn_order and a.name.naturalnocasecmp_to(b.name) < 0
	)


static func _pick_enemy(caster: HeroActor, spell: SpellDefinition, aim: Variant) -> EnemyActor:
	# A spawning enemy ignores damage, so it is not a target yet.
	var candidates: Array[EnemyActor] = []
	for enemy in enemies_within(caster.global_position, spell.cast_range, caster):
		if enemy.spawn_grace <= 0.0:
			candidates.append(enemy)
	if aim is Node2D:
		var chosen := aim as EnemyActor
		return chosen if chosen != null and candidates.has(chosen) else null
	if aim is Vector2:
		var near: EnemyActor
		var near_distance := ENEMY_AIM_RADIUS
		for enemy in candidates:
			var distance: float = enemy.global_position.distance_to(aim)
			if distance < near_distance or (
				near != null and is_equal_approx(distance, near_distance) and _enemy_order(enemy, near)
			):
				near = enemy
				near_distance = distance
		if near != null:
			return near
	var best: EnemyActor
	var best_distance := INF
	for enemy in candidates:
		var distance := caster.global_position.distance_to(enemy.global_position)
		if distance < best_distance or (
			best != null and is_equal_approx(distance, best_distance) and _enemy_order(enemy, best)
		):
			best = enemy
			best_distance = distance
	return best


## Does the spell's effect. The caster starts the cooldown and counts the cast.
static func apply(caster: HeroActor, spell: SpellDefinition, resolution: Dictionary) -> void:
	var point: Vector2 = resolution["point"]
	var target := resolution["target"] as Node2D
	match spell.effect:
		SpellDefinition.EFFECT_HEAL:
			_heal(caster, spell, target as HeroActor)
		SpellDefinition.EFFECT_HEAL_ZONE:
			var zone := SANCTUARY_ZONE.new()
			_scene_for(caster).add_child(zone)
			zone.add_to_group(HeroActor.TRANSIENT_COMBAT_GROUP)
			zone.global_position = point
			zone.configure(caster, spell)
			SpellVisual.spawn(_scene_for(caster), spell.id, point, spell.radius, spell.duration)
		SpellDefinition.EFFECT_GUARD:
			for actor in friends_in_range(caster, spell.radius):
				actor.apply_guard(spell.reduction, spell.duration)
			SpellVisual.spawn(_scene_for(caster), spell.id, caster.global_position, spell.radius, spell.duration, caster)
		SpellDefinition.EFFECT_BASH:
			_bash(caster, spell, target as EnemyActor)
		SpellDefinition.EFFECT_FREEZE:
			for enemy in enemies_within(point, spell.radius, caster):
				enemy.apply_freeze(spell.duration)
			SpellVisual.spawn(_scene_for(caster), spell.id, point, spell.radius, 0.6, caster)
		SpellDefinition.EFFECT_METEOR:
			var strike := METEOR_STRIKE.new()
			_scene_for(caster).add_child(strike)
			strike.add_to_group(HeroActor.TRANSIENT_COMBAT_GROUP)
			strike.global_position = point
			strike.configure(spell, caster.get_power(spell.scaling) * spell.damage_multiplier, caster)
		SpellDefinition.EFFECT_CHALLENGE:
			var taunt := TAUNT.new()
			_scene_for(caster).add_child(taunt)
			taunt.add_to_group(HeroActor.TRANSIENT_COMBAT_GROUP)
			taunt.configure(caster, spell)
			SpellVisual.spawn(_scene_for(caster), spell.id, caster.global_position, spell.radius, 0.7, caster)
		SpellDefinition.EFFECT_BELL_BREAKER:
			_bell_breaker(caster, spell)
		SpellDefinition.EFFECT_EMBER_WALL:
			var wall := EMBER_WALL_ZONE.new()
			_scene_for(caster).add_child(wall)
			wall.add_to_group(HeroActor.TRANSIENT_COMBAT_GROUP)
			wall.global_position = point
			wall.configure(caster, spell)
			SpellVisual.spawn(_scene_for(caster), spell.id, point, spell.radius, spell.duration)
		SpellDefinition.EFFECT_CHAIN_SPARK:
			_chain_spark(caster, spell, target as EnemyActor)
		SpellDefinition.EFFECT_BLESSING:
			BlessingBuff.apply(target as HeroActor, spell)
			SpellVisual.spawn(_scene_for(caster), spell.id, target.global_position, 40.0, 0.8, target)
		SpellDefinition.EFFECT_STILL_AIR:
			var air := STILL_AIR_ZONE.new()
			_scene_for(caster).add_child(air)
			air.add_to_group(HeroActor.TRANSIENT_COMBAT_GROUP)
			air.global_position = point
			air.configure(spell)
			SpellVisual.spawn(_scene_for(caster), spell.id, point, spell.radius, spell.duration)


static func _scene_for(caster: Node) -> Node:
	var scene := caster.get_tree().current_scene
	return scene if scene != null else caster.get_tree().root


static func _heal(caster: HeroActor, spell: SpellDefinition, target: HeroActor) -> void:
	var amount := spell.amount
	if target == caster:
		amount *= spell.self_amount_fraction
	var applied := target.heal(amount)
	caster.total_healing_done += applied
	var scene := _scene_for(caster)
	var spill := SkillEffects.passive_value(caster, "mend_spill")
	if spill > 0.0:
		var other := _next_wounded_friend(caster, spell.cast_range, target)
		if other != null:
			var spilled := other.heal(spell.amount * spill)
			caster.total_healing_done += spilled
			var spill_effect := HEAL_TARGET_EFFECT.new()
			scene.add_child(spill_effect)
			spill_effect.add_to_group(HeroActor.TRANSIENT_COMBAT_GROUP)
			spill_effect.configure(other, spilled, spell.color)
	var pulse := HEAL_PULSE_EFFECT.new()
	scene.add_child(pulse)
	pulse.add_to_group(HeroActor.TRANSIENT_COMBAT_GROUP)
	pulse.global_position = caster.global_position
	pulse.configure(spell.cast_range, spell.color)
	var target_effect := HEAL_TARGET_EFFECT.new()
	scene.add_child(target_effect)
	target_effect.add_to_group(HeroActor.TRANSIENT_COMBAT_GROUP)
	target_effect.configure(target, applied, spell.color)


## The most wounded living friend in reach other than `except`: the one Mend's spill
## goes to. Ties go to the lower node name.
static func _next_wounded_friend(caster: HeroActor, cast_range: float, except: HeroActor) -> HeroActor:
	var best: HeroActor
	var best_fraction := INF
	for actor in friends_in_range(caster, cast_range):
		if actor == except or not _needs_healing(actor):
			continue
		var fraction := actor.health / actor.max_health
		if fraction < best_fraction or (
			is_equal_approx(fraction, best_fraction) and actor.name.naturalnocasecmp_to(best.name) < 0
		):
			best = actor
			best_fraction = fraction
	return best


## Which sprite pose a cast uses.
static func pose_for(spell_id: StringName) -> StringName:
	if spell_id in [&"meteor", &"ember_wall", &"chain_spark"]:
		return &"staff"
	if spell_id in [&"shield_bash", &"challenge", &"bell_breaker"]:
		return &"sword"
	return &"mend"


static func _bell_breaker(caster: HeroActor, spell: SpellDefinition) -> void:
	var damage := caster.get_power(spell.scaling) * spell.damage_multiplier
	for enemy in enemies_within(caster.global_position, spell.radius, caster):
		var direction := caster.global_position.direction_to(enemy.global_position)
		if direction.is_zero_approx():
			direction = caster.aim_direction
		enemy.take_damage(SkillEffects.damage_against(caster, enemy, damage), spell.interrupts)
		if not enemy.is_defeated and not enemy.is_queued_for_deletion() and spell.knockback > 0.0:
			enemy.shove(direction * spell.knockback)
	SpellVisual.spawn(_scene_for(caster), spell.id, caster.global_position, spell.radius, 0.6, caster)


## The enemies a Chain Spark would hit, in order: `first`, then each time the nearest
## enemy not hit yet within `jump_range` of the last, up to `jumps` leaps. Ties go to
## the earlier spawn, then the node name, so the same room always chains the same way.
static func chain_targets(caster: Node, spell: SpellDefinition, first: EnemyActor) -> Array[EnemyActor]:
	var hit: Array[EnemyActor] = [first]
	if first == null:
		return []
	var pool: Array[EnemyActor] = []
	for enemy in enemies_within(first.global_position, INF, caster):
		if enemy != first and enemy.spawn_grace <= 0.0:
			pool.append(enemy)
	var from := first.global_position
	for _jump in spell.jumps:
		var best: EnemyActor
		var best_distance := spell.jump_range
		for enemy in pool:
			if hit.has(enemy):
				continue
			var distance := from.distance_to(enemy.global_position)
			if distance < best_distance or (
				best != null and is_equal_approx(distance, best_distance) and _enemy_order(enemy, best)
			):
				best = enemy
				best_distance = distance
		if best == null:
			break
		hit.append(best)
		from = best.global_position
	return hit


static func _chain_spark(caster: HeroActor, spell: SpellDefinition, first: EnemyActor) -> void:
	var chain := chain_targets(caster, spell, first)
	var path := PackedVector2Array([caster.global_position])
	var damage := caster.get_power(spell.scaling) * spell.damage_multiplier
	for enemy in chain:
		path.append(enemy.global_position)
		enemy.take_damage(SkillEffects.damage_against(caster, enemy, damage), spell.interrupts)
		damage *= spell.jump_falloff
	SpellVisual.chain(_scene_for(caster), path, 0.4)


static func _bash(caster: HeroActor, spell: SpellDefinition, target: EnemyActor) -> void:
	var direction := caster.global_position.direction_to(target.global_position)
	if direction.is_zero_approx():
		direction = caster.aim_direction
	target.take_damage(SkillEffects.damage_against(caster, target, caster.get_power(spell.scaling) * spell.damage_multiplier), spell.interrupts)
	if not target.is_defeated and not target.is_queued_for_deletion() and spell.knockback > 0.0:
		target.shove(direction * spell.knockback)
	SpellVisual.spawn(_scene_for(caster), spell.id, target.global_position, 36.0, 0.35)

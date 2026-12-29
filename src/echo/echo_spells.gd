class_name EchoSpells
extends RefCounted
## When an AI echo casts the spells beyond Mend: one small, readable rule per spell,
## no clock and no randomness. `choose` looks at the world and returns the one cast
## to make this tick, {spell, aim, focus}, or an empty Dictionary. The echo's own
## `cast_spell` then validates it, so a stale target can never spend a cooldown.
##
## Rules, in the caster's slot order:
## - sanctuary: two or more friendlies below SANCTUARY_WOUNDED near one spot, or the
##   hero below HERO_LOW with Mend cooling; the circle goes where it covers the most.
## - guard: a telegraph about to land or a dart on course for a friendly in reach, or
##   the hero below HERO_LOW with an enemy on them.
## - shield_bash: a casting enemy in reach the Lance cannot answer now, else a Brute
##   winding up beside a squishy friend.
## - frost_ring: two enemies or one Brute close to the caster (one enemy for keep_back).
## - meteor: the densest cluster of three enemies in range, else a stationary caster.
## - challenge: an enemy within reach is on a squishy friend, who is not the caster.
## - bell_breaker: two enemies within reach of the caster, or one while it is hurt.
## - ember_wall: a pack of three (two for keep_back) still far from every friend; the
##   wall goes on the way from the pack's middle toward the nearest friend.
## - chain_spark: the enemy whose chain would hit the most, at least two.
## - blessing: the friend with the most enemies on it, the harder hitter first; never
##   one already blessed.
## - still_air: a dart in flight or a locked aim will reach a friend within a second and
##   either that friend is squishy or more than one is in the line; the circle goes on
##   the line, just clear of the shooter.
## Nothing here fires while the echo itself is sidestepping a threat.

const SANCTUARY_WOUNDED := 0.75
const HERO_LOW := 0.5
## A telegraph or dart counts as imminent inside this many seconds.
const IMMINENT_SECONDS := 0.6
## An enemy this close to the hero is on them.
const ADJACENT_DISTANCE := 80.0
const FROST_CLOSE_DISTANCE := 130.0
const FROST_CROWD := 2
const METEOR_CLUSTER := 3
const BRUTE := &"brute"
## An enemy this close to a squishy friend, whose nearest friend that is, is chasing it.
const CHALLENGE_CHASE_DISTANCE := 170.0
## A caster this hurt does not draw a crowd onto itself.
const CHALLENGE_MIN_HEALTH := 0.35
const BELL_CROWD := 2
const BELL_HURT := 0.5
const EMBER_PACK := 3
const EMBER_PACK_KEEP_BACK := 2
## A pack this close to a friend is already in the fight; the wall is for before it.
const EMBER_CONTACT_GAP := 150.0
const SPARK_CHAIN := 2
const BLESS_FIGHT_DISTANCE := 150.0
const BLESS_REFRESH_SECONDS := 1.5
const STILL_LOOKAHEAD := 1.2
## The circle's edge starts this far past the shooter, so the shot is made outside it.
const STILL_MUZZLE_CLEARANCE := 14.0


static func choose(echo: EchoActor, evading: bool) -> Dictionary:
	if evading or echo.is_defeated or not echo.is_inside_tree():
		return {}
	var friends := _friends(echo)
	var enemies := _enemies(echo)
	var hero := echo.active_hero as HeroActor
	for spell_id in echo.get_spell_slots():
		if spell_id == &"mend" or not echo.can_cast_spell(spell_id):
			continue
		var spell := echo.get_spell_definition(spell_id)
		var choice := {}
		match spell_id:
			&"sanctuary":
				choice = _sanctuary(echo, spell, friends, hero)
			&"guard":
				choice = _guard(echo, spell, friends, enemies, hero)
			&"shield_bash":
				choice = _shield_bash(echo, spell, friends, enemies)
			&"frost_ring":
				choice = _frost_ring(echo, spell, enemies)
			&"meteor":
				choice = _meteor(echo, spell, enemies)
			&"challenge":
				choice = _challenge(echo, spell, enemies)
			&"bell_breaker":
				choice = _bell_breaker(echo, spell, enemies)
			&"ember_wall":
				choice = _ember_wall(echo, spell, friends, enemies)
			&"chain_spark":
				choice = _chain_spark(echo, spell, enemies)
			&"blessing":
				choice = _blessing(echo, spell, friends, enemies)
			&"still_air":
				choice = _still_air(echo, spell, friends, enemies)
		if not choice.is_empty():
			choice["spell"] = spell_id
			return choice
	return {}


## Living friendlies in a fixed order, so every tie breaks the same way.
static func _friends(echo: EchoActor) -> Array[HeroActor]:
	var found: Array[HeroActor] = []
	for node in echo.get_tree().get_nodes_in_group(&"friendly_actors"):
		var actor := node as HeroActor
		if actor != null and not actor.is_defeated and not actor.is_queued_for_deletion():
			found.append(actor)
	found.sort_custom(func(a: HeroActor, b: HeroActor) -> bool: return a.name.naturalnocasecmp_to(b.name) < 0)
	return found


## Live enemies that can be hurt (not still spawning in), nearest the echo first.
static func _enemies(echo: EchoActor) -> Array[EnemyActor]:
	var found: Array[EnemyActor] = []
	for node in echo.get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as EnemyActor
		if enemy != null and not enemy.is_defeated and not enemy.is_queued_for_deletion() and enemy.spawn_grace <= 0.0:
			found.append(enemy)
	found.sort_custom(func(a: EnemyActor, b: EnemyActor) -> bool:
		var da := echo.global_position.distance_squared_to(a.global_position)
		var db := echo.global_position.distance_squared_to(b.global_position)
		if not is_equal_approx(da, db):
			return da < db
		if a.stable_spawn_order != b.stable_spawn_order:
			return a.stable_spawn_order < b.stable_spawn_order
		return a.name.naturalnocasecmp_to(b.name) < 0)
	return found


static func _fraction(actor: HeroActor) -> float:
	return actor.health / maxf(actor.max_health, 1.0)


static func _sanctuary(echo: EchoActor, spell: SpellDefinition, friends: Array[HeroActor], hero: HeroActor) -> Dictionary:
	var wounded: Array[HeroActor] = []
	for friend in friends:
		if _fraction(friend) < SANCTUARY_WOUNDED:
			wounded.append(friend)
	var hero_in_trouble := (
		hero != null and not hero.is_defeated and _fraction(hero) < HERO_LOW
		and echo.knows_spell(&"mend") and echo.get_spell_cooldown_left(&"mend") > 0.0
	)
	if wounded.size() < 2 and not hero_in_trouble:
		return {}
	# Candidate spots: each wounded friend, and the middle of each close pair.
	var spots: Array[Vector2] = []
	for index in wounded.size():
		spots.append(wounded[index].global_position)
		for other in range(index + 1, wounded.size()):
			if wounded[index].global_position.distance_to(wounded[other].global_position) <= spell.radius * 2.0:
				spots.append((wounded[index].global_position + wounded[other].global_position) * 0.5)
	var best := {}
	var best_count := 0
	var best_missing := 0.0
	for spot in spots:
		if echo.global_position.distance_to(spot) > spell.cast_range:
			continue
		var count := 0
		var missing := 0.0
		var most_wounded: HeroActor
		var covers_hero := false
		for friend in wounded:
			if friend.global_position.distance_to(spot) <= spell.radius:
				count += 1
				missing += friend.max_health - friend.health
				if most_wounded == null or _fraction(friend) < _fraction(most_wounded):
					most_wounded = friend
				covers_hero = covers_hero or friend == hero
		if count == 0 or (count < 2 and not (hero_in_trouble and covers_hero)):
			continue
		if hero_in_trouble and wounded.size() < 2 and not covers_hero:
			continue
		if count > best_count or (count == best_count and missing > best_missing + 0.001):
			best = {"aim": spot, "focus": most_wounded}
			best_count = count
			best_missing = missing
	return best


static func _guard(
	echo: EchoActor, spell: SpellDefinition, friends: Array[HeroActor],
	enemies: Array[EnemyActor], hero: HeroActor
) -> Dictionary:
	var covered: Array[HeroActor] = []
	for friend in friends:
		if echo.global_position.distance_to(friend.global_position) <= spell.radius:
			covered.append(friend)
	for enemy in enemies:
		var threat := enemy.get_threat()
		if threat.is_empty():
			continue
		for friend in covered:
			if _threat_reaches(friend.global_position, threat):
				return {"aim": null, "focus": friend}
	var shots := echo.get_tree().get_nodes_in_group(EnemyShot.SHOT_GROUP)
	for node in shots:
		var shot := node as EnemyShot
		var threat := shot.get_threat() if shot != null else {}
		if threat.is_empty():
			continue
		for friend in covered:
			if _threat_reaches(friend.global_position, threat):
				return {"aim": null, "focus": friend}
	if hero != null and covered.has(hero) and _fraction(hero) < HERO_LOW:
		for enemy in enemies:
			if enemy.global_position.distance_to(hero.global_position) <= ADJACENT_DISTANCE:
				return {"aim": null, "focus": hero}
	return {}


## Whether this circle or dart would hit a body at `position` within IMMINENT_SECONDS.
static func _threat_reaches(position: Vector2, threat: Dictionary) -> bool:
	if threat["kind"] == &"circle":
		return (
			position.distance_to(threat["center"]) <= float(threat["radius"])
			and float(threat["time_left"]) <= IMMINENT_SECONDS
		)
	return (
		EchoTactics.line_hits(position, threat, 0.0)
		and EchoTactics.line_arrival(position, threat) <= IMMINENT_SECONDS
	)


static func _shield_bash(echo: EchoActor, spell: SpellDefinition, friends: Array[HeroActor], enemies: Array[EnemyActor]) -> Dictionary:
	var reachable: Array[EnemyActor] = []
	for enemy in enemies:
		if echo.global_position.distance_to(enemy.global_position) <= spell.cast_range:
			reachable.append(enemy)
	for enemy in reachable:
		if enemy.is_casting() and not _interrupt_ready(echo, enemy):
			return {"aim": enemy, "focus": enemy}
	for enemy in reachable:
		if enemy.enemy_id != BRUTE:
			continue
		var threat := enemy.get_threat()
		if threat.is_empty():
			continue
		for friend in friends:
			if (
				friend != echo and _is_squishy(friend)
				and friend.global_position.distance_to(threat["center"]) <= float(threat["radius"])
			):
				return {"aim": enemy, "focus": enemy}
	return {}


## Whether the echo's own interrupting weapon would land on this enemy right now: it
## is off cooldown and the enemy sits in its reach and narrow arc.
static func _interrupt_ready(echo: EchoActor, enemy: EnemyActor) -> bool:
	var weapon_id := echo.get_interrupt_weapon_id()
	if weapon_id == &"" or not echo.can_attack_with(weapon_id):
		return false
	var weapon := echo.get_weapon_definition(weapon_id)
	var to_enemy := enemy.global_position - echo.global_position
	if to_enemy.length() > weapon.attack_range:
		return false
	return absf(echo.aim_direction.angle_to(to_enemy.normalized())) <= deg_to_rad(weapon.arc_degrees / 2.0)


static func _is_squishy(friend: HeroActor) -> bool:
	return JobCatalog.get_posture(friend.job_id) != &"frontline" or _fraction(friend) < HERO_LOW


static func _frost_ring(echo: EchoActor, spell: SpellDefinition, enemies: Array[EnemyActor]) -> Dictionary:
	var close: Array[EnemyActor] = []
	for enemy in enemies:
		if echo.global_position.distance_to(enemy.global_position) <= minf(FROST_CLOSE_DISTANCE, spell.radius):
			close.append(enemy)
	if close.is_empty():
		return {}
	var wanted := 1 if echo.get_strategy() == EchoActor.STRATEGY_KEEP_BACK else FROST_CROWD
	var has_brute := close.any(func(enemy: EnemyActor) -> bool: return enemy.enemy_id == BRUTE)
	if close.size() < wanted and not has_brute:
		return {}
	return {"aim": null, "focus": close[0]}


static func _meteor(echo: EchoActor, spell: SpellDefinition, enemies: Array[EnemyActor]) -> Dictionary:
	var in_range: Array[EnemyActor] = []
	for enemy in enemies:
		if echo.global_position.distance_to(enemy.global_position) <= spell.cast_range:
			in_range.append(enemy)
	var best: EnemyActor
	var best_count := 0
	for centre in in_range:
		var count := 0
		for other in in_range:
			if centre.global_position.distance_to(other.global_position) <= spell.radius:
				count += 1
		if count > best_count:
			best = centre
			best_count = count
	if best_count >= METEOR_CLUSTER:
		return {"aim": best.global_position, "focus": best}
	for enemy in in_range:
		if enemy.is_casting():
			return {"aim": enemy.global_position, "focus": enemy}
	return {}


static func _challenge(echo: EchoActor, spell: SpellDefinition, enemies: Array[EnemyActor]) -> Dictionary:
	if _fraction(echo) < CHALLENGE_MIN_HEALTH:
		return {}
	for enemy in enemies:
		if echo.global_position.distance_to(enemy.global_position) > spell.radius:
			continue
		var chased := EnemyTargeting.nearest_friendly(enemy) as HeroActor
		if (
			chased != null and chased != echo and _is_squishy(chased)
			and chased.global_position.distance_to(enemy.global_position) <= CHALLENGE_CHASE_DISTANCE
		):
			return {"aim": null, "focus": chased}
	return {}


static func _bell_breaker(echo: EchoActor, spell: SpellDefinition, enemies: Array[EnemyActor]) -> Dictionary:
	var near: Array[EnemyActor] = []
	for enemy in enemies:
		if echo.global_position.distance_to(enemy.global_position) <= spell.radius:
			near.append(enemy)
	if near.size() >= BELL_CROWD or (not near.is_empty() and _fraction(echo) < BELL_HURT):
		return {"aim": null, "focus": near[0]}
	return {}


static func _ember_wall(
	echo: EchoActor, spell: SpellDefinition, friends: Array[HeroActor], enemies: Array[EnemyActor]
) -> Dictionary:
	var wanted := EMBER_PACK_KEEP_BACK if echo.get_strategy() == EchoActor.STRATEGY_KEEP_BACK else EMBER_PACK
	var pack: Array[EnemyActor] = []
	for centre in enemies:
		var members: Array[EnemyActor] = []
		for other in enemies:
			if centre.global_position.distance_to(other.global_position) <= spell.radius * 1.5:
				members.append(other)
		if members.size() > pack.size():
			pack = members
	if pack.size() < wanted or friends.is_empty():
		return {}
	var middle := Vector2.ZERO
	for member in pack:
		middle += member.global_position
	middle /= pack.size()
	var nearest: HeroActor
	for friend in friends:
		if nearest == null or friend.global_position.distance_to(middle) < nearest.global_position.distance_to(middle):
			nearest = friend
	var gap := middle.distance_to(nearest.global_position)
	if gap < EMBER_CONTACT_GAP:
		return {}
	var point := middle + middle.direction_to(nearest.global_position) * minf(spell.radius * 0.9, gap * 0.4)
	if SpellCasting.ground_point(echo, spell, point).distance_to(point) > 20.0:
		return {}
	return {"aim": point, "focus": pack[0]}


static func _chain_spark(echo: EchoActor, spell: SpellDefinition, enemies: Array[EnemyActor]) -> Dictionary:
	var best: EnemyActor
	var best_count := 0
	for enemy in enemies:
		if echo.global_position.distance_to(enemy.global_position) > spell.cast_range:
			continue
		var count := SpellCasting.chain_targets(echo, spell, enemy).size()
		if count > best_count:
			best = enemy
			best_count = count
	return {"aim": best, "focus": best} if best_count >= SPARK_CHAIN else {}


static func _blessing(
	echo: EchoActor, spell: SpellDefinition, friends: Array[HeroActor], enemies: Array[EnemyActor]
) -> Dictionary:
	var best: HeroActor
	var best_count := 0
	for friend in friends:
		if echo.global_position.distance_to(friend.global_position) > spell.cast_range:
			continue
		var held := BlessingBuff.get_on(friend)
		if held != null and held.time_left > BLESS_REFRESH_SECONDS:
			continue
		var count := 0
		for enemy in enemies:
			if enemy.global_position.distance_to(friend.global_position) <= BLESS_FIGHT_DISTANCE:
				count += 1
		if count > best_count or (count == best_count and count > 0 and friend.attack_damage > best.attack_damage):
			best = friend
			best_count = count
	return {"aim": best, "focus": best} if best_count > 0 else {}


static func _still_air(
	echo: EchoActor, spell: SpellDefinition, friends: Array[HeroActor], enemies: Array[EnemyActor]
) -> Dictionary:
	var lines: Array[Dictionary] = []
	for enemy in enemies:
		var threat := enemy.get_threat()
		if threat.get("kind", &"") == &"line":
			lines.append(threat)
	for node in echo.get_tree().get_nodes_in_group(EnemyShot.SHOT_GROUP):
		var shot := node as EnemyShot
		var threat := shot.get_threat() if shot != null else {}
		if threat.get("kind", &"") == &"line":
			lines.append(threat)
	var threatened := 0
	var options: Array[Dictionary] = []
	for line in lines:
		var reached: Array[HeroActor] = []
		for friend in friends:
			if (
				EchoTactics.line_hits(friend.global_position, line, 0.0)
				and EchoTactics.line_arrival(friend.global_position, line) <= STILL_LOOKAHEAD
			):
				reached.append(friend)
		if reached.is_empty():
			continue
		threatened += 1
		var origin: Vector2 = line["origin"]
		var direction: Vector2 = line["direction"]
		var along := (reached[0].global_position - origin).dot(direction)
		var nearest := reached[0]
		for friend in reached:
			var friend_along := (friend.global_position - origin).dot(direction)
			if friend_along < along:
				along = friend_along
				nearest = friend
		var centre_along := maxf(along, spell.radius + STILL_MUZZLE_CLEARANCE)
		if centre_along - spell.radius >= along - 20.0:
			continue
		var point := origin + direction * centre_along
		if SpellCasting.ground_point(echo, spell, point).distance_to(point) > spell.radius * 0.4:
			continue
		var squishy := false
		for friend in reached:
			squishy = squishy or _is_squishy(friend)
		options.append({
			"aim": point, "focus": nearest, "squishy": squishy, "reached": reached.size(),
			"score": reached.size() * 2 + (1 if squishy else 0),
		})
	var best := {}
	for option in options:
		if best.is_empty() or int(option["score"]) > int(best["score"]):
			best = option
	if best.is_empty() or not (bool(best["squishy"]) or int(best["reached"]) >= 2 or threatened >= 2):
		return {}
	return {"aim": best["aim"], "focus": best["focus"]}

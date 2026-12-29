class_name PlayerAim
extends RefCounted
## Where the hero aims. With the mouse it is the cursor. With a pad it is the right
## stick: the direction it is pushed, else the last direction it was pushed (for a
## while), else where the hero faces. An armed spell gets a reticle the stick moves
## inside the cast range; friend and enemy spells snap to the best target the stick
## points at. Which one answers is whichever device was used last (`InputPrompt`).

const STICK_PUSH := 0.3
## Seconds the last pushed direction holds once the stick is let go.
const STICK_MEMORY := 1.5
## The aim point sits this far from the hero along the stick direction.
const AIM_REACH := 200.0
const RETICLE_SPEED := 460.0
## Attack aim assist: a small cone around the stick direction, pad only.
const ASSIST_HALF_ANGLE := deg_to_rad(15.0)
const ASSIST_RANGE := 360.0
## A friend or enemy spell snaps to a target within this half angle of the stick.
const SNAP_HALF_ANGLE := deg_to_rad(55.0)

var stick := Vector2.ZERO
var _last_direction := Vector2.ZERO
var _idle := INF
var _facing := Vector2.DOWN
## The reticle, relative to the hero so it travels with them.
var _offset := Vector2.ZERO
var _target: Node2D
var _seeded_for := &""
## Where the mouse aimed during this arming, to carry over when a pad takes over.
var _armed_mouse: Variant = null


func uses_stick() -> bool:
	return InputPrompt.device == InputPrompt.Device.GAMEPAD


## Once per physics tick, before the aim is read.
func update(hero: HeroActor, facing: Vector2, mouse: Vector2, delta: float) -> void:
	_facing = facing
	stick = Input.get_vector(&"aim_left", &"aim_right", &"aim_up", &"aim_down")
	if stick.length() >= STICK_PUSH:
		_last_direction = stick.normalized()
		_idle = 0.0
	else:
		_idle += delta
	var slot: int = hero.get("targeting_slot")
	var spell := hero.get_spell(slot) if slot >= 0 else null
	if spell == null:
		_seeded_for = &""
		_armed_mouse = null
		return
	if not uses_stick():
		_armed_mouse = mouse
		_seeded_for = &""
		return
	if _seeded_for != spell.id:
		_seed(hero, spell)
	_move_reticle(hero, spell, delta)


## The world point the hero aims at.
func point(hero: HeroActor, mouse: Vector2) -> Vector2:
	if not uses_stick():
		return mouse
	var slot: int = hero.get("targeting_slot")
	var spell := hero.get_spell(slot) if slot >= 0 else null
	if spell != null:
		if _seeded_for != spell.id:
			_seed(hero, spell)
		return hero.global_position + _offset
	return hero.global_position + assisted(hero, direction()) * AIM_REACH


## The stick direction, its last direction while that is fresh, or the facing.
func direction() -> Vector2:
	if stick.length() >= STICK_PUSH:
		return stick.normalized()
	if _idle < STICK_MEMORY and not _last_direction.is_zero_approx():
		return _last_direction
	return _facing


## `dir` turned toward the nearest enemy inside the assist cone. Pad only; the mouse
## never calls it.
func assisted(hero: HeroActor, dir: Vector2) -> Vector2:
	var best: EnemyActor
	var best_distance := INF
	for enemy in _enemies(hero, ASSIST_RANGE):
		var offset := enemy.global_position - hero.global_position
		if absf(dir.angle_to(offset)) > ASSIST_HALF_ANGLE:
			continue
		var distance := offset.length()
		if best == null or distance < best_distance or (
			is_equal_approx(distance, best_distance) and _before(enemy, best)
		):
			best = enemy
			best_distance = distance
	return hero.global_position.direction_to(best.global_position) if best != null else dir


## Where an echo order should land: the cursor, or with a pad the enemy the stick points
## at (else the nearest one).
func focus_point(hero: HeroActor, mouse: Vector2) -> Vector2:
	if not uses_stick():
		return mouse
	var enemies := _enemies(hero, INF)
	var pick := _best_toward(hero, enemies, direction(), SNAP_HALF_ANGLE, 1200.0)
	if pick == null:
		pick = _nearest(hero, enemies)
	return pick.global_position if pick != null else hero.global_position + direction() * AIM_REACH


func _seed(hero: HeroActor, spell: SpellDefinition) -> void:
	_seeded_for = spell.id
	_target = null
	var dir := direction()
	var spot: Variant = null
	if _armed_mouse is Vector2:
		spot = _armed_mouse
	match spell.targeting:
		SpellDefinition.TARGET_GROUND:
			_offset = _clamp_ground(hero, spell, _ground_default(hero, spell, dir, spot))
		SpellDefinition.TARGET_ENEMY:
			_target = _pick_enemy_default(hero, spell, dir, spot)
			_offset = _target.global_position - hero.global_position if _target != null else dir * minf(spell.cast_range, 120.0)
		SpellDefinition.TARGET_FRIEND:
			_target = _pick_friend_default(hero, spell, spot)
			_offset = _target.global_position - hero.global_position if _target != null else Vector2.ZERO


func _move_reticle(hero: HeroActor, spell: SpellDefinition, delta: float) -> void:
	match spell.targeting:
		SpellDefinition.TARGET_GROUND:
			_offset = _clamp_ground(hero, spell, _offset + stick * RETICLE_SPEED * delta)
		SpellDefinition.TARGET_ENEMY:
			var candidates := _spell_enemies(hero, spell)
			if stick.length() >= STICK_PUSH:
				var pick := _best_toward(hero, candidates, stick.normalized(), SNAP_HALF_ANGLE, spell.cast_range)
				if pick != null:
					_target = pick
			if _target == null or not candidates.has(_target):
				_target = _pick_enemy_default(hero, spell, direction(), null)
			if _target != null:
				_offset = _target.global_position - hero.global_position
		SpellDefinition.TARGET_FRIEND:
			var friends := SpellCasting.friends_in_range(hero, spell.cast_range)
			if stick.length() >= STICK_PUSH:
				var others: Array[Node2D] = []
				for friend in friends:
					if friend != hero:
						others.append(friend)
				var pick := _best_toward(hero, others, stick.normalized(), SNAP_HALF_ANGLE, spell.cast_range)
				_target = pick if pick != null else hero
			if _target == null or not friends.has(_target):
				_target = _pick_friend_default(hero, spell, null)
			if _target != null:
				_offset = _target.global_position - hero.global_position


func _clamp_ground(hero: HeroActor, spell: SpellDefinition, offset: Vector2) -> Vector2:
	if offset.length() > spell.cast_range:
		offset = offset.normalized() * spell.cast_range
	var bounds := SpellCasting.room_bounds()
	var spot := hero.global_position + offset
	spot = Vector2(clampf(spot.x, bounds.position.x, bounds.end.x), clampf(spot.y, bounds.position.y, bounds.end.y))
	return spot - hero.global_position


## A harmful ground spell starts on the enemy the stick last pointed at, a healing one on
## the most wounded friend, else a spot ahead.
func _ground_default(hero: HeroActor, spell: SpellDefinition, dir: Vector2, spot: Variant) -> Vector2:
	if spot is Vector2:
		return spot - hero.global_position
	if spell.effect == SpellDefinition.EFFECT_HEAL_ZONE:
		var wounded := hero.get_wounded_friend(1.0, spell.cast_range)
		return wounded.global_position - hero.global_position if wounded != null else Vector2.ZERO
	var enemies := _spell_enemies(hero, spell)
	var pick := _best_toward(hero, enemies, dir, SNAP_HALF_ANGLE, spell.cast_range)
	if pick == null:
		pick = _nearest(hero, enemies)
	return pick.global_position - hero.global_position if pick != null else dir * minf(spell.cast_range, 200.0)


func _pick_enemy_default(hero: HeroActor, spell: SpellDefinition, dir: Vector2, spot: Variant) -> Node2D:
	var enemies := _spell_enemies(hero, spell)
	if spot is Vector2:
		return _nearest_to(enemies, spot)
	var pick := _best_toward(hero, enemies, dir, SNAP_HALF_ANGLE, spell.cast_range)
	return pick if pick != null else _nearest(hero, enemies)


func _pick_friend_default(hero: HeroActor, spell: SpellDefinition, spot: Variant) -> Node2D:
	var friends := SpellCasting.friends_in_range(hero, spell.cast_range)
	if spot is Vector2:
		var near := _nearest_to(friends, spot)
		return near if near != null else hero
	if spell.effect == SpellDefinition.EFFECT_HEAL:
		var wounded := hero.get_wounded_friend(1.0, spell.cast_range)
		if wounded != null:
			return wounded
	return hero


func _spell_enemies(hero: HeroActor, spell: SpellDefinition) -> Array[Node2D]:
	return _enemies(hero, spell.cast_range)


## Living enemies in reach that can be hurt (not still spawning), as Node2D.
func _enemies(hero: HeroActor, reach: float) -> Array[Node2D]:
	var found: Array[Node2D] = []
	for enemy in SpellCasting.enemies_within(hero.global_position, reach, hero):
		if enemy.spawn_grace <= 0.0:
			found.append(enemy)
	return found


func _best_toward(hero: HeroActor, candidates: Array, dir: Vector2, half_angle: float, reach: float) -> Node2D:
	var best: Node2D
	var best_score := INF
	for candidate: Node2D in candidates:
		var offset := candidate.global_position - hero.global_position
		var angle := absf(dir.angle_to(offset))
		if angle > half_angle or offset.length() > reach:
			continue
		var score := angle + 0.25 * offset.length() / maxf(reach, 1.0)
		if best == null or score < best_score or (is_equal_approx(score, best_score) and _before(candidate, best)):
			best = candidate
			best_score = score
	return best


func _nearest(hero: HeroActor, candidates: Array) -> Node2D:
	return _nearest_to(candidates, hero.global_position)


func _nearest_to(candidates: Array, spot: Vector2) -> Node2D:
	var best: Node2D
	var best_distance := INF
	for candidate: Node2D in candidates:
		var distance := candidate.global_position.distance_to(spot)
		if best == null or distance < best_distance or (
			is_equal_approx(distance, best_distance) and _before(candidate, best)
		):
			best = candidate
			best_distance = distance
	return best


## Stable tie-break: spawn order, then name.
func _before(a: Node2D, b: Node2D) -> bool:
	var order_a := int(a.get("stable_spawn_order"))
	var order_b := int(b.get("stable_spawn_order"))
	return order_a < order_b or (order_a == order_b and a.name.naturalnocasecmp_to(b.name) < 0)

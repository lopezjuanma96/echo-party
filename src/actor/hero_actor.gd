class_name HeroActor
extends CharacterBody2D


signal health_changed(current_health: float, maximum_health: float)
signal defeated
signal weapon_changed(weapon_id: StringName)
signal spell_feedback(message: String)
signal spell_cast(spell_id: StringName, resolution: Dictionary)
signal charm_fired(item_id: StringName, target: Node2D)
signal item_used(item_id: StringName)
signal item_refused(message: String)

const BOLT_SCENE := preload("res://src/combat/bolt.tscn")
const SLASH_EFFECT := preload("res://src/combat/slash_effect.gd")
const HEAL_TARGET_EFFECT := preload("res://src/combat/heal_target_effect.gd")
const TRANSIENT_COMBAT_GROUP := &"transient_combat"
## After any attack, the other weapon waits this long, so the two buttons cannot
## stack into one double hit. A weapon repeating itself only answers to its cooldown.
const ATTACK_LOCKOUT := 0.12
## Half the width of a hero's body: a melee swing always hits an enemy whose body
## overlaps this one, whatever the angle.
const BODY_REACH := 18.0

@export var max_health := 100.0
@export var damage_invulnerability := 0.35
@export var spawn_invulnerability := 1.0

var health := max_health
## What the build's attributes are worth. `apply_stats` is how it changes.
var stats := HeroStats.new()
## The damage behind the first weapon in hand, a Blessing included. Setting it, as a
## fixture does, sets both powers.
var attack_damage: float:
	get:
		var first := WeaponCatalog.get_weapon(weapon_loadout[0]) if not weapon_loadout.is_empty() else null
		return get_power(first.scaling if first != null else HeroStats.MIGHT)
	set(value):
		stats.might_power = value
		stats.magic_power = value
var invulnerability_time_left := 0.0
var aim_direction := Vector2.RIGHT
var job_id := HeroProgression.JOB_NOVICE
var weapon_loadout: Array[StringName] = [&"knife"]
var selected_weapon_id := &"knife"
var attack_cooldowns: Dictionary = {}
var attack_lockout_left := 0.0
var _last_attack_weapon := &""
## Seconds left per spell ID. The cooldown is a spell's only cost.
var spell_cooldowns: Dictionary = {}
## The level that opens spell slots; an echo reads its own progression instead.
var spell_level := 1
## Guard: the share of damage ignored and the seconds left. The strongest wins.
var guard_reduction := 0.0
var guard_time_left := 0.0
## What this hero wears. Set it before `apply_progression`.
var equipment := HeroEquipment.new()
## The build whose skill ranks this hero uses; null for a bare fixture.
var _build: HeroProgression
var _spell_cache: Dictionary = {}
## The shield stance, the ward and any windup in progress.
var weapon_state := WeaponState.new()
## Where a thrown weapon (smoke) lands; the player follows the cursor, an echo
## chooses it, and null means a short way ahead.
var attack_aim_point: Variant = null
var _weapon_cache: Dictionary = {}
var total_healing_done := 0.0
var is_defeated := false
var sprite: CombatSprite
## Run-only loot. Only the active hero is ever given any.
var run_loadout := RunLoadout.new()
var charm_cooldown_left := 0.0


func _ready() -> void:
	health = max_health
	attack_cooldowns[selected_weapon_id] = 0.0
	_update_aim_marker()
	var polygon := get_node_or_null("Body") as Polygon2D
	if polygon != null:
		sprite = CombatSprite.attach(polygon, _art_id())
		weapon_changed.connect(_refresh_art)
		defeated.connect(sprite.shatter.bind(not self is EchoActor))


func _art_id() -> String:
	return String(job_id)


func _refresh_art(_weapon_id: StringName) -> void:
	sprite.show_art(_art_id())


func _process(_delta: float) -> void:
	if sprite != null:
		sprite.animate(velocity, aim_direction if velocity.is_zero_approx() else velocity.normalized())


func tick_combat(delta: float) -> void:
	weapon_state.tick(self, delta)
	invulnerability_time_left = maxf(invulnerability_time_left - delta, 0.0)
	guard_time_left = maxf(guard_time_left - delta, 0.0)
	if guard_time_left <= 0.0:
		guard_reduction = 0.0
	for spell_id: StringName in spell_cooldowns.keys():
		spell_cooldowns[spell_id] = maxf(float(spell_cooldowns[spell_id]) - delta, 0.0)
	charm_cooldown_left = maxf(charm_cooldown_left - delta, 0.0)
	attack_lockout_left = maxf(attack_lockout_left - delta, 0.0)
	for weapon_id: StringName in attack_cooldowns:
		attack_cooldowns[weapon_id] = maxf(float(attack_cooldowns[weapon_id]) - delta, 0.0)


func set_aim_direction(direction: Vector2) -> void:
	if direction.is_zero_approx():
		return
	aim_direction = direction.normalized()
	_update_aim_marker()


func _update_aim_marker() -> void:
	var marker := get_node_or_null("AimMarker") as Node2D
	if marker == null:
		return
	marker.z_index = 1
	marker.position = aim_direction * 34.0
	marker.rotation = aim_direction.angle() + PI / 2.0


func select_weapon(weapon_id: StringName) -> bool:
	if not weapon_loadout.has(weapon_id) or selected_weapon_id == weapon_id:
		return false
	selected_weapon_id = weapon_id
	if not attack_cooldowns.has(weapon_id):
		attack_cooldowns[weapon_id] = 0.0
	weapon_changed.emit(selected_weapon_id)
	return true


func apply_job_loadout(new_job_id: StringName) -> bool:
	var new_loadout := WeaponCatalog.get_loadout_for(new_job_id, equipment)
	if new_loadout.is_empty():
		return false
	weapon_state.reset()
	job_id = new_job_id
	weapon_loadout = new_loadout
	selected_weapon_id = weapon_loadout[0]
	spell_cooldowns.clear()
	for weapon_id in weapon_loadout:
		if not attack_cooldowns.has(weapon_id):
			attack_cooldowns[weapon_id] = 0.0
	weapon_changed.emit(selected_weapon_id)
	return true


func get_selected_weapon_id() -> StringName:
	return selected_weapon_id


func get_weapon_loadout() -> Array[StringName]:
	return weapon_loadout.duplicate()


## Remaining weapon cooldown as a 0..1 fraction: 0 when ready, 1 right after use.
func get_weapon_cooldown_fraction(weapon_id: StringName = &"") -> float:
	var id := selected_weapon_id if weapon_id == &"" else weapon_id
	var weapon := WeaponCatalog.get_weapon(id)
	if weapon == null or weapon.cooldown <= 0.0:
		return 0.0
	return clampf(float(attack_cooldowns.get(id, 0.0)) / get_attack_cooldown(weapon), 0.0, 1.0)


## A weapon as this hero wields it: the catalog's definition with the hero's reach
## and healing applied. The catalog's own resource is never changed.
func get_weapon_definition(weapon_id: StringName) -> WeaponDefinition:
	var base := WeaponCatalog.get_weapon(weapon_id)
	if base == null:
		return null
	var reach := get_stat_multiplier(&"attack_range")
	var healing := get_effect_factor(base.heal_scaling)
	if is_equal_approx(reach, 1.0) and is_equal_approx(healing, 1.0):
		return base
	var key := [reach, healing]
	var cached: Array = _weapon_cache.get(weapon_id, [])
	if not cached.is_empty() and cached[0] == key:
		return cached[1]
	var weapon := base.duplicate() as WeaponDefinition
	weapon.attack_range *= reach
	weapon.heal_amount *= healing
	_weapon_cache[weapon_id] = [key, weapon]
	return weapon


## Walking speed as a multiple of the hero's own: boots and armour, the raised
## shield and a swing winding up.
func get_move_speed_scale() -> float:
	return (
		get_stat_multiplier(&"move_speed") * weapon_state.movement_scale()
		* BlessingBuff.speed_multiplier(self)
	)


func is_blocking() -> bool:
	return weapon_state.blocking


## What this hero wears, replaced at once: the weapons follow the new set and the
## maximum health the new armour. Health keeps its share of a higher maximum.
func set_equipment(worn: HeroEquipment) -> void:
	equipment = worn
	_weapon_cache.clear()
	apply_job_loadout(job_id)
	if _build != null:
		apply_stats(_build.get_stats())


## The damage a weapon or spell of this attribute multiplies, a Blessing included.
func get_power(scaling: StringName) -> float:
	return stats.get_power(scaling) * BlessingBuff.multiplier(self)


## What an amount or a duration of this attribute is multiplied by.
func get_effect_factor(scaling: StringName) -> float:
	return stats.get_effect_factor(scaling)


func get_attack_point() -> Vector2:
	return attack_aim_point if attack_aim_point is Vector2 else global_position + aim_direction * 200.0


## A weapon's cooldown for this hero, after equipment, passives and buffs.
func get_attack_cooldown(weapon: WeaponDefinition) -> float:
	return weapon.cooldown * get_stat_multiplier(&"attack_cooldown")


func get_build() -> HeroProgression:
	return _build


func get_skill_rank(skill_id: StringName) -> int:
	return get_build().get_skill_rank(skill_id) if get_build() != null else 0


## Every multiplier on one stat combined: equipment times passive skills, and
## Quickness on the cooldowns. This is the only place they meet, so a new source is
## added here and nowhere else.
func get_stat_multiplier(stat: StringName) -> float:
	var result := equipment.get_multiplier(stat)
	if stat == &"attack_cooldown" or stat == &"spell_cooldown":
		result *= stats.get_cooldown_scale()
	for skill_id in SkillCatalog.for_job(job_id):
		if not SkillCatalog.is_spell(skill_id):
			result *= float(SkillCatalog.get_rank_values(skill_id, get_skill_rank(skill_id)).get(String(stat), 1.0))
	return result


## Share of every hit ignored: the job's armour plus passive skills.
func get_damage_reduction() -> float:
	var result := JobCatalog.get_damage_reduction(job_id)
	for skill_id in SkillCatalog.for_job(job_id):
		if not SkillCatalog.is_spell(skill_id):
			result += float(SkillCatalog.get_rank_values(skill_id, get_skill_rank(skill_id)).get("damage_reduction", 0.0))
	return result


## A spell as this hero casts it: the shared definition with the hero's rank and
## equipment applied. The catalog's own resource is never changed.
func get_spell_definition(spell_id: StringName) -> SpellDefinition:
	var base := SpellCatalog.get_spell(spell_id)
	if base == null:
		return null
	var rank := get_skill_rank(spell_id)
	var area := get_stat_multiplier(&"spell_area")
	var reach := get_stat_multiplier(&"cast_range")
	var cooldown := get_stat_multiplier(&"spell_cooldown")
	var factor := get_effect_factor(base.scaling)
	var key := [rank, area, reach, cooldown, factor]
	var cached: Array = _spell_cache.get(spell_id, [])
	if not cached.is_empty() and cached[0] == key:
		return cached[1]
	var spell := base.duplicate() as SpellDefinition
	var values := SkillCatalog.get_rank_values(spell_id, rank)
	for property: String in values:
		spell.set(property, values[property])
	spell.radius *= area
	spell.cast_range *= reach
	spell.cooldown *= cooldown
	if not spell.factor_property.is_empty():
		spell.set(spell.factor_property, float(spell.get(spell.factor_property)) * factor)
	_spell_cache[spell_id] = [key, spell]
	return spell


func get_spell_level() -> int:
	return spell_level


## The four slots: the spell ID known there, or empty. The job's own spells follow
## from its level; the others from the skill tree.
func get_spell_slots() -> Array[StringName]:
	var slots := JobCatalog.get_spell_ids(job_id, get_spell_level())
	for skill_id in SkillCatalog.for_job(job_id):
		if SkillCatalog.is_spell(skill_id) and get_skill_rank(skill_id) > 0:
			slots[SkillCatalog.get_slot(skill_id)] = skill_id
	return slots


## The spell in a slot (0 to 3), or null for an empty or locked one.
func get_spell(slot: int) -> SpellDefinition:
	var slots := get_spell_slots()
	return get_spell_definition(slots[slot]) if slot >= 0 and slot < slots.size() else null


func knows_spell(spell_id: StringName) -> bool:
	return spell_id != &"" and get_spell_slots().has(spell_id)


func get_spell_cooldown_left(spell_id: StringName) -> float:
	return float(spell_cooldowns.get(spell_id, 0.0))


## Remaining cooldown as a 0..1 fraction: 0 when ready, 1 right after the cast.
func get_spell_cooldown_fraction(spell_id: StringName) -> float:
	var spell := get_spell_definition(spell_id)
	if spell == null or spell.cooldown <= 0.0:
		return 0.0
	return clampf(get_spell_cooldown_left(spell_id) / spell.cooldown, 0.0, 1.0)


static func format_cooldown(seconds: float) -> String:
	return "Ready" if seconds <= 0.0 else "%.1fs" % seconds


func can_cast_spell(spell_id: StringName) -> bool:
	return not is_defeated and knows_spell(spell_id) and get_spell_cooldown_left(spell_id) <= 0.0


## Whether the player is aiming this slot; only the player ever is.
func is_targeting_slot(_slot: int) -> bool:
	return false


## The four hotbar entries, always four: {id, name, icon, cooldown_fraction,
## seconds_left, state, unlock_level}. State is ready, cooling, locked (the job has
## a spell here but the level is too low), empty (nothing here), tree (a slot only a
## skill opens, not bought yet) or targeting.
func get_hotbar_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var slots := get_spell_slots()
	for slot in JobCatalog.SPELL_SLOTS:
		var listed := slots[slot] if not slots[slot].is_empty() else JobCatalog.get_slot_spell_id(job_id, slot)
		var entry := {
			"id": listed, "name": "", "icon": &"", "cooldown_fraction": 0.0,
			"seconds_left": 0.0, "state": &"empty",
			"unlock_level": JobCatalog.get_slot_unlock_level(slot),
		}
		var spell := SpellCatalog.get_spell(listed)
		if spell != null:
			entry["name"] = spell.display_name
			entry["icon"] = spell.icon
			entry["state"] = &"locked"
			if slots[slot] == listed:
				var left := get_spell_cooldown_left(listed)
				entry["cooldown_fraction"] = get_spell_cooldown_fraction(listed)
				entry["seconds_left"] = left
				entry["state"] = &"cooling" if left > 0.0 else &"ready"
				if is_targeting_slot(slot):
					entry["state"] = &"targeting"
		elif _has_tree_spell_for(slot):
			entry["name"] = "Skill tree"
			entry["state"] = &"tree"
			entry["unlock_level"] = 0
		entries.append(entry)
	return entries


## Whether the hero's job has a skill-tree spell for this slot, learned or not.
func _has_tree_spell_for(slot: int) -> bool:
	for skill_id in SkillCatalog.for_job(job_id):
		if SkillCatalog.is_spell(skill_id) and SkillCatalog.get_slot(skill_id) == slot:
			return true
	return false


## Drops the cooldown of any spell no longer known, after a skill was taken back.
func forget_unknown_spells() -> void:
	for spell_id: StringName in spell_cooldowns.keys():
		if not knows_spell(spell_id):
			spell_cooldowns.erase(spell_id)


## The most wounded living friend within `in_range`, at or under `max_health_fraction`.
## Ties go to the active hero, then to node name.
func get_wounded_friend(max_health_fraction: float = 1.0, in_range: float = INF) -> HeroActor:
	if not is_inside_tree():
		return null
	var best: HeroActor
	var best_fraction := INF
	for actor in SpellCasting.friends_in_range(self, in_range):
		if actor.health >= actor.max_health or actor.max_health <= 0.0:
			continue
		var health_fraction := actor.health / actor.max_health
		if health_fraction > max_health_fraction:
			continue
		if (
			best == null
			or health_fraction < best_fraction
			or (
				is_equal_approx(health_fraction, best_fraction)
				and _spell_target_wins_tie(actor, best)
			)
		):
			best = actor
			best_fraction = health_fraction
	return best


func _spell_target_wins_tie(candidate: HeroActor, current: HeroActor) -> bool:
	var active_hero := _spell_active_hero()
	if candidate == active_hero and current != active_hero:
		return true
	if current == active_hero:
		return false
	return candidate.name.naturalnocasecmp_to(current.name) < 0


func _spell_active_hero() -> HeroActor:
	return self


## Looks at a cast without spending anything: {valid, reason, target, point, radius}.
func preview_spell(spell_id: StringName, aim: Variant = null) -> Dictionary:
	var spell := get_spell_definition(spell_id)
	if spell == null or not is_inside_tree():
		return {"valid": false, "reason": "", "target": null, "point": global_position, "radius": 0.0}
	return SpellCasting.resolve(self, spell, aim)


## Casts a known spell that is off cooldown. `aim` is the cursor point, a chosen
## target node, or null. An invalid cast spends nothing and says why.
func cast_spell(spell_id: StringName, aim: Variant = null) -> bool:
	if not can_cast_spell(spell_id) or not is_inside_tree():
		return false
	var spell := get_spell_definition(spell_id)
	var resolution := SpellCasting.resolve(self, spell, aim)
	if not bool(resolution["valid"]):
		spell_feedback.emit(String(resolution["reason"]))
		return false
	spell_cooldowns[spell_id] = spell.cooldown
	SpellCasting.apply(self, spell, resolution)
	if sprite != null:
		var pose := SpellCasting.pose_for(spell_id)
		var target := resolution["target"] as Node2D
		var toward := resolution["point"] as Vector2
		sprite.strike(pose, global_position.direction_to(target.global_position if target != null else toward))
	spell_cast.emit(spell_id, resolution)
	return true


## Protects against a share of damage for `duration`. Casts never stack: a stronger
## one replaces a weaker, an equal one lasts the longer, a weaker one is ignored.
func apply_guard(reduction: float, duration: float) -> void:
	if is_defeated or reduction <= 0.0 or duration <= 0.0:
		return
	if guard_time_left <= 0.0 or reduction > guard_reduction:
		guard_reduction = reduction
		guard_time_left = duration
	elif is_equal_approx(reduction, guard_reduction):
		guard_time_left = maxf(guard_time_left, duration)


func heal(amount: float) -> float:
	if is_defeated or amount <= 0.0 or health >= max_health:
		return 0.0
	var applied := minf(amount, max_health - health)
	health += applied
	health_changed.emit(health, max_health)
	return applied


func can_attack() -> bool:
	return can_attack_with(selected_weapon_id)


## Whether this loadout weapon may attack now: alive and its own cooldown spent.
func can_attack_with(weapon_id: StringName) -> bool:
	return (
		not is_defeated
		and weapon_loadout.has(weapon_id)
		and float(attack_cooldowns.get(weapon_id, 0.0)) <= 0.0
		and (not weapon_state.blocking or weapon_id == weapon_state.block_weapon.id)
	)


## An echo picks its weapon by range and need (`select_weapon`), then attacks with it.
## It has one brain and no buttons, so the shared lockout does not apply to it.
func attack_selected_weapon() -> bool:
	return attack_with(selected_weapon_id)


## The player's two buttons: slot 0 is the first loadout weapon (left click), slot 1
## the second (right click). Both are always live, each with its own cooldown; only
## the short shared lockout keeps one stroke from landing both.
func attack_slot(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= weapon_loadout.size():
		return false
	var weapon_id := weapon_loadout[slot_index]
	var shield := get_weapon_definition(weapon_id)
	if shield != null and shield.attack_kind == WeaponDefinition.AttackKind.BLOCK:
		return hold_shield(shield)
	if attack_lockout_left > 0.0 and weapon_id != _last_attack_weapon:
		return false
	if not attack_with(weapon_id):
		return false
	attack_lockout_left = ATTACK_LOCKOUT
	_last_attack_weapon = weapon_id
	return true


## Holding a shield button: the guard stays up, and a fresh press also shoves.
func hold_shield(shield: WeaponDefinition) -> bool:
	if is_defeated:
		return false
	var fresh := not weapon_state.blocking
	weapon_state.hold_block(shield)
	if fresh and (attack_lockout_left <= 0.0 or shield.id == _last_attack_weapon) and attack_with(shield.id):
		attack_lockout_left = ATTACK_LOCKOUT
		_last_attack_weapon = shield.id
	return true


func attack_with(weapon_id: StringName) -> bool:
	if not can_attack_with(weapon_id):
		return false
	var weapon := get_weapon_definition(weapon_id)
	if weapon == null:
		push_error("Unknown weapon ID: %s" % weapon_id)
		return false
	# `selected_weapon_id` is the weapon in hand: the echo's choice, or the player's last swing.
	select_weapon(weapon_id)
	if weapon.attack_kind == WeaponDefinition.AttackKind.MELEE:
		_swing_melee(weapon)
	elif weapon.attack_kind == WeaponDefinition.AttackKind.PROJECTILE:
		_fire_projectile(weapon)
	else:
		WeaponActions.perform(self, weapon)
	attack_cooldowns[weapon_id] = get_attack_cooldown(weapon)
	if sprite != null:
		sprite.strike(weapon.id, aim_direction)
	return true


func swing_melee(weapon: WeaponDefinition) -> void:
	_swing_melee(weapon)


func _swing_melee(weapon: WeaponDefinition) -> void:
	var slash := SLASH_EFFECT.new()
	get_tree().current_scene.add_child(slash)
	slash.add_to_group(TRANSIENT_COMBAT_GROUP)
	slash.global_position = global_position
	slash.rotation = aim_direction.angle()
	slash.configure(weapon.attack_range, weapon.arc_degrees, weapon.id)

	var half_arc := deg_to_rad(weapon.arc_degrees / 2.0)
	var damage := get_power(weapon.scaling) * weapon.damage_multiplier
	var direct_hits: Array[Node2D] = []
	for enemy: Node2D in get_tree().get_nodes_in_group(&"enemies"):
		var to_enemy := enemy.global_position - global_position
		if (
			to_enemy.length() <= weapon.attack_range
			and (
				to_enemy.length() <= BODY_REACH + EnemyActor.radius_of(enemy)
				or (
					not to_enemy.is_zero_approx()
					and (weapon.arc_degrees >= 360.0 or absf(aim_direction.angle_to(to_enemy.normalized())) <= half_arc)
				)
			)
		):
			if can_charm_hit(enemy):
				direct_hits.append(enemy)
			enemy.take_damage(SkillEffects.damage_against(self, enemy, damage), charm_hit_interrupts(enemy, weapon.interrupts), to_enemy.normalized())
			if weapon.knockback > 0.0:
				WeaponActions.push(enemy, global_position, weapon.knockback)
	charm_after_attack(direct_hits, damage, weapon.splash_radius > 0.0)


func _fire_projectile(weapon: WeaponDefinition) -> void:
	var bolt := BOLT_SCENE.instantiate()
	get_tree().current_scene.add_child(bolt)
	bolt.add_to_group(TRANSIENT_COMBAT_GROUP)
	bolt.launch(
		global_position + aim_direction * 34.0,
		aim_direction,
		get_power(weapon.scaling) * weapon.damage_multiplier,
		weapon.projectile_speed,
		weapon.attack_range,
		weapon.projectile_color,
		weapon.interrupts,
		weapon.splash_radius,
		weapon.splash_fraction,
		weapon.id,
		self,
		weapon.pierces
	)


## Takes on a build's stats, with the worn armour's health on top. A higher maximum
## adds the difference to current health; a lower one only caps it.
func apply_stats(new_stats: HeroStats) -> void:
	var new_max_health := maxf(new_stats.max_health + equipment.get_max_health_bonus(), 1.0)
	var health_increase := new_max_health - max_health
	max_health = new_max_health
	stats = new_stats
	if health_increase > 0.0:
		health = minf(health + health_increase, max_health)
	else:
		health = minf(health, max_health)
	health_changed.emit(health, max_health)


## Stats after a choice was undone. A lower maximum takes the same amount off the
## current health (never below 1, never above what it was), so picking and undoing
## Vitality cannot heal. Loadout and cooldowns stay as they are.
func revert_progression_stats(progression: HeroProgression) -> void:
	var new_stats := progression.get_stats()
	var health_drop := maxf(max_health - maxf(new_stats.max_health + equipment.get_max_health_bonus(), 1.0), 0.0)
	var before := health
	apply_stats(new_stats)
	if health_drop > 0.0:
		health = clampf(before - health_drop, minf(1.0, before), max_health)
		health_changed.emit(health, max_health)


func apply_progression(progression: HeroProgression, full_heal: bool = false) -> bool:
	if progression == null or not apply_job_loadout(progression.get_job_id()):
		return false
	_build = progression
	spell_level = progression.level
	apply_stats(progression.get_stats())
	if full_heal:
		health = max_health
		health_changed.emit(health, max_health)
	return true


## `from` is where the blow comes from, so a raised shield can tell front from back.
func take_damage(amount: float, from: Vector2 = Vector2.INF) -> void:
	if is_defeated or amount <= 0.0 or invulnerability_time_left > 0.0:
		return
	if weapon_state.soak():
		invulnerability_time_left = damage_invulnerability
		WeaponPulse.spawn(self, 44.0, WeaponAura.WARD_COLOR)
		return
	var taken := amount * (1.0 - get_damage_reduction()) * get_stat_multiplier(&"damage_taken") * ZoneScaling.damage
	if guard_time_left > 0.0:
		taken *= 1.0 - guard_reduction
	taken *= weapon_state.block_factor(self, from)
	health = maxf(health - taken, 0.0)
	if sprite != null:
		sprite.flash()
		HitEffect.spawn(self, true)
	invulnerability_time_left = damage_invulnerability
	health_changed.emit(health, max_health)
	if health <= 0.0:
		is_defeated = true
		defeated.emit()


func reset_actor(spawn_position: Vector2, use_spawn_invulnerability: bool = true) -> void:
	position = spawn_position
	velocity = Vector2.ZERO
	health = max_health
	is_defeated = false
	attack_lockout_left = 0.0
	invulnerability_time_left = spawn_invulnerability if use_spawn_invulnerability else 0.0
	spell_cooldowns.clear()
	guard_reduction = 0.0
	guard_time_left = 0.0
	weapon_state.reset()
	total_healing_done = 0.0
	for weapon_id: StringName in attack_cooldowns:
		attack_cooldowns[weapon_id] = 0.0
	clear_loot()
	health_changed.emit(health, max_health)


# --- Run loot: slots, charm effects, and consumables ---


func take_loot(item_id: StringName) -> bool:
	if not run_loadout.take(item_id):
		return false
	if run_loadout.charm_id == item_id:
		charm_cooldown_left = 0.0
	return true


func clear_loot() -> void:
	run_loadout.clear()
	charm_cooldown_left = 0.0


func get_charm() -> ItemDefinition:
	return ItemCatalog.get_item(run_loadout.charm_id)


func get_held_item() -> ItemDefinition:
	return ItemCatalog.get_item(run_loadout.item_id)


## Spends the held consumable, but only when it has an effect.
func use_item() -> bool:
	var item := get_held_item()
	if item == null or is_defeated:
		return false
	match item.id:
		&"rally_flask":
			if not _drink_rally_flask(item):
				item_refused.emit("No one needs healing")
				return false
		&"hush_powder":
			if not _throw_hush_powder(item):
				item_refused.emit("Nothing to interrupt")
				return false
		_:
			return false
	run_loadout.spend_item()
	item_used.emit(item.id)
	return true


## Heals this hero and each living echo in range by a share of their maximum.
func _drink_rally_flask(item: ItemDefinition) -> bool:
	var healed := false
	for node in get_tree().get_nodes_in_group(&"friendly_actors"):
		var actor := node as HeroActor
		if (
			actor == null
			or actor.is_queued_for_deletion()
			or global_position.distance_to(actor.global_position) > item.radius
		):
			continue
		var applied := actor.heal(actor.max_health * item.fraction)
		if applied <= 0.0:
			continue
		healed = true
		total_healing_done += applied
		var effect := HEAL_TARGET_EFFECT.new()
		get_tree().current_scene.add_child(effect)
		effect.add_to_group(TRANSIENT_COMBAT_GROUP)
		effect.configure(actor, applied, PixelFX.SEA)
	return healed


## Breaks every cast in range with a scratch of interrupting damage.
func _throw_hush_powder(item: ItemDefinition) -> bool:
	var hushed := false
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as EnemyActor
		if (
			enemy == null
			or not _is_live_caster(enemy)
			or global_position.distance_to(enemy.global_position) > item.radius
		):
			continue
		enemy.take_damage(item.amount, true)
		hushed = true
	return hushed


## Whether a direct basic hit interrupts. Call once per enemy hit, before its
## damage: a ready Clapper Charm is spent on a casting enemy.
func charm_hit_interrupts(enemy: Node2D, weapon_interrupts: bool) -> bool:
	if (
		weapon_interrupts
		or is_defeated
		or run_loadout.charm_id != &"clapper_charm"
		or charm_cooldown_left > 0.0
		or not _is_live_caster(enemy)
	):
		return weapon_interrupts
	charm_cooldown_left = get_charm().cooldown
	charm_fired.emit(run_loadout.charm_id, enemy)
	return true


## Whether a hit on this enemy would land, so it may trigger a charm.
func can_charm_hit(enemy: Node2D) -> bool:
	var actor := enemy as EnemyActor
	return (
		actor != null
		and not actor.is_defeated
		and not actor.is_queued_for_deletion()
		and actor.spawn_grace <= 0.0
	)


func _is_live_caster(enemy: Node2D) -> bool:
	return can_charm_hit(enemy) and (enemy as EnemyActor).is_casting()


## On-hit charms. Call once per attack, after its direct damage, with the
## enemies it hit directly (never splash victims).
func charm_after_attack(
	direct_hits: Array[Node2D], hit_damage: float, weapon_splashes: bool
) -> void:
	if direct_hits.is_empty() or is_defeated:
		return
	match run_loadout.charm_id:
		&"salve_knot":
			_salve_echo(get_charm())
		&"splinter_bead":
			if not weapon_splashes:
				_splinter(get_charm(), direct_hits, hit_damage)


## Heals the most wounded echo in range, never this hero.
func _salve_echo(charm: ItemDefinition) -> void:
	if charm_cooldown_left > 0.0:
		return
	var target: HeroActor
	var lowest := 1.0
	for node in get_tree().get_nodes_in_group(&"friendly_actors"):
		var actor := node as HeroActor
		if (
			actor == null
			or actor == self
			or actor.is_queued_for_deletion()
			or actor.is_defeated
			or actor.health >= actor.max_health
			or global_position.distance_to(actor.global_position) > charm.radius
		):
			continue
		var fraction := actor.health / actor.max_health
		if (
			target == null
			or fraction < lowest
			or (is_equal_approx(fraction, lowest) and actor.name.naturalnocasecmp_to(target.name) < 0)
		):
			target = actor
			lowest = fraction
	if target == null:
		return
	var applied := target.heal(charm.amount)
	total_healing_done += applied
	charm_cooldown_left = charm.cooldown
	var effect := HEAL_TARGET_EFFECT.new()
	get_tree().current_scene.add_child(effect)
	effect.add_to_group(TRANSIENT_COMBAT_GROUP)
	effect.configure(target, applied, PixelFX.SEA)
	charm_fired.emit(charm.id, target)


## Splashes part of the nearest direct hit onto the enemies around it.
func _splinter(charm: ItemDefinition, direct_hits: Array[Node2D], hit_damage: float) -> void:
	var nearest: Node2D
	var nearest_distance := INF
	for enemy in direct_hits:
		var distance := global_position.distance_squared_to(enemy.global_position)
		if (
			distance < nearest_distance
			or (is_equal_approx(distance, nearest_distance) and enemy.name.naturalnocasecmp_to(nearest.name) < 0)
		):
			nearest = enemy
			nearest_distance = distance
	var splashed := false
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as EnemyActor
		if (
			enemy == null
			or enemy == nearest
			or not can_charm_hit(enemy)
			or nearest.global_position.distance_to(enemy.global_position) > charm.radius
		):
			continue
		enemy.take_damage(hit_damage * charm.fraction)
		splashed = true
	if splashed:
		HitEffect.spawn(nearest, false, charm.radius)
		charm_fired.emit(charm.id, nearest)

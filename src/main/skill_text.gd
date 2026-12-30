class_name SkillText
extends RefCounted
## What a skill does at a rank, in words with its real numbers, for the sheet's
## Skills tab. Built from the same catalog and spell resources the rules read, so
## the text cannot drift from what the game does.

const PROPERTY_LABELS := {
	"duration": "lasts", "radius": "reach", "cooldown": "cooldown", "damage_multiplier": "damage",
	"knockback": "push", "cast_range": "range", "amount": "amount", "jumps": "leaps",
}
## A distance is told in steps: one step is 32 pixels, half a floor tile and about one
## hero's width. The sheet explains the unit once, in `STEP_NOTE`.
const STEP_PIXELS := 32.0
const STEP_NOTE := "1 step = half a floor tile"
const DISTANCES := ["radius", "cast_range", "knockback"]


## The shared spell with a rank's numbers laid over it, and the reader's attributes
## when `stats` is given. Rank 0 reads as rank 1.
static func spell_at(skill_id: StringName, rank: int, stats: HeroStats = null) -> SpellDefinition:
	var base := SpellCatalog.get_spell(skill_id)
	if base == null:
		return null
	var spell := base.duplicate() as SpellDefinition
	var values := SkillCatalog.get_rank_values(skill_id, maxi(rank, 1))
	for property: String in values:
		spell.set(property, values[property])
	if stats != null:
		if not spell.factor_property.is_empty():
			spell.set(spell.factor_property, float(spell.get(spell.factor_property)) * stats.get_effect_factor(spell.scaling))
		spell.cooldown *= stats.get_cooldown_scale()
	return spell


## {title, now, next}: three short lines for the focused node. `reason` is why the next
## rank cannot be bought now, or empty.
static func describe(skill_id: StringName, rank: int, reason: String, stats: HeroStats = null) -> Dictionary:
	var max_rank := SkillCatalog.get_max_rank(skill_id)
	var name := SkillCatalog.get_display_name(skill_id)
	var title := "%s  ·  rank %d / %d" % [name, rank, max_rank]
	var now := ""
	var next := ""
	if SkillCatalog.is_spell(skill_id):
		var spell := spell_at(skill_id, rank, stats)
		title += "  ·  %s s cooldown" % _number(spell.cooldown)
		now = _spell_effect(spell) if rank > 0 else "Not learned. Rank 1: %s" % _spell_effect(spell)
		if rank > 0 and rank < max_rank:
			next = _spell_change(skill_id, rank, stats)
	else:
		now = _passive_effect(skill_id, rank) if rank > 0 else "Not learned. Rank 1: %s" % _passive_effect(skill_id, 1)
		if rank > 0 and rank < max_rank:
			next = _passive_change(skill_id, rank)
	if rank >= max_rank:
		next = "Highest rank."
	elif not reason.is_empty() and rank > 0:
		next = "%s  ·  %s" % [next, reason] if not next.is_empty() else reason
	elif not reason.is_empty():
		next = reason
	return {"title": title, "now": now, "next": next}


static func _number(value: float) -> String:
	return str(snappedf(value, 0.1)).trim_suffix(".0") if absf(value - roundf(value)) < 0.05 else "%.1f" % value


static func _percent(value: float) -> String:
	return "%d%%" % roundi(value * 100.0)


## Pixels as steps, to the nearest half: `5.5`, `4`. `fine` keeps one decimal, for the
## two ends of an upgrade that would otherwise read the same.
static func step_number(pixels: float, fine := false) -> String:
	var steps := snappedf(pixels / STEP_PIXELS, 0.1) if fine else roundf(pixels / STEP_PIXELS * 2.0) / 2.0
	return "%.1f" % steps if fine or not is_equal_approx(steps, roundf(steps)) else str(roundi(steps))


## "1 step", "5.5 steps".
static func steps(pixels: float) -> String:
	var number := step_number(pixels)
	return "%s %s" % [number, "step" if number == "1" else "steps"]


static func _spell_effect(spell: SpellDefinition) -> String:
	var radius := steps(spell.radius)
	var damage := _number(spell.damage_multiplier)
	match spell.id:
		&"guard":
			return "Friends within %s take %s less damage for %s s." % [radius, _percent(spell.reduction), _number(spell.duration)]
		&"shield_bash":
			return "%s× weapon damage to one enemy, pushed %s, and its cast breaks." % [damage, steps(spell.knockback)]
		&"frost_ring":
			return "Freezes every enemy within %s for %s s." % [radius, _number(spell.duration)]
		&"meteor":
			return "After a short warning, %s× magic damage to every enemy within %s." % [damage, radius]
		&"mend":
			return "Heals one friend for %d, %d on yourself. Range %s." % [
				roundi(spell.amount), roundi(spell.amount * spell.self_amount_fraction), steps(spell.cast_range)]
		&"sanctuary":
			return "A circle of %s heals friends %d a second for %s s." % [radius, roundi(spell.amount), _number(spell.duration)]
		&"challenge":
			return "Enemies within %s must target you for %s s." % [radius, _number(spell.duration)]
		&"bell_breaker":
			return "%s× weapon damage and a push of %s to all enemies within %s. No cast break." % [
				damage, steps(spell.knockback), radius]
		&"ember_wall":
			return "Burns %s for %s s: %s× magic damage on enemies in it, %s times a second. Friends are safe." % [
				radius, _number(spell.duration), damage, _number(1.0 / maxf(spell.tick_interval, 0.05))]
		&"chain_spark":
			return "%s× magic damage to one enemy, then up to %d leaps, each hit %s of the last." % [
				damage, spell.jumps, _percent(spell.jump_falloff)]
		&"blessing":
			return "One friend deals %s more damage and moves %s faster for %s s. No healing." % [
				_percent(spell.amount), _percent(spell.speed_bonus), _number(spell.duration)]
		&"still_air":
			return "A circle of %s for %s s: enemy shots that enter it stop." % [radius, _number(spell.duration)]
	return spell.display_name


## What the next rank changes: only the numbers that move, before → after.
static func _spell_change(skill_id: StringName, rank: int, stats: HeroStats) -> String:
	var before := spell_at(skill_id, rank, stats)
	var after := spell_at(skill_id, rank + 1, stats)
	var parts: Array[String] = []
	for property: String in SkillCatalog.get_rank_values(skill_id, rank + 1):
		var was: float = float(before.get(property))
		var will: float = float(after.get(property))
		if is_equal_approx(was, will):
			continue
		var label: String = PROPERTY_LABELS.get(property, property)
		if property in DISTANCES:
			parts.append("%s %s" % [label, _step_change(was, will)])
		else:
			parts.append("%s %s → %s" % [label, _value(property, was, skill_id), _value(property, will, skill_id)])
	return "Next: %s" % (" · ".join(PackedStringArray(parts)) if not parts.is_empty() else "no change")


## `4.5 → 5.5 steps`. Two distances that round to the same half step show a decimal each,
## so an upgrade never reads as nothing.
static func _step_change(was: float, will: float) -> String:
	var fine := step_number(was) == step_number(will)
	var last := step_number(will, fine)
	return "%s → %s %s" % [step_number(was, fine), last, "step" if last == "1" else "steps"]


static func _value(property: String, value: float, skill_id: StringName) -> String:
	match property:
		"duration", "cooldown":
			return "%s s" % _number(value)
		"damage_multiplier":
			return "%s×" % _number(value)
		"amount":
			return _percent(value) if skill_id == &"blessing" else str(roundi(value))
	return str(roundi(value))


## What the next rank of a passive changes, in its own few words: `Next: 15% → 20% less damage taken`.
static func _passive_change(skill_id: StringName, rank: int) -> String:
	var now := SkillCatalog.get_rank_values(skill_id, rank)
	var then := SkillCatalog.get_rank_values(skill_id, rank + 1)
	for key: String in then:
		var was: float = float(now.get(key, 0.0))
		var will: float = float(then[key])
		match key:
			"damage_reduction":
				return "Next: %s → %s less damage taken" % [_percent(was), _percent(will)]
			"attack_cooldown":
				return "Next: attacks %s → %s sooner" % [_percent(1.0 - was), _percent(1.0 - will)]
			"frozen_damage":
				return "Next: frozen enemies take %s → %s more" % [_percent(was - 1.0), _percent(will - 1.0)]
			"spell_cooldown":
				return "Next: spells %s → %s sooner" % [_percent(1.0 - was), _percent(1.0 - will)]
			"mend_spill":
				return "Next: Mend spills %s → %s to the next friend" % [_percent(was), _percent(will)]
	return "Next rank: %s" % _passive_effect(skill_id, rank + 1)


static func _passive_effect(skill_id: StringName, rank: int) -> String:
	var values := SkillCatalog.get_rank_values(skill_id, rank)
	for key: String in values:
		var value: float = float(values[key])
		match key:
			"damage_reduction":
				return "Takes %s less damage." % _percent(value)
			"attack_cooldown":
				return "Attacks come %s sooner." % _percent(1.0 - value)
			"frozen_damage":
				return "%s more damage to frozen enemies." % _percent(value - 1.0)
			"spell_cooldown":
				return "Spells cool down %s sooner." % _percent(1.0 - value)
			"mend_spill":
				return "Mend also heals the next most wounded friend for %s of it." % _percent(value)
	return SkillCatalog.get_display_name(skill_id)


## A few words for the node itself: why it cannot be bought, or "".
static func short_reason(reason: String) -> String:
	if reason.begins_with("Opens at level "):
		return "Lv %s" % reason.trim_prefix("Opens at level ")
	if reason.begins_with("Needs "):
		return reason.trim_prefix("Needs ")
	if reason == "No skill points":
		return "No points"
	return reason

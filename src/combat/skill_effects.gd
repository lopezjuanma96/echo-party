class_name SkillEffects
extends RefCounted
## What passive skills do beyond the stat pipeline in `HeroActor.get_stat_multiplier`.
## The values live in `SkillCatalog`; these are the few rules that read them.


## The sum of a passive's number across the actor's own job skills at their ranks,
## or 0.0 when none of them has it. For keys that add (`mend_spill`), unlike
## `get_stat_multiplier`, whose default is 1.0.
static func passive_value(actor: HeroActor, key: String) -> float:
	var total := 0.0
	if actor == null:
		return total
	for skill_id in SkillCatalog.for_job(actor.job_id):
		if not SkillCatalog.is_spell(skill_id):
			total += float(SkillCatalog.get_rank_values(skill_id, actor.get_skill_rank(skill_id)).get(key, 0.0))
	return total


## `amount` as dealt by `source` to `enemy`: more against a frozen one when the source
## has Brittle. Call it at the moment of the hit, since a freeze can end first.
static func damage_against(source: Variant, enemy: Variant, amount: float) -> float:
	if not is_instance_valid(source) or not is_instance_valid(enemy):
		return amount
	var actor := source as HeroActor
	var target := enemy as EnemyActor
	if actor == null or target == null or not target.is_frozen():
		return amount
	return amount * actor.get_stat_multiplier(&"frozen_damage")

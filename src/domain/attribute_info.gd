class_name AttributeInfo
extends RefCounted
## Plain words for the attributes, and which classes have a use for each. The numbers
## come from `HeroStats` and the uses from the classes' weapons and spells, so neither
## can drift from what the game does.


static func get_display_name(attribute: StringName) -> String:
	return String(attribute).capitalize()


## What one point gives, for its card.
static func card_line(attribute: StringName) -> String:
	var step := roundi(HeroStats.EFFECT_FACTOR_STEP * 100.0)
	match attribute:
		HeroStats.MIGHT:
			return "+%d weapon and strike damage" % HeroStats.MIGHT_ATTACK_BONUS
		HeroStats.INTELLECT:
			return "+%d magic damage, spell effects +%d%%" % [HeroStats.INTELLECT_ATTACK_BONUS, step]
		HeroStats.VITALITY:
			return "+%d HP, Guard and Challenge +%d%%" % [HeroStats.VITALITY_HEALTH_BONUS, step]
		HeroStats.QUICKNESS:
			return "Attacks and spells %d%% faster" % roundi(HeroStats.QUICKNESS_HASTE * 100.0)
	return ""


## Whether a class gains anything from a point in this. Health and speed serve all;
## Might and Intellect only a class with a weapon or a spell that scales with them.
static func is_used_by(job_id: StringName, attribute: StringName) -> bool:
	if attribute == HeroStats.VITALITY or attribute == HeroStats.QUICKNESS:
		return true
	for set_id in EquipmentCatalog.weapon_sets_for_job(job_id):
		for weapon_id: StringName in EquipmentCatalog.WEAPON_SETS[set_id]["weapons"]:
			var weapon := WeaponCatalog.get_weapon(weapon_id)
			if attribute == weapon.scaling or attribute == weapon.heal_scaling:
				return true
	for skill_id in SkillCatalog.for_job(job_id):
		if SkillCatalog.is_spell(skill_id) and SpellCatalog.get_spell(skill_id).scaling == attribute:
			return true
	return false


## "Used by Vanguard, Mender", or "Used by all".
static func used_by_line(attribute: StringName) -> String:
	var names: Array[String] = []
	for job_id in HeroProgression.JOB_IDS:
		if is_used_by(job_id, attribute):
			names.append(JobCatalog.get_display_name(job_id))
	if names.size() == HeroProgression.JOB_IDS.size():
		return "Used by all"
	return "Used by %s" % ", ".join(names)


static func not_used_line(job_id: StringName) -> String:
	var name := JobCatalog.get_display_name(job_id)
	return "Not used by %s %s" % ["an" if name.left(1) in ["A", "E", "I", "O", "U"] else "a", name]


## "Uses 2 of your 3 picks": how much of what a build has chosen a class would use.
## Empty before the first pick.
static func picks_line(build: HeroProgression, job_id: StringName) -> String:
	var made := 0
	var used := 0
	for attribute in HeroProgression.ATTRIBUTE_IDS:
		var points := build.get_attribute_points(attribute)
		made += points
		if is_used_by(job_id, attribute):
			used += points
	if made == 0:
		return ""
	return "Uses %d of your %d %s" % [used, made, "pick" if made == 1 else "picks"]


## "Might 2 · Vitality 1", or "none yet".
static func picks_summary(build: HeroProgression) -> String:
	var parts: Array[String] = []
	for attribute in HeroProgression.ATTRIBUTE_IDS:
		var points := build.get_attribute_points(attribute)
		if points > 0:
			parts.append("%s %d" % [get_display_name(attribute), points])
	return " · ".join(parts) if not parts.is_empty() else "none yet"

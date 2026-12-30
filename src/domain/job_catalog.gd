class_name JobCatalog
extends RefCounted


## Vanguard armour: a job trait, so it applies to a hero and to an echo of that job.
const VANGUARD_DAMAGE_REDUCTION := 0.2
## The hero or echo level at which each of the four spell slots opens. A job lists
## the spell for a slot; the level only decides whether it is known yet. Slots past
## a job's list stay empty.
const SPELL_SLOTS := 4
const SPELL_UNLOCK_LEVELS: Array[int] = [5, 7, 9, 11]

const JOBS := {
	&"novice": {
		"display_name": "Novice",
		"spells": [],
		"posture": &"frontline",
		"provides": [],
	},
	&"vanguard": {
		"display_name": "Vanguard",
		"spells": [&"guard", &"shield_bash"],
		"posture": &"frontline",
		"provides": [&"interrupt", &"area"],
		"primary_attribute": &"might",
		"damage_reduction": VANGUARD_DAMAGE_REDUCTION,
	},
	&"arcanist": {
		"display_name": "Arcanist",
		"spells": [&"frost_ring", &"meteor"],
		"posture": &"ranged",
		"provides": [&"area", &"range"],
		"primary_attribute": &"intellect",
	},
	&"mender": {
		"display_name": "Mender",
		"spells": [&"mend", &"sanctuary"],
		"posture": &"support",
		"provides": [&"sustain"],
		"primary_attribute": &"intellect",
	},
}


static func get_display_name(job_id: StringName) -> String:
	return JOBS.get(job_id, JOBS[&"novice"]).get("display_name", String(job_id))


## The attribute a ready-made build of this class takes every other level, with
## Vitality on the rest: scenarios, the pedestal's lent class and the balance bots.
static func get_primary_attribute(job_id: StringName) -> StringName:
	return JOBS.get(job_id, {}).get("primary_attribute", HeroStats.MIGHT)


## The spell a job lists for a slot (0 to 3) whatever the level, or empty.
static func get_slot_spell_id(job_id: StringName, slot: int) -> StringName:
	var listed: Array = JOBS.get(job_id, {}).get("spells", [])
	return listed[slot] if slot >= 0 and slot < listed.size() else &""


## The level a slot opens at.
static func get_slot_unlock_level(slot: int) -> int:
	return SPELL_UNLOCK_LEVELS[slot] if slot >= 0 and slot < SPELL_UNLOCK_LEVELS.size() else 9999


## The four slots at this level: the known spell's ID, or empty for a slot with no
## spell or one not opened yet. Derived from job and level alone, never saved.
static func get_spell_ids(job_id: StringName, level: int) -> Array[StringName]:
	var ids: Array[StringName] = []
	for slot in SPELL_SLOTS:
		var spell_id := get_slot_spell_id(job_id, slot)
		ids.append(spell_id if level >= get_slot_unlock_level(slot) else &"")
	return ids


static func get_provides(job_id: StringName) -> Array:
	return JOBS.get(job_id, {}).get("provides", [])


static func get_posture(job_id: StringName) -> StringName:
	return JOBS.get(job_id, {}).get("posture", &"frontline")


## Share of every incoming hit this job ignores, 0 for jobs without armour.
static func get_damage_reduction(job_id: StringName) -> float:
	return JOBS.get(job_id, {}).get("damage_reduction", 0.0)

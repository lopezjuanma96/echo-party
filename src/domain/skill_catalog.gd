class_name SkillCatalog
extends RefCounted
## The skill trees as data, one small tree per job, by stable ID. A skill is a
## spell or a passive with ranks. `HeroProgression` owns the rules for spending
## points; `ranks` holds what each rank is worth, for the code that applies it.
##
## `innate_level`: the job gives rank 1 for free at that level (the spells jobs
## always had). Every other rank costs one point. `requires` maps another skill to
## the rank it must have. `cell` is the node's column and row in the drawn tree.
## `ranks[r - 1]` holds the values at rank r: for a spell they replace the
## `SpellDefinition` property of the same name, for a passive they are the
## passive's own keys. All numbers are provisional.

const KIND_SPELL := &"spell"
const KIND_PASSIVE := &"passive"

const SKILLS := {
	# --- Vanguard ---
	&"guard": {
		"job": &"vanguard", "name": "Guard", "kind": KIND_SPELL, "slot": 0,
		"innate_level": 3, "cell": Vector2i(0, 0), "requires": {},
		"ranks": [{}, {"duration": 3.0, "radius": 150.0}, {"duration": 3.5, "radius": 170.0, "cooldown": 9.0}],
	},
	&"shield_bash": {
		"job": &"vanguard", "name": "Shield Bash", "kind": KIND_SPELL, "slot": 1,
		"innate_level": 6, "cell": Vector2i(1, 0), "requires": {},
		"ranks": [{}, {"damage_multiplier": 2.0, "cooldown": 6.5}, {"damage_multiplier": 2.5, "cooldown": 6.0, "knockback": 120.0}],
	},
	&"challenge": {
		"job": &"vanguard", "name": "Challenge", "kind": KIND_SPELL, "slot": 2,
		"cell": Vector2i(0, 1), "requires": {&"guard": 2},
		"ranks": [{}, {"duration": 3.5, "radius": 220.0}, {"duration": 4.0, "radius": 240.0, "cooldown": 10.0}],
	},
	&"bell_breaker": {
		"job": &"vanguard", "name": "Bell Breaker", "kind": KIND_SPELL, "slot": 3,
		"cell": Vector2i(1, 1), "requires": {&"shield_bash": 2},
		"ranks": [{}, {"damage_multiplier": 1.7}, {"damage_multiplier": 2.0, "radius": 150.0}],
	},
	&"iron_hide": {
		"job": &"vanguard", "name": "Iron Hide", "kind": KIND_PASSIVE,
		"cell": Vector2i(2, 0), "requires": {},
		"ranks": [{"damage_reduction": 0.04}, {"damage_reduction": 0.08}, {"damage_reduction": 0.12}],
	},
	&"battle_rhythm": {
		"job": &"vanguard", "name": "Battle Rhythm", "kind": KIND_PASSIVE,
		"cell": Vector2i(2, 1), "requires": {&"iron_hide": 1},
		"ranks": [{"attack_cooldown": 0.94}, {"attack_cooldown": 0.88}, {"attack_cooldown": 0.82}],
	},
	# --- Arcanist ---
	&"frost_ring": {
		"job": &"arcanist", "name": "Frost Ring", "kind": KIND_SPELL, "slot": 0,
		"innate_level": 3, "cell": Vector2i(0, 0), "requires": {},
		"ranks": [{}, {"duration": 1.9, "radius": 165.0}, {"duration": 2.3, "radius": 180.0, "cooldown": 11.0}],
	},
	&"meteor": {
		"job": &"arcanist", "name": "Meteor", "kind": KIND_SPELL, "slot": 1,
		"innate_level": 6, "cell": Vector2i(1, 0), "requires": {},
		"ranks": [{}, {"damage_multiplier": 3.0, "radius": 120.0}, {"damage_multiplier": 3.5, "radius": 130.0, "cooldown": 10.0}],
	},
	&"ember_wall": {
		"job": &"arcanist", "name": "Ember Wall", "kind": KIND_SPELL, "slot": 2,
		"cell": Vector2i(0, 1), "requires": {&"frost_ring": 2},
		"ranks": [{}, {"duration": 6.0, "damage_multiplier": 0.45}, {"duration": 7.0, "damage_multiplier": 0.55}],
	},
	&"chain_spark": {
		"job": &"arcanist", "name": "Chain Spark", "kind": KIND_SPELL, "slot": 3,
		"cell": Vector2i(1, 1), "requires": {&"meteor": 2},
		"ranks": [{}, {"jumps": 4, "damage_multiplier": 1.4}, {"jumps": 5, "damage_multiplier": 1.6}],
	},
	&"brittle": {
		"job": &"arcanist", "name": "Brittle", "kind": KIND_PASSIVE,
		"cell": Vector2i(2, 0), "requires": {},
		"ranks": [{"frozen_damage": 1.12}, {"frozen_damage": 1.24}, {"frozen_damage": 1.36}],
	},
	&"quick_study": {
		"job": &"arcanist", "name": "Quick Study", "kind": KIND_PASSIVE,
		"cell": Vector2i(2, 1), "requires": {&"brittle": 1},
		"ranks": [{"spell_cooldown": 0.95}, {"spell_cooldown": 0.9}, {"spell_cooldown": 0.85}],
	},
	# --- Mender ---
	&"mend": {
		"job": &"mender", "name": "Mend", "kind": KIND_SPELL, "slot": 0,
		"innate_level": 3, "cell": Vector2i(0, 0), "requires": {},
		"ranks": [{}, {"amount": 72.0, "cast_range": 265.0}, {"amount": 85.0, "cast_range": 290.0, "cooldown": 5.5}],
	},
	&"sanctuary": {
		"job": &"mender", "name": "Sanctuary", "kind": KIND_SPELL, "slot": 1,
		"innate_level": 6, "cell": Vector2i(1, 0), "requires": {},
		"ranks": [{}, {"duration": 6.0, "radius": 112.0}, {"duration": 7.0, "radius": 124.0, "cooldown": 13.0}],
	},
	&"blessing": {
		"job": &"mender", "name": "Blessing", "kind": KIND_SPELL, "slot": 2,
		"cell": Vector2i(0, 1), "requires": {&"mend": 2},
		"ranks": [{}, {"duration": 9.0, "amount": 0.25}, {"duration": 10.0, "amount": 0.3, "cooldown": 14.0}],
	},
	&"still_air": {
		"job": &"mender", "name": "Still Air", "kind": KIND_SPELL, "slot": 3,
		"cell": Vector2i(1, 1), "requires": {&"sanctuary": 2},
		"ranks": [{}, {"duration": 5.0}, {"duration": 6.0, "radius": 130.0}],
	},
	&"warm_light": {
		"job": &"mender", "name": "Warm Light", "kind": KIND_PASSIVE,
		"cell": Vector2i(2, 0), "requires": {},
		"ranks": [{"mend_spill": 0.2}, {"mend_spill": 0.35}, {"mend_spill": 0.5}],
	},
	&"swift_prayers": {
		"job": &"mender", "name": "Swift Prayers", "kind": KIND_PASSIVE,
		"cell": Vector2i(2, 1), "requires": {&"warm_light": 1},
		"ranks": [{"spell_cooldown": 0.95}, {"spell_cooldown": 0.9}, {"spell_cooldown": 0.85}],
	},
}


static func has_skill(skill_id: StringName) -> bool:
	return SKILLS.has(skill_id)


static func get_skill(skill_id: StringName) -> Dictionary:
	return SKILLS.get(skill_id, {})


static func get_display_name(skill_id: StringName) -> String:
	return get_skill(skill_id).get("name", String(skill_id))


## The job's skills in catalog order, which is also the stable order for menus.
static func for_job(job_id: StringName) -> Array[StringName]:
	var ids: Array[StringName] = []
	for skill_id: StringName in SKILLS:
		if SKILLS[skill_id]["job"] == job_id:
			ids.append(skill_id)
	return ids


static func get_max_rank(skill_id: StringName) -> int:
	return (get_skill(skill_id).get("ranks", []) as Array).size()


static func is_spell(skill_id: StringName) -> bool:
	return get_skill(skill_id).get("kind", &"") == KIND_SPELL


## The spell slot (0 to 3) a spell skill fills, or -1.
static func get_slot(skill_id: StringName) -> int:
	return int(get_skill(skill_id).get("slot", -1))


## The level at which the job gives this skill's first rank for free, or 0.
static func get_innate_level(skill_id: StringName) -> int:
	return int(get_skill(skill_id).get("innate_level", 0))


## What a rank is worth, or {} for rank 0 and unknown skills.
static func get_rank_values(skill_id: StringName, rank: int) -> Dictionary:
	var ranks: Array = get_skill(skill_id).get("ranks", [])
	return ranks[rank - 1] if rank >= 1 and rank <= ranks.size() else {}

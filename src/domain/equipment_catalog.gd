class_name EquipmentCatalog
extends RefCounted
## Equipment chosen in the hub, by stable ID: headwear, middlewear, footwear and
## weapon sets. Owning a piece unlocks it for the whole party; there are no copies
## to count. Pieces are sidegrades: each gives something and takes something.
##
## Armour `stats` are multipliers (1.0 changes nothing) except `max_health`, which
## is added. A weapon set names the weapon on each mouse button and the Trial needs
## it covers, because swapping a weapon can lose a job's interrupt.

const SLOT_HEAD := &"head"
const SLOT_BODY := &"body"
const SLOT_FEET := &"feet"
const ARMOUR_SLOTS: Array[StringName] = [SLOT_HEAD, SLOT_BODY, SLOT_FEET]

const ARMOUR := {
	&"iron_helm": {"slot": SLOT_HEAD, "name": "Iron Helm", "starter": true,
		"stats": {"max_health": 15.0, "cast_range": 0.92}},
	&"bell_crown": {"slot": SLOT_HEAD, "name": "Bell Crown",
		"stats": {"spell_cooldown": 0.88, "max_health": -10.0}},
	&"scout_hood": {"slot": SLOT_HEAD, "name": "Scout Hood",
		"stats": {"attack_range": 1.12, "damage_taken": 1.05}},
	&"traveler_coat": {"slot": SLOT_BODY, "name": "Traveler Coat", "starter": true,
		"stats": {"dodge_cooldown": 0.8, "max_health": -5.0}},
	&"plate_coat": {"slot": SLOT_BODY, "name": "Plate Coat",
		"stats": {"damage_taken": 0.86, "move_speed": 0.93}},
	&"woven_robe": {"slot": SLOT_BODY, "name": "Woven Robe",
		"stats": {"spell_area": 1.15, "damage_taken": 1.08}},
	&"swift_boots": {"slot": SLOT_FEET, "name": "Swift Boots", "starter": true,
		"stats": {"move_speed": 1.1, "max_health": -10.0}},
	&"tumbler_boots": {"slot": SLOT_FEET, "name": "Tumbler Boots",
		"stats": {"dodge_distance": 1.3, "dodge_cooldown": 1.1}},
	&"anchor_greaves": {"slot": SLOT_FEET, "name": "Anchor Greaves",
		"stats": {"max_health": 20.0, "dodge_distance": 0.85}},
}

const WEAPON_SETS := {
	&"sword_lance": {"job": &"vanguard", "name": "Sword and Lance", "starter": true,
		"weapons": [&"sword", &"lance"], "provides": [&"interrupt", &"area"]},
	&"sword_shield": {"job": &"vanguard", "name": "Sword and Shield",
		"weapons": [&"sword", &"shield"], "provides": [&"interrupt"]},
	&"greatsword": {"job": &"vanguard", "name": "Greatsword",
		"weapons": [&"greatsword_slash", &"greatsword_whirl"], "provides": [&"area"]},
	&"wand_staff": {"job": &"arcanist", "name": "Wand and Staff", "starter": true,
		"weapons": [&"wand", &"staff"], "provides": [&"area", &"range"]},
	&"storm_rod": {"job": &"arcanist", "name": "Storm Rod",
		"weapons": [&"storm_bolt", &"storm_burst"], "provides": [&"area", &"range"]},
	&"orb_ward": {"job": &"arcanist", "name": "Orb and Ward",
		"weapons": [&"orb", &"ward"], "provides": [&"range"]},
	&"mace_sling": {"job": &"mender", "name": "Mace and Sling", "starter": true,
		"weapons": [&"mace", &"sling"], "provides": [&"sustain"]},
	&"bell_staff": {"job": &"mender", "name": "Bell Staff",
		"weapons": [&"bell_swing", &"bell_toll"], "provides": [&"sustain", &"area"]},
	&"censer": {"job": &"mender", "name": "Censer",
		"weapons": [&"censer_swing", &"censer_smoke"], "provides": [&"sustain"]},
}


static func has_item(item_id: StringName) -> bool:
	return ARMOUR.has(item_id) or WEAPON_SETS.has(item_id)


static func get_item(item_id: StringName) -> Dictionary:
	return ARMOUR.get(item_id, WEAPON_SETS.get(item_id, {}))


static func get_display_name(item_id: StringName) -> String:
	return get_item(item_id).get("name", String(item_id))


## Every piece in stable order: armour first, then weapon sets.
static func all_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(ARMOUR.keys())
	for set_id: StringName in WEAPON_SETS:
		ids.append(set_id)
	return ids


static func starter_ids() -> Array[StringName]:
	return all_ids().filter(func(id: StringName) -> bool: return get_item(id).get("starter", false))


static func armour_for_slot(slot: StringName) -> Array[StringName]:
	var ids: Array[StringName] = []
	for item_id: StringName in ARMOUR:
		if ARMOUR[item_id]["slot"] == slot:
			ids.append(item_id)
	return ids


static func weapon_sets_for_job(job_id: StringName) -> Array[StringName]:
	var ids: Array[StringName] = []
	for set_id: StringName in WEAPON_SETS:
		if WEAPON_SETS[set_id]["job"] == job_id:
			ids.append(set_id)
	return ids


## The set a job starts with, or empty for the Novice, who only has the Knife.
static func default_weapon_set(job_id: StringName) -> StringName:
	for set_id in weapon_sets_for_job(job_id):
		if WEAPON_SETS[set_id].get("starter", false):
			return set_id
	return &""

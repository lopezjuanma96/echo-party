class_name WeaponCatalog
extends RefCounted


const KNIFE: WeaponDefinition = preload("res://src/combat/weapons/knife.tres")
const SWORD: WeaponDefinition = preload("res://src/combat/weapons/sword.tres")
const LANCE: WeaponDefinition = preload("res://src/combat/weapons/lance.tres")
const WAND: WeaponDefinition = preload("res://src/combat/weapons/wand.tres")
const STAFF: WeaponDefinition = preload("res://src/combat/weapons/staff.tres")
const MACE: WeaponDefinition = preload("res://src/combat/weapons/mace.tres")
const SLING: WeaponDefinition = preload("res://src/combat/weapons/sling.tres")
const SHIELD: WeaponDefinition = preload("res://src/combat/weapons/shield.tres")
const GREATSWORD_SLASH: WeaponDefinition = preload("res://src/combat/weapons/greatsword_slash.tres")
const GREATSWORD_WHIRL: WeaponDefinition = preload("res://src/combat/weapons/greatsword_whirl.tres")
const STORM_BOLT: WeaponDefinition = preload("res://src/combat/weapons/storm_bolt.tres")
const STORM_BURST: WeaponDefinition = preload("res://src/combat/weapons/storm_burst.tres")
const ORB: WeaponDefinition = preload("res://src/combat/weapons/orb.tres")
const WARD: WeaponDefinition = preload("res://src/combat/weapons/ward.tres")
const BELL_SWING: WeaponDefinition = preload("res://src/combat/weapons/bell_swing.tres")
const BELL_TOLL: WeaponDefinition = preload("res://src/combat/weapons/bell_toll.tres")
const CENSER_SWING: WeaponDefinition = preload("res://src/combat/weapons/censer_swing.tres")
const CENSER_SMOKE: WeaponDefinition = preload("res://src/combat/weapons/censer_smoke.tres")

const WEAPONS := {
	&"knife": KNIFE,
	&"sword": SWORD,
	&"lance": LANCE,
	&"wand": WAND,
	&"staff": STAFF,
	&"mace": MACE,
	&"sling": SLING,
	&"shield": SHIELD,
	&"greatsword_slash": GREATSWORD_SLASH,
	&"greatsword_whirl": GREATSWORD_WHIRL,
	&"storm_bolt": STORM_BOLT,
	&"storm_burst": STORM_BURST,
	&"orb": ORB,
	&"ward": WARD,
	&"bell_swing": BELL_SWING,
	&"bell_toll": BELL_TOLL,
	&"censer_swing": CENSER_SWING,
	&"censer_smoke": CENSER_SMOKE,
}
## The starter loadout of each job. What a hero wears instead is `get_loadout_for`.
const LOADOUTS := {
	&"novice": [&"knife"],
	&"vanguard": [&"sword", &"lance"],
	&"arcanist": [&"wand", &"staff"],
	&"mender": [&"mace", &"sling"],
}


static func get_weapon(weapon_id: StringName) -> WeaponDefinition:
	return WEAPONS.get(weapon_id)


static func get_loadout(job_id: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	for weapon_id: StringName in LOADOUTS.get(job_id, []):
		result.append(weapon_id)
	return result


## The two weapons a job carries in a given outfit: its worn set, or the Knife for
## the Novice, who has no set.
static func get_loadout_for(job_id: StringName, equipment: HeroEquipment) -> Array[StringName]:
	var result: Array[StringName] = []
	var set_id := equipment.get_weapon_set(job_id) if equipment != null else EquipmentCatalog.default_weapon_set(job_id)
	if set_id.is_empty():
		return get_loadout(job_id)
	result.assign(EquipmentCatalog.WEAPON_SETS[set_id]["weapons"])
	return result


static func get_display_name(weapon_id: StringName) -> String:
	var weapon := get_weapon(weapon_id)
	return weapon.display_name if weapon != null else String(weapon_id)

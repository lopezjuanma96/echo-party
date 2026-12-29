class_name HeroEquipment
extends RefCounted
## What one hero wears: a piece or nothing per armour slot, and one weapon set per
## job, because a new hero is dressed before choosing a job. Plain data with no
## knowledge of what the player owns.

const KEYS: Array[String] = ["head", "body", "feet", "weapons"]

var _armour: Dictionary = {}
var _weapon_sets: Dictionary = {}


func get_armour(slot: StringName) -> StringName:
	return _armour.get(slot, &"")


## Wears a piece in its own slot; an empty ID takes the slot's piece off.
func set_armour(slot: StringName, item_id: StringName) -> bool:
	if not EquipmentCatalog.ARMOUR_SLOTS.has(slot):
		return false
	if item_id.is_empty():
		_armour.erase(slot)
		return true
	if EquipmentCatalog.ARMOUR.get(item_id, {}).get("slot", &"") != slot:
		return false
	_armour[slot] = item_id
	return true


## The chosen set for a job, its starter set when none was chosen, or empty for
## the Novice.
func get_weapon_set(job_id: StringName) -> StringName:
	return _weapon_sets.get(job_id, EquipmentCatalog.default_weapon_set(job_id))


func set_weapon_set(set_id: StringName) -> bool:
	if not EquipmentCatalog.WEAPON_SETS.has(set_id):
		return false
	_weapon_sets[EquipmentCatalog.WEAPON_SETS[set_id]["job"]] = set_id
	return true


## Every armour multiplier for a stat combined (1.0 when nothing changes it).
func get_multiplier(stat: StringName) -> float:
	var result := 1.0
	for item_id: StringName in _armour.values():
		result *= float(EquipmentCatalog.ARMOUR[item_id]["stats"].get(String(stat), 1.0))
	return result


func get_max_health_bonus() -> float:
	var result := 0.0
	for item_id: StringName in _armour.values():
		result += float(EquipmentCatalog.ARMOUR[item_id]["stats"].get("max_health", 0.0))
	return result


func duplicate() -> HeroEquipment:
	return HeroEquipment.from_dict(to_dict())


func to_dict() -> Dictionary:
	var weapons := {}
	for job_id: StringName in HeroProgression.JOB_IDS:
		if _weapon_sets.has(job_id):
			weapons[String(job_id)] = String(_weapon_sets[job_id])
	return {
		"head": String(get_armour(&"head")),
		"body": String(get_armour(&"body")),
		"feet": String(get_armour(&"feet")),
		"weapons": weapons,
	}


static func from_dict(data: Variant) -> HeroEquipment:
	if not data is Dictionary:
		return null
	var dictionary: Dictionary = data
	if dictionary.size() != KEYS.size() or not dictionary.has_all(KEYS):
		return null
	var result := HeroEquipment.new()
	for slot in EquipmentCatalog.ARMOUR_SLOTS:
		var value: Variant = dictionary[String(slot)]
		if not value is String or not result.set_armour(slot, StringName(value)):
			return null
	if not dictionary["weapons"] is Dictionary:
		return null
	var weapons: Dictionary = dictionary["weapons"]
	for job_key: Variant in weapons:
		if not job_key is String or not weapons[job_key] is String:
			return null
		var set_id := StringName(weapons[job_key])
		if EquipmentCatalog.WEAPON_SETS.get(set_id, {}).get("job", &"") != StringName(job_key):
			return null
		result.set_weapon_set(set_id)
	return result

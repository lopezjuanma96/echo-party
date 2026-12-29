class_name HeroRecord
extends RefCounted


var runtime_id: String
var display_name: String
var _progression_data: Dictionary
var _equipment_data: Dictionary


func _init(
	new_runtime_id: String = "",
	new_display_name: String = "",
	progression_data: Dictionary = {},
	equipment_data: Dictionary = HeroEquipment.new().to_dict()
) -> void:
	runtime_id = new_runtime_id
	display_name = new_display_name
	_progression_data = progression_data.duplicate(true)
	_equipment_data = equipment_data.duplicate(true)


static func capture(
	new_runtime_id: String,
	new_display_name: String,
	progression: HeroProgression,
	equipment: HeroEquipment = null
) -> HeroRecord:
	if new_runtime_id.is_empty() or new_display_name.is_empty() or progression == null:
		return null
	var worn := equipment if equipment != null else HeroEquipment.new()
	return HeroRecord.new(new_runtime_id, new_display_name, progression.to_dict(), worn.to_dict())


func replay_progression() -> HeroProgression:
	return HeroProgression.from_dict(_progression_data.duplicate(true))


## A copy the caller may change; the record itself never does.
func get_equipment() -> HeroEquipment:
	return HeroEquipment.from_dict(_equipment_data)


func with_equipment(equipment: HeroEquipment) -> HeroRecord:
	if equipment == null:
		return null
	return HeroRecord.new(runtime_id, display_name, _progression_data, equipment.to_dict())


## This record with one more skill rank, or null when its own build cannot buy it.
## An echo below its recorded level spends the record's points, so the recorded
## levels it has not replayed yet stay in place.
func with_skill(skill_id: StringName) -> HeroRecord:
	var build := replay_progression()
	if build == null or not build.learn_skill(skill_id):
		return null
	return HeroRecord.new(runtime_id, display_name, build.to_dict(), _equipment_data)


func extended_with(progression: HeroProgression) -> HeroRecord:
	if progression == null:
		return null
	var current := replay_progression()
	if current == null:
		return null
	var current_choices := current.get_choices()
	var extended_choices := progression.get_choices()
	if progression.level <= current.level or extended_choices.size() <= current_choices.size():
		return null
	for index in current_choices.size():
		if extended_choices[index] != current_choices[index]:
			return null
	var current_skills := current.get_skills()
	if progression.get_skills().slice(0, current_skills.size()) != current_skills:
		return null
	return HeroRecord.new(runtime_id, display_name, progression.to_dict(), _equipment_data)


func to_dict() -> Dictionary:
	return {
		"runtime_id": runtime_id,
		"display_name": display_name,
		"progression": _progression_data.duplicate(true),
		"equipment": _equipment_data.duplicate(true),
	}


static func from_dict(data: Variant) -> HeroRecord:
	if not data is Dictionary:
		return null
	var dictionary: Dictionary = data
	if (
		dictionary.size() != 4
		or not dictionary.has_all(["runtime_id", "display_name", "progression", "equipment"])
	):
		return null
	if (
		not dictionary["runtime_id"] is String
		or String(dictionary["runtime_id"]).is_empty()
		or not dictionary["display_name"] is String
		or String(dictionary["display_name"]).is_empty()
	):
		return null
	var replayed := HeroProgression.from_dict(dictionary["progression"])
	var worn := HeroEquipment.from_dict(dictionary["equipment"])
	if replayed == null or worn == null:
		return null
	return HeroRecord.new(
		String(dictionary["runtime_id"]),
		String(dictionary["display_name"]),
		replayed.to_dict(),
		worn.to_dict()
	)

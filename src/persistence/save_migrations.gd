class_name SaveMigrations
extends RefCounted


const CURRENT_VERSION := 3
const OLD_FLAT_XP_PER_LEVEL := 100


static func migrate(raw: Variant) -> Dictionary:
	return migrate_with(_steps(), CURRENT_VERSION, raw)


## Each step turns a dictionary of version N into version N + 1.
static func _steps() -> Dictionary:
	return {1: _migrate_v1_to_v2, 2: _migrate_v2_to_v3}


## Version 1 levelled at a flat 100 XP; version 2 uses the rising curve in
## `HeroProgression`. A record keeps its level and its choices: only the stored
## experience is rewritten, to the new curve's total for that level plus the
## progress the record had into it. Levels 1 to 5 cost the same under both
## curves, so only records above level 5 change. A record whose stored level
## disagreed with the old curve is left as it was and is rejected by strict
## validation afterwards, exactly as before.
static func _migrate_v1_to_v2(data: Dictionary) -> Dictionary:
	var migrated: Dictionary = data.duplicate(true)
	for key: String in ["roster", "memorial"]:
		if migrated.get(key) is Array:
			for record: Variant in migrated[key]:
				_rehome_record_experience(record)
	if migrated.get("pending") is Dictionary:
		_rehome_record_experience((migrated["pending"] as Dictionary).get("candidate"))
	return migrated


## Version 3 added skill points, equipment and zones. Every hero keeps its level and
## choices and starts with no skill bought, so the points its levels earned are
## there to spend. The party owns the starter equipment and wears nothing.
static func _migrate_v2_to_v3(data: Dictionary) -> Dictionary:
	var migrated: Dictionary = data.duplicate(true)
	migrated["zone_clears"] = {}
	migrated["owned_equipment"] = EquipmentCatalog.starter_ids().map(
		func(id: StringName) -> String: return String(id)
	)
	migrated["hero_equipment"] = HeroEquipment.new().to_dict()
	for key: String in ["roster", "memorial"]:
		if migrated.get(key) is Array:
			for record: Variant in migrated[key]:
				_add_record_skills_and_equipment(record)
	if migrated.get("pending") is Dictionary:
		_add_record_skills_and_equipment((migrated["pending"] as Dictionary).get("candidate"))
	return migrated


static func _add_record_skills_and_equipment(record: Variant) -> void:
	if not record is Dictionary or not (record as Dictionary).get("progression") is Dictionary:
		return
	(record as Dictionary)["progression"]["skills"] = []
	(record as Dictionary)["equipment"] = HeroEquipment.new().to_dict()


static func _rehome_record_experience(record: Variant) -> void:
	if not record is Dictionary or not (record as Dictionary).get("progression") is Dictionary:
		return
	var progression: Dictionary = (record as Dictionary)["progression"]
	var level_value: Variant = progression.get("level")
	var experience_value: Variant = progression.get("experience")
	if not _is_whole_nonnegative(level_value) or not _is_whole_nonnegative(experience_value):
		return
	var level := int(level_value)
	var experience := int(experience_value)
	if level < 1 or level != 1 + experience / OLD_FLAT_XP_PER_LEVEL:
		return
	var into_level := experience % OLD_FLAT_XP_PER_LEVEL
	progression["experience"] = HeroProgression.xp_to_reach(level) + mini(
		into_level, HeroProgression.xp_to_next(level) - 1
	)


static func _is_whole_nonnegative(value: Variant) -> bool:
	if value is int:
		return value >= 0 and value <= SaveDocument.MAX_SAFE_INTEGER
	if value is float:
		return (
			is_finite(value)
			and value >= 0.0
			and value <= float(SaveDocument.MAX_SAFE_INTEGER)
			and value == floor(value)
		)
	return false


static func migrate_with(steps: Dictionary, current: int, raw: Variant) -> Dictionary:
	if not raw is Dictionary:
		return _result(&"invalid", {}, 0)
	var data: Dictionary = raw.duplicate(true)
	if not data.has("version") or not _is_positive_integer(data["version"]):
		return _result(&"invalid", {}, 0)
	var version := int(data["version"])
	var from_version := version
	if current < 1 or version > current:
		return _result(&"too_new" if version > current else &"invalid", {}, from_version)
	data["version"] = version
	while version < current:
		var step_value: Variant = steps.get(version)
		if not step_value is Callable or not Callable(step_value).is_valid():
			return _result(&"invalid", {}, from_version)
		var migrated: Variant = Callable(step_value).call(data)
		if not migrated is Dictionary:
			return _result(&"invalid", {}, from_version)
		data = migrated.duplicate(true)
		version += 1
		data["version"] = version
	return _result(&"ok" if version == from_version else &"migrated", data, from_version)


static func _result(status: StringName, data: Dictionary, from_version: int) -> Dictionary:
	return {"status": status, "data": data, "from_version": from_version}


static func _is_positive_integer(value: Variant) -> bool:
	if value is int:
		return value >= 1 and value <= SaveDocument.MAX_SAFE_INTEGER
	if value is float:
		return (
			is_finite(value)
			and value >= 1.0
			and value <= float(SaveDocument.MAX_SAFE_INTEGER)
			and value == floor(value)
		)
	return false

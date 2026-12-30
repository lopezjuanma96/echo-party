class_name SaveMigrations
extends RefCounted


const CURRENT_VERSION := 4
## The first version whose heroes level as they do now. An older hero cannot be
## replayed under it, so the step to it releases them.
const LEVELLING_VERSION := 4


static func migrate(raw: Variant) -> Dictionary:
	return migrate_with(_steps(), CURRENT_VERSION, raw)


## Each step turns a dictionary of version N into version N + 1.
static func _steps() -> Dictionary:
	return {1: _migrate_v1_to_v2, 2: _migrate_v2_to_v3, 3: _migrate_v3_to_v4}


## Version 2 changed only how a hero's stored experience maps to levels, which no
## longer matters: version 4 releases the heroes of every older save.
static func _migrate_v1_to_v2(data: Dictionary) -> Dictionary:
	return data.duplicate(true)


## Version 3 added skill points, equipment and zones. The party owns the starter
## equipment and wears nothing.
static func _migrate_v2_to_v3(data: Dictionary) -> Dictionary:
	var migrated: Dictionary = data.duplicate(true)
	migrated["zone_clears"] = {}
	migrated["owned_equipment"] = EquipmentCatalog.starter_ids().map(
		func(id: StringName) -> String: return String(id)
	)
	migrated["hero_equipment"] = HeroEquipment.new().to_dict()
	return migrated


## Version 4 moved the job from level 3 to level 5 on a new XP curve. A hero is its
## ordered choices, and an old history has its job where an attribute now belongs,
## so the party, the memorial and a hero waiting for a place are released. The hero
## counter, unlocks, clears and all equipment are kept.
static func _migrate_v3_to_v4(data: Dictionary) -> Dictionary:
	var migrated: Dictionary = data.duplicate(true)
	migrated["roster"] = []
	migrated["memorial"] = []
	migrated["pending"] = null
	return migrated


## Whether a save holds any hero: what the step to `LEVELLING_VERSION` releases.
static func has_heroes(raw: Variant) -> bool:
	if not raw is Dictionary:
		return false
	var data: Dictionary = raw
	for key: String in ["roster", "memorial"]:
		if data.get(key) is Array and not (data[key] as Array).is_empty():
			return true
	return data.get("pending") is Dictionary and (data["pending"] as Dictionary).get("candidate") != null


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

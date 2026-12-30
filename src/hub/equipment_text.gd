class_name EquipmentText
extends RefCounted
## Plain words for what a piece of equipment does and what changes when one takes
## the place of another. It only reads `EquipmentCatalog`; a stat it has no
## sentence for still prints as a multiplier, so new pieces never show blank.

const UP := "▲"
const DOWN := "▼"
## `more` is the sentence for a multiplier above 1, `less` for one below it, and
## `good_when_more` says which way helps the wearer.
const STATS := {
	"move_speed": {"more": "Moves %d%% faster", "less": "Moves %d%% slower", "good_when_more": true},
	"dodge_distance": {"more": "Dodge goes %d%% further", "less": "Dodge goes %d%% shorter", "good_when_more": true},
	"dodge_cooldown": {"more": "Dodge recharges %d%% slower", "less": "Dodge recharges %d%% faster", "good_when_more": false},
	"spell_cooldown": {"more": "Spells recharge %d%% slower", "less": "Spells recharge %d%% faster", "good_when_more": false},
	"cast_range": {"more": "Spells reach %d%% further", "less": "Spells reach %d%% less far", "good_when_more": true},
	"spell_area": {"more": "Spell areas %d%% wider", "less": "Spell areas %d%% narrower", "good_when_more": true},
	"attack_range": {"more": "Attacks reach %d%% further", "less": "Attacks reach %d%% less far", "good_when_more": true},
	"attack_cooldown": {"more": "Attacks come %d%% slower", "less": "Attacks come %d%% quicker", "good_when_more": false},
	"damage_taken": {"more": "Takes %d%% more damage", "less": "Takes %d%% less damage", "good_when_more": false},
}
## Pieces are rolled from the run seed, so they all have the same sources.
const EARNED_BY := "Equipment doors, some bonus goals, or a zone's first Trial clear"
const SLOT_NAMES := {&"head": "Head", &"body": "Body", &"feet": "Feet"}
const NEED_NAMES := {&"interrupt": "Interrupt", &"area": "Area", &"range": "Range", &"sustain": "Sustain"}


## One entry per stat the piece changes: {text, good}. `good` is null for a stat
## the table does not know.
static func stat_lines(stats: Dictionary) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	for key: String in stats:
		var line := _line(key, float(stats[key]))
		if not line.is_empty():
			lines.append(line)
	return lines


static func _line(key: String, value: float) -> Dictionary:
	if key == "max_health":
		if is_zero_approx(value):
			return {}
		return {"text": "%s%d health" % ["+" if value > 0.0 else "−", roundi(absf(value))], "good": value > 0.0}
	var percent := roundi(absf(value - 1.0) * 100.0)
	if percent == 0:
		return {}
	var known: Dictionary = STATS.get(key, {})
	if known.is_empty():
		return {"text": "%s ×%.2f" % [key.capitalize().to_lower(), value], "good": null}
	var more := value > 1.0
	return {
		"text": String(known["more"] if more else known["less"]) % percent,
		"good": more == bool(known["good_when_more"]),
	}


## "▲ Moves 10% faster" and "▼ 10 less health", one per line.
static func marked(lines: Array[Dictionary]) -> Array[String]:
	var result: Array[String] = []
	for line in lines:
		var mark := "·" if line["good"] == null else (UP if line["good"] else DOWN)
		result.append("%s %s" % [mark, line["text"]])
	return result


static func armour_lines(item_id: StringName) -> Array[String]:
	return marked(stat_lines(EquipmentCatalog.ARMOUR.get(item_id, {}).get("stats", {})))


## What a weapon set gives, in words: both buttons and the needs it covers.
static func weapon_set_lines(set_id: StringName) -> Array[String]:
	var set: Dictionary = EquipmentCatalog.WEAPON_SETS.get(set_id, {})
	var lines: Array[String] = []
	var weapons: Array = set.get("weapons", [])
	var buttons := attack_buttons()
	for index in weapons.size():
		lines.append("%s: %s" % [buttons[mini(index, 1)], weapon_name(StringName(weapons[index]))])
	lines.append("Uses %s" % ", ".join(attributes(set_id).map(AttributeInfo.get_display_name)))
	lines.append("Covers %s" % ("nothing" if provides(set_id).is_empty() else ", ".join(provides(set_id).map(need_name))))
	return lines


## The attributes that raise a set's damage or healing, in button order.
static func attributes(set_id: StringName) -> Array[StringName]:
	var found: Array[StringName] = []
	for weapon_id: StringName in EquipmentCatalog.WEAPON_SETS.get(set_id, {}).get("weapons", []):
		var weapon := WeaponCatalog.get_weapon(weapon_id)
		for scaling: StringName in [weapon.scaling, weapon.heal_scaling]:
			if not scaling.is_empty() and not found.has(scaling):
				found.append(scaling)
	return found


static func provides(set_id: StringName) -> Array:
	return EquipmentCatalog.WEAPON_SETS.get(set_id, {}).get("provides", [])


static func need_name(need: Variant) -> String:
	return String(NEED_NAMES.get(StringName(need), String(need).capitalize()))


static func weapon_name(weapon_id: StringName) -> String:
	var weapon := WeaponCatalog.get_weapon(weapon_id)
	return weapon.display_name if weapon != null else String(weapon_id).capitalize().replace("_", " ")


static func item_lines(item_id: StringName) -> Array[String]:
	if EquipmentCatalog.WEAPON_SETS.has(item_id):
		return weapon_set_lines(item_id)
	return armour_lines(item_id)


## What wearing `new_id` instead of `old_id` changes, in words. An empty `old_id`
## is nothing worn. Same-slot armour compares stat by stat; weapon sets compare
## their buttons and the needs they cover.
static func change_lines(old_id: StringName, new_id: StringName) -> Array[String]:
	if new_id == old_id:
		return []
	if EquipmentCatalog.WEAPON_SETS.has(new_id):
		return _set_change(old_id, new_id)
	var before: Dictionary = EquipmentCatalog.ARMOUR.get(old_id, {}).get("stats", {})
	var after: Dictionary = EquipmentCatalog.ARMOUR.get(new_id, {}).get("stats", {})
	var delta := {}
	var keys := before.keys()
	for key: Variant in after:
		if not keys.has(key):
			keys.append(key)
	for key: String in keys:
		if key == "max_health":
			delta[key] = float(after.get(key, 0.0)) - float(before.get(key, 0.0))
		else:
			delta[key] = float(after.get(key, 1.0)) / float(before.get(key, 1.0))
	return marked(stat_lines(delta))


static func _set_change(old_id: StringName, new_id: StringName) -> Array[String]:
	var lines: Array[String] = []
	var old_provides := provides(old_id)
	var new_provides := provides(new_id)
	for need: Variant in new_provides:
		if not old_provides.has(need):
			lines.append("%s Covers %s" % [UP, need_name(need)])
	for need: Variant in old_provides:
		if not new_provides.has(need):
			lines.append("%s No longer covers %s" % [DOWN, need_name(need)])
	var old_weapons: Array = EquipmentCatalog.WEAPON_SETS.get(old_id, {}).get("weapons", [])
	var new_weapons: Array = EquipmentCatalog.WEAPON_SETS[new_id]["weapons"]
	for index in new_weapons.size():
		if index >= old_weapons.size() or old_weapons[index] != new_weapons[index]:
			lines.append("· %s becomes %s" % [attack_buttons()[mini(index, 1)], weapon_name(StringName(new_weapons[index]))])
	return lines


## The sum of everything a set of worn pieces does, for the "wearing now" line.
static func worn_summary(equipment: HeroEquipment) -> String:
	var totals := {}
	for slot in EquipmentCatalog.ARMOUR_SLOTS:
		var item_id := equipment.get_armour(slot)
		if item_id.is_empty():
			continue
		var stats: Dictionary = EquipmentCatalog.ARMOUR[item_id]["stats"]
		for key: String in stats:
			if key == "max_health":
				totals[key] = float(totals.get(key, 0.0)) + float(stats[key])
			else:
				totals[key] = float(totals.get(key, 1.0)) * float(stats[key])
	if totals.is_empty():
		return "Wearing nothing yet"
	return "  ".join(marked(stat_lines(totals)))


## The two attack buttons, named for the device in use.
static func attack_buttons() -> Array[String]:
	return [InputPrompt.by_device("Left click", "RT"), InputPrompt.by_device("Right click", "LT")]

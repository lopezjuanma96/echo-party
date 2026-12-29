class_name EquipmentInfo
extends RefCounted
## Plain words for equipment, read from EquipmentCatalog and the weapon data so they
## cannot drift from the numbers: one line per piece (`+10% move speed · -10 HP`),
## one per weapon of a set, and what a set covers. For the sheets and the Armoury.

const STAT_NAMES := {
	"move_speed": "move speed",
	"dodge_distance": "dodge distance",
	"dodge_cooldown": "dodge cooldown",
	"attack_range": "attack range",
	"attack_cooldown": "attack cooldown",
	"cast_range": "cast range",
	"spell_cooldown": "spell cooldown",
	"spell_area": "spell area",
	"damage_taken": "damage taken",
}
## What a dodge stat does for an echo, who has no roll: its sidestep.
const ECHO_DODGE_NOTE := "Echoes sidestep threats instead of rolling"


## One stat of a piece as words: `+10% move speed`, `-10 HP`.
static func stat_text(stat: String, value: float) -> String:
	if stat == "max_health":
		return "%s%d HP" % ["+" if value >= 0.0 else "-", roundi(absf(value))]
	var percent := roundi((value - 1.0) * 100.0)
	return "%s%d%% %s" % ["+" if percent >= 0 else "-", absi(percent), STAT_NAMES.get(stat, stat)]


## `+10% move speed · -10 HP` for armour; the two weapons for a set.
static func summary(item_id: StringName) -> String:
	var item := EquipmentCatalog.get_item(item_id)
	if item.is_empty():
		return ""
	if item.has("weapons"):
		var names: Array[String] = []
		for weapon_id: StringName in item["weapons"]:
			names.append(WeaponCatalog.get_display_name(weapon_id))
		return " · ".join(names)
	var parts: Array[String] = []
	var stats: Dictionary = item["stats"]
	for stat: String in stats:
		parts.append(stat_text(stat, float(stats[stat])))
	return " · ".join(parts)


## True when a piece has a stat that means a roll for the hero and a sidestep for an
## echo, so the Armoury can add ECHO_DODGE_NOTE.
static func has_dodge_stat(item_id: StringName) -> bool:
	var stats: Dictionary = EquipmentCatalog.get_item(item_id).get("stats", {})
	return stats.has("dodge_distance") or stats.has("dodge_cooldown")


## What a weapon does, with its numbers: `Hold: block 70% from the front...`.
static func weapon_text(weapon: WeaponDefinition) -> String:
	var kind := WeaponDefinition.AttackKind
	match weapon.attack_kind:
		kind.BLOCK:
			return "Hold: block %d%% from the front, walk at %d%%. Press: shove, breaks casts" % [
				roundi(weapon.block_reduction * 100.0), roundi(weapon.block_move_scale * 100.0)]
		kind.WHIRL:
			return "Full circle after %.1f s, reach %d" % [weapon.windup, roundi(weapon.attack_range)]
		kind.WARD:
			return "Barrier soaks %d hits for %d s, then %d s to recover" % [
				weapon.ward_hits, roundi(weapon.ward_duration), roundi(weapon.cooldown)]
		kind.TOLL:
			return "Ring of %d: small damage, heals friends inside %d" % [
				roundi(weapon.attack_range), roundi(weapon.heal_amount)]
		kind.CLOUD:
			return "Smoke: enemies inside deal %d%% less for %d s" % [
				roundi(weapon.cloud_weaken * 100.0), roundi(weapon.cloud_duration)]
	var text := weapon.summary
	if text.is_empty():
		text = ("Shot, range %d" if weapon.attack_kind == kind.PROJECTILE else "Swing, reach %d") % roundi(weapon.attack_range)
	if weapon.interrupts:
		text += ", breaks casts"
	return text


## The sheet's line for a set: its name and the Trial needs it covers.
static func set_line(job_id: StringName, equipment: HeroEquipment) -> String:
	var set_id := equipment.get_weapon_set(job_id)
	if set_id.is_empty():
		return "Knife"
	var provides: Array[String] = []
	for need: StringName in EquipmentCatalog.WEAPON_SETS[set_id]["provides"]:
		provides.append(PartyNeeds.need_label(need))
	return "%s · covers %s" % [EquipmentCatalog.get_display_name(set_id), " ".join(provides)]

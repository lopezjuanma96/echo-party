class_name RoomRewards
extends RefCounted
## The rewards that are not items: equipment unlocked for the whole party, healing
## and echo XP. Equipment is rolled from the seed and what is already owned, so a
## run that is replayed with the same collection unlocks the same piece.

## Share of max health a healing reward restores; a met bonus goal makes it full.
const HEAL_FRACTION := 0.5
## XP a reward gives each living echo before its own fade; a bonus goal doubles it.
const ECHO_XP := 120
const SEED_SALT := 0x3ea1d7


## A piece the party does not own yet, or empty when it owns everything.
static func roll_equipment(run_seed: int, position: int, owned: Array[StringName], salt := 0) -> StringName:
	var missing: Array[StringName] = []
	for item_id in EquipmentCatalog.all_ids():
		if not owned.has(item_id):
			missing.append(item_id)
	if missing.is_empty():
		return &""
	var random := RandomNumberGenerator.new()
	random.seed = ((run_seed * 2654435761) ^ ((position + 11) * 40503) ^ SEED_SALT ^ (salt * 7919)) & 0x7fffffff
	return missing[random.randi_range(0, missing.size() - 1)]


## Rewards a door should not promise: equipment when nothing is left to find, and
## echo XP with no echo to spend it on.
static func unavailable(owned: Array[StringName], living_echoes: int) -> Array[StringName]:
	var types: Array[StringName] = []
	if EquipmentCatalog.all_ids().all(func(item_id: StringName) -> bool: return owned.has(item_id)):
		types.append(RunPlan.REWARD_EQUIPMENT)
	if living_echoes <= 0:
		types.append(RunPlan.REWARD_ECHO_XP)
	return types

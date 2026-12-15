class_name LootTable
extends RefCounted
## What each cleared combat room offers. Offers depend only on the run seed and
## the tier, never on what was picked, and use their own random stream so no
## room, enemy, or Trial roll moves.


const LOOT_SEED_STRIDE := 15485863
const CHARM_POOL: Array[StringName] = [&"clapper_charm", &"salve_knot", &"splinter_bead"]
## Per tier, the places in the shuffled charm pool that the clear offers.
const CHARM_OFFERS := {0: [0, 1], 2: [2]}
## World positions in the offered order, off the line from the entry to the door.
const PICKUP_POSITIONS: Array[Vector2] = [Vector2(520.0, -200.0), Vector2(520.0, 200.0)]


static func offer(run_seed: int, tier: int) -> Array[StringName]:
	var random := RandomNumberGenerator.new()
	random.seed = run_seed + LOOT_SEED_STRIDE
	var charms := _shuffled(CHARM_POOL, random)
	var offered: Array[StringName] = []
	for place: int in CHARM_OFFERS.get(tier, []):
		if place < charms.size():
			offered.append(charms[place])
	return offered


## `Array.shuffle` draws from the global generator, so shuffle by hand.
static func _shuffled(pool: Array[StringName], random: RandomNumberGenerator) -> Array[StringName]:
	var result: Array[StringName] = pool.duplicate()
	for index in range(result.size() - 1, 0, -1):
		var other := random.randi_range(0, index)
		var held := result[index]
		result[index] = result[other]
		result[other] = held
	return result

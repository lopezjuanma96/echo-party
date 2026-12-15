class_name LootTable
extends RefCounted
## What each cleared combat room offers. Offers depend only on the run seed and
## the tier, never on what was picked, and draw no random numbers, so no room,
## enemy, or Trial roll moves.


const CHARM_POOL: Array[StringName] = [&"clapper_charm", &"salve_knot", &"splinter_bead"]
const CONSUMABLE_POOL: Array[StringName] = [&"rally_flask", &"hush_powder"]
## Per tier, the places in the shuffled pools that the clear offers.
const CHARM_OFFERS := {0: [0, 1], 2: [2]}
const CONSUMABLE_OFFERS := {1: [0], 2: [1]}
## World positions in the offered order, off the line from the entry to the door.
const PICKUP_POSITIONS: Array[Vector2] = [Vector2(520.0, -200.0), Vector2(520.0, 200.0)]


static func offer(run_seed: int, tier: int) -> Array[StringName]:
	var charms := _rotated(CHARM_POOL, run_seed)
	var consumables := _rotated(CONSUMABLE_POOL, run_seed)
	var offered: Array[StringName] = []
	_append_places(offered, charms, CHARM_OFFERS.get(tier, []))
	_append_places(offered, consumables, CONSUMABLE_OFFERS.get(tier, []))
	return offered


static func _append_places(offered: Array[StringName], pool: Array[StringName], places: Array) -> void:
	for place: int in places:
		if place < pool.size():
			offered.append(pool[place])


## Run seeds step by a prime, so the next hero number always starts at another
## item. A shuffle would repeat the room 1 pair one time in three.
static func _rotated(pool: Array[StringName], run_seed: int) -> Array[StringName]:
	var result: Array[StringName] = []
	for index in pool.size():
		result.append(pool[posmod(run_seed + index, pool.size())])
	return result

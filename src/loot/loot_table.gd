class_name LootTable
extends RefCounted
## What a cleared room offers when its reward is an item. The reward type comes
## from the door the party took (see `RunPlan`); the pools are rotated by the run
## seed and the room's position, so an offer depends on nothing else, and draws no
## random numbers: no room, enemy, or Trial roll moves.


const CHARM_POOL: Array[StringName] = [&"clapper_charm", &"salve_knot", &"splinter_bead"]
const CONSUMABLE_POOL: Array[StringName] = [&"rally_flask", &"hush_powder"]
## How far the offer stands from the exit wall, and how far apart the pickups are.
const PICKUP_DEPTH := 520.0
const PAIR_SPREAD := 180.0
const SINGLE_SPREAD := 400.0
const FREE_WALL := 100.0
const FREE_SOLID := 100.0
const FREE_APART := 140.0
const RING_STEP := 40.0
const RING_DIRECTIONS := 12
const RING_COUNT := 25


## The offered item IDs, in pickup order. A charm reward is two charms, a
## consumable reward both consumables. A met bonus goal adds one item of the other
## class. Healing, echo XP and equipment rewards are not items: they offer nothing.
static func offer(run_seed: int, position: int, reward := RunPlan.REWARD_CHARM, bonus := false) -> Array[StringName]:
	var charms := _rotated(CHARM_POOL, run_seed + position * 3 if position > 0 else run_seed)
	var consumables := _rotated(CONSUMABLE_POOL, run_seed + position)
	var offered: Array[StringName] = []
	match reward:
		RunPlan.REWARD_CHARM:
			offered.append_array(charms.slice(0, 2))
			if bonus:
				offered.append(consumables[0])
		RunPlan.REWARD_CONSUMABLE:
			offered.append_array(consumables)
			if bonus:
				offered.append(charms[0])
	return offered


## Where the offer's pickups stand: a row across the room off the line to the door,
## moved to the nearest free ground when a pillar, a block or a wall is in the way.
static func pickup_positions(room_id: StringName, count: int, door_count: int) -> Array[Vector2]:
	var bounds := RoomCatalog.get_bounds(room_id)
	var solids := RoomCatalog.get_obstacles(room_id)
	solids.append_array(RoomCatalog.get_doors(room_id, door_count))
	var spread := PAIR_SPREAD if door_count > 1 else SINGLE_SPREAD
	var positions: Array[Vector2] = []
	for slot in count:
		var across := (slot - (count - 1) / 2.0) * spread
		var ideal: Vector2
		match RoomCatalog.get_exit_side(room_id):
			RoomCatalog.SIDE_NORTH:
				ideal = Vector2(across, bounds.position.y + PICKUP_DEPTH)
			RoomCatalog.SIDE_SOUTH:
				ideal = Vector2(across, bounds.end.y - PICKUP_DEPTH)
			_:
				ideal = Vector2(bounds.end.x - PICKUP_DEPTH, across)
		positions.append(_free_near(ideal, bounds.grow(-FREE_WALL), solids, positions))
	return positions


## The first free spot on rings of growing radius around `ideal`.
static func _free_near(ideal: Vector2, inside: Rect2, solids: Array[Rect2], taken: Array[Vector2]) -> Vector2:
	for ring in RING_COUNT:
		for step in (1 if ring == 0 else RING_DIRECTIONS):
			var point := ideal + Vector2.from_angle(TAU * step / RING_DIRECTIONS) * ring * RING_STEP
			if inside.has_point(point) and _is_free(point, solids, taken):
				return point
	return ideal


static func _is_free(point: Vector2, solids: Array[Rect2], taken: Array[Vector2]) -> bool:
	for rect in solids:
		if point.distance_to(point.clamp(rect.position, rect.end)) < FREE_SOLID:
			return false
	for other in taken:
		if point.distance_to(other) < FREE_APART:
			return false
	return true


## Run seeds step by a prime, so the next hero number always starts at another
## item. A shuffle would repeat the room 1 pair one time in three.
static func _rotated(pool: Array[StringName], rotation: int) -> Array[StringName]:
	var result: Array[StringName] = []
	for index in pool.size():
		result.append(pool[posmod(rotation + index, pool.size())])
	return result

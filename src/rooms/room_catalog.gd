class_name RoomCatalog
extends RefCounted
## Static room data keyed by stable ID. A run walks one room from each tier in
## order, then the renewable open arena. Positions are world coordinates.


const KIND_COMBAT := &"combat"
const KIND_ARENA := &"arena"
const ARENA_ROOM_ID := &"open_arena"
const COMBAT_ENTRY := Vector2(-360.0, 0.0)
## Doorway on the east wall, shared by every room with an exit.
const EAST_EXIT := Rect2(836.0, -96.0, 64.0, 192.0)

## Ordered tiers; the run seed picks one room ID from each pool.
const TIERS := [
	[&"gate_yard"],
]

const ROOMS := {
	&"gate_yard": {
		"display_name": "Gate Yard",
		"kind": KIND_COMBAT,
		"entry": COMBAT_ENTRY,
		"exit": EAST_EXIT,
		"waves": [
			{"max_alive": 0, "spawns": [
				{"enemy_id": &"drifter", "position": Vector2(60.0, -180.0), "count": 1},
				{"enemy_id": &"drifter", "position": Vector2(60.0, 180.0), "count": 1},
			]},
			{"max_alive": 0, "spawns": [
				{"enemy_id": &"drifter", "position": Vector2(220.0, -60.0), "count": 1},
				{"enemy_id": &"drifter", "position": Vector2(220.0, 60.0), "count": 1},
			]},
		],
	},
	ARENA_ROOM_ID: {
		"display_name": "Open Arena",
		"kind": KIND_ARENA,
		"entry": Vector2.ZERO,
	},
}


static func has_room(room_id: StringName) -> bool:
	return ROOMS.has(room_id)


static func get_room(room_id: StringName) -> Dictionary:
	return ROOMS.get(room_id, {})


static func get_kind(room_id: StringName) -> StringName:
	return get_room(room_id).get("kind", &"")


static func get_entry(room_id: StringName) -> Vector2:
	return get_room(room_id).get("entry", Vector2.ZERO)


## The doorway, or an empty Rect2 for a room with no exit.
static func get_exit(room_id: StringName) -> Rect2:
	return get_room(room_id).get("exit", Rect2())


static func get_waves(room_id: StringName) -> Array:
	return get_room(room_id).get("waves", [])


## The tier whose pool holds the room, or -1 (the open arena).
static func get_tier(room_id: StringName) -> int:
	for tier in TIERS.size():
		if TIERS[tier].has(room_id):
			return tier
	return -1


static func build_sequence(run_seed: int) -> Array[StringName]:
	var random := RandomNumberGenerator.new()
	random.seed = run_seed
	var sequence: Array[StringName] = []
	for pool: Array in TIERS:
		sequence.append(pool[random.randi_range(0, pool.size() - 1)])
	return sequence

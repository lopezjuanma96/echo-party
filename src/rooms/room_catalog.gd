class_name RoomCatalog
extends RefCounted
## Static room data keyed by stable ID. A run walks one room from each tier in
## order, then the renewable open arena. Positions are world coordinates.


const KIND_COMBAT := &"combat"
const KIND_TRIAL := &"trial"
const KIND_ARENA := &"arena"
const ARENA_ROOM_ID := &"open_arena"
const TRIAL_ROOM_ID := &"trial_hall"
const COMBAT_ENTRY := Vector2(-360.0, 0.0)
## Doorway on the east wall, shared by every room with an exit.
const EAST_EXIT := Rect2(836.0, -96.0, 64.0, 192.0)
const PILLAR_SIZE := Vector2(64.0, 64.0)
const BLOCK_SIZE := Vector2(96.0, 96.0)

## Ordered tiers; the run seed picks one room ID from each pool.
const TIERS := [
	[&"gate_yard"],
	[&"slinger_walk", &"skitter_pens"],
	[&"bell_vestry", &"brute_yard"],
	[TRIAL_ROOM_ID],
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
			], "per_echo": [
				[{"enemy_id": &"drifter", "position": Vector2(200.0, 0.0), "count": 1}],
				[{"enemy_id": &"skitter", "position": Vector2(300.0, -60.0), "count": 2}],
			]},
			{"max_alive": 0, "spawns": [
				{"enemy_id": &"drifter", "position": Vector2(220.0, -60.0), "count": 1},
				{"enemy_id": &"drifter", "position": Vector2(220.0, 60.0), "count": 1},
			], "per_echo": [
				[{"enemy_id": &"drifter", "position": Vector2(320.0, 180.0), "count": 1}],
				[{"enemy_id": &"skitter", "position": Vector2(320.0, -180.0), "count": 2}],
			]},
		],
	},
	&"slinger_walk": {
		"display_name": "Slinger Walk",
		"kind": KIND_COMBAT,
		"entry": COMBAT_ENTRY,
		"exit": EAST_EXIT,
		"entry_heal_fraction": 0.25,
		"obstacles": [
			Rect2(Vector2(-96.0, -192.0), PILLAR_SIZE),
			Rect2(Vector2(-96.0, 128.0), PILLAR_SIZE),
		],
		"waves": [
			{"max_alive": 0, "spawns": [
				{"enemy_id": &"slinger", "position": Vector2(220.0, -120.0), "count": 1},
			], "per_echo": [
				[{"enemy_id": &"skitter", "position": Vector2(240.0, 60.0), "count": 2}],
				[{"enemy_id": &"slinger", "position": Vector2(260.0, 180.0), "count": 1}],
			]},
			{"max_alive": 0, "spawns": [
				{"enemy_id": &"skitter", "position": Vector2(180.0, 140.0), "count": 4},
			], "per_echo": [
				[{"enemy_id": &"skitter", "position": Vector2(260.0, -120.0), "count": 2}],
				[{"enemy_id": &"slinger", "position": Vector2(340.0, 20.0), "count": 1}],
			]},
		],
	},
	&"skitter_pens": {
		"display_name": "Skitter Pens",
		"kind": KIND_COMBAT,
		"entry": COMBAT_ENTRY,
		"exit": EAST_EXIT,
		"entry_heal_fraction": 0.25,
		"obstacles": [
			Rect2(Vector2(40.0, -32.0), PILLAR_SIZE),
			Rect2(Vector2(360.0, -224.0), PILLAR_SIZE),
			Rect2(Vector2(360.0, 160.0), PILLAR_SIZE),
		],
		"waves": [
			{"max_alive": 0, "spawns": [
				{"enemy_id": &"skitter", "position": Vector2(220.0, 100.0), "count": 4},
			], "per_echo": [
				[{"enemy_id": &"skitter", "position": Vector2(220.0, -100.0), "count": 2}],
				[{"enemy_id": &"slinger", "position": Vector2(240.0, -220.0), "count": 1}],
			]},
			{"max_alive": 0, "spawns": [
				{"enemy_id": &"slinger", "position": Vector2(240.0, -80.0), "count": 1},
			], "per_echo": [
				[{"enemy_id": &"skitter", "position": Vector2(240.0, 60.0), "count": 2}],
				[{"enemy_id": &"slinger", "position": Vector2(240.0, 180.0), "count": 1}],
			]},
		],
	},
	&"bell_vestry": {
		"display_name": "Bell Vestry",
		"kind": KIND_COMBAT,
		"entry": COMBAT_ENTRY,
		"exit": EAST_EXIT,
		"entry_heal_fraction": 0.25,
		"obstacles": [
			Rect2(Vector2(-140.0, -200.0), PILLAR_SIZE),
			Rect2(Vector2(-140.0, 136.0), PILLAR_SIZE),
			Rect2(Vector2(260.0, -200.0), PILLAR_SIZE),
			Rect2(Vector2(260.0, 136.0), PILLAR_SIZE),
		],
		"waves": [
			{"max_alive": 0, "spawns": [
				{"enemy_id": &"hexcaller", "position": Vector2(140.0, -20.0), "count": 1},
			], "per_echo": [
				[{"enemy_id": &"skitter", "position": Vector2(200.0, 50.0), "count": 2}],
				[{"enemy_id": &"slinger", "position": Vector2(400.0, 0.0), "count": 1}],
			]},
			{"max_alive": 0, "spawns": [
				{"enemy_id": &"brute", "position": Vector2(140.0, 40.0), "count": 1},
			], "per_echo": [
				[{"enemy_id": &"skitter", "position": Vector2(200.0, -60.0), "count": 2}],
				[{"enemy_id": &"hexcaller", "position": Vector2(400.0, 0.0), "count": 1}],
			]},
		],
	},
	&"brute_yard": {
		"display_name": "Brute Yard",
		"kind": KIND_COMBAT,
		"entry": COMBAT_ENTRY,
		"exit": EAST_EXIT,
		"entry_heal_fraction": 0.25,
		"obstacles": [Rect2(Vector2(-48.0, -48.0), BLOCK_SIZE)],
		"waves": [
			{"max_alive": 0, "spawns": [
				{"enemy_id": &"brute", "position": Vector2(200.0, -160.0), "count": 1},
			], "per_echo": [
				[{"enemy_id": &"skitter", "position": Vector2(220.0, 60.0), "count": 2}],
				[{"enemy_id": &"slinger", "position": Vector2(320.0, 0.0), "count": 1}],
			]},
			{"max_alive": 0, "spawns": [
				{"enemy_id": &"hexcaller", "position": Vector2(220.0, 160.0), "count": 1},
			], "per_echo": [
				[{"enemy_id": &"skitter", "position": Vector2(200.0, -100.0), "count": 2}],
				[{"enemy_id": &"brute", "position": Vector2(280.0, -40.0), "count": 1}],
			]},
		],
	},
	# The Trial's waves come from EncounterCatalog, whose layouts assume a hero
	# at the origin.
	TRIAL_ROOM_ID: {
		"display_name": "Trial Hall",
		"kind": KIND_TRIAL,
		"entry": Vector2.ZERO,
		"exit": EAST_EXIT,
		"entry_heal_fraction": 1.0,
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


## Fraction of max health restored to the party when it walks into the room.
static func get_entry_heal_fraction(room_id: StringName) -> float:
	return get_room(room_id).get("entry_heal_fraction", 0.0)


## Solid pillar rects in world coordinates (top-left corner plus size). The arena
## builds their collision from these, and a tile renderer can skin the same rects.
static func get_obstacles(room_id: StringName) -> Array[Rect2]:
	var obstacles: Array[Rect2] = []
	obstacles.assign(get_room(room_id).get("obstacles", []))
	return obstacles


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

class_name RoomCatalog
extends RefCounted
## Static room data keyed by stable ID. A run walks `RunPlan`'s positions through
## the zones' room pools, then the open arena. Positions are world coordinates
## around the room's centre.
##
## A room is `size` (default 1800×1100), the side its door is on (`exit_side`, east
## by default) and the entry opposite it, `obstacles`, `waves`, an `objective`
## (default `clear`), an endless `stream` for every objective but `clear`, `hazards`
## and an `xp` budget that the whole room pays out, no more and no less. A spawn is
## {enemy_id, position, count, modifier} or the short form [enemy_id, position, count,
## modifier]; the modifier is an elite ID from `EnemyModifiers`, or left out.


const KIND_COMBAT := &"combat"
const KIND_TRIAL := &"trial"
const KIND_ARENA := &"arena"
const ARENA_ROOM_ID := &"open_arena"
const TRIAL_ROOM_ID := &"trial_hall"
const DEFAULT_SIZE := Vector2(1800.0, 1100.0)
## The west entry sits this far in, clear of the HUD column; the others this far.
const ENTRY_MARGIN := 540.0
const SIDE_ENTRY_MARGIN := 300.0
const DOOR_DEPTH := 64.0
const DOOR_LENGTH := 192.0
const PAIR_DOOR_LENGTH := 160.0
const PAIR_DOOR_OFFSET := 200.0
const COMBAT_ENTRY := Vector2(-360.0, 0.0)
## The single doorway of a default-size room with its exit east.
const EAST_EXIT := Rect2(836.0, -96.0, 64.0, 192.0)
const PILLAR_SIZE := Vector2(64.0, 64.0)
const BLOCK_SIZE := Vector2(96.0, 96.0)
const REINFORCEMENT_INSET := 200.0
const REINFORCEMENT_ENTRY_CLEARANCE := 360.0
const REINFORCEMENT_PILLAR_CLEARANCE := 100.0
## Enemy, the direction (radians) to look in first, and the count.
const REINFORCEMENT_GROUPS := [
	[&"skitter", -PI / 2.0, 2],
	[&"slinger", PI / 2.0, 1],
	[&"skitter", PI, 2],
]
const SIDE_EAST := &"east"
const SIDE_NORTH := &"north"
const SIDE_SOUTH := &"south"
const CASTER_IDS: Array[StringName] = [&"hexcaller", &"bellringer"]

const TRIAL_ROOM := {
	"display_name": "Trial Hall",
	"kind": KIND_TRIAL,
	"entry": Vector2.ZERO,
	"exit_side": SIDE_EAST,
	"entry_heal_fraction": 1.0,
}
const ARENA_ROOM := {
	"display_name": "Open Arena",
	"kind": KIND_ARENA,
	"entry": Vector2.ZERO,
}

## Zone 1's rooms; the other zones' are in their own files.
static var ROOMS: Dictionary = _build_rooms()


static func _build_rooms() -> Dictionary:
	var rooms := {}
	for source: Dictionary in [OldCourtRooms.ROOMS, CloisterRooms.ROOMS, FoundryRooms.ROOMS]:
		for room_id: StringName in source:
			rooms[room_id] = _normalised(source[room_id])
	rooms[TRIAL_ROOM_ID] = TRIAL_ROOM
	rooms[ARENA_ROOM_ID] = ARENA_ROOM
	return rooms


static func _normalised(room: Dictionary) -> Dictionary:
	var result := room.duplicate(true)
	if result.has("waves"):
		for wave: Dictionary in result["waves"]:
			wave["spawns"] = _spawns(wave["spawns"])
			if wave.has("per_echo"):
				wave["per_echo"] = (wave["per_echo"] as Array).map(_spawns)
			elif result.get("objective", {}).get("kind", &"clear") == &"clear":
				wave["per_echo"] = _reinforcements(wave["spawns"], result)
	var objective: Dictionary = result.get("objective", {})
	if objective.has("guard"):
		objective["guard"] = _spawns(objective["guard"])
	return result


## A wave without authored reinforcements gets one small group per party slot, the
## nearest free ground to its first spawn: two Skitters, a Slinger, two more. Free
## is 100 px from every pillar and 360 px from the entry.
static func _reinforcements(spawns: Array, room: Dictionary) -> Array:
	var size: Vector2 = room.get("size", DEFAULT_SIZE)
	var limit := Rect2(-size / 2.0, size).grow(-REINFORCEMENT_INSET)
	var entry := _entry_of(room)
	var anchor: Vector2 = spawns[0]["position"]
	var taken: Array[Vector2] = []
	var groups: Array = []
	for group in REINFORCEMENT_GROUPS:
		var place := anchor
		var found := false
		for radius in [120.0, 200.0, 280.0, 360.0]:
			for step in 8:
				var candidate: Vector2 = anchor + Vector2.from_angle(float(group[1]) + TAU * step / 8.0) * radius
				if _is_free(candidate, limit, entry, room.get("obstacles", []), taken):
					place = candidate
					found = true
					break
			if found:
				break
		taken.append(place)
		groups.append([{"enemy_id": group[0], "position": place, "count": group[2]}])
	return groups


static func _is_free(point: Vector2, limit: Rect2, entry: Vector2, obstacles: Array, taken: Array[Vector2]) -> bool:
	if not limit.has_point(point) or point.distance_to(entry) < REINFORCEMENT_ENTRY_CLEARANCE:
		return false
	for obstacle: Rect2 in obstacles:
		if point.distance_to(point.clamp(obstacle.position, obstacle.end)) < REINFORCEMENT_PILLAR_CLEARANCE:
			return false
	for other in taken:
		if point.distance_to(other) < 90.0:
			return false
	return true


static func _spawns(spawns: Array) -> Array:
	return spawns.map(func(spawn: Variant) -> Dictionary:
		if spawn is Dictionary:
			return spawn
		var tuple: Array = spawn
		return {
			"enemy_id": tuple[0],
			"position": tuple[1],
			"count": tuple[2] if tuple.size() > 2 else 1,
			"modifier": tuple[3] if tuple.size() > 3 else &"",
		}
	)


static func has_room(room_id: StringName) -> bool:
	return ROOMS.has(room_id)


## Every room ID: the pools in zone order, then the Trial Hall and the arena.
static func all_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for zone_id in ZoneCatalog.order():
		ids.append_array(ZoneCatalog.rooms_of(zone_id))
	ids.append(TRIAL_ROOM_ID)
	ids.append(ARENA_ROOM_ID)
	return ids


static func get_room(room_id: StringName) -> Dictionary:
	return ROOMS.get(room_id, {})


static func get_kind(room_id: StringName) -> StringName:
	return get_room(room_id).get("kind", &"")


static func get_display_name(room_id: StringName) -> String:
	return get_room(room_id).get("display_name", String(room_id))


## The zone a room belongs to; the Trial Hall and the arena belong to the run.
static func get_zone(room_id: StringName) -> StringName:
	return get_room(room_id).get("zone", &"")


static func get_size(room_id: StringName) -> Vector2:
	return get_room(room_id).get("size", DEFAULT_SIZE)


## The room's floor in world coordinates: centred on the origin.
static func get_bounds(room_id: StringName) -> Rect2:
	var size := get_size(room_id)
	return Rect2(-size / 2.0, size)


## The wall the door is on.
static func get_exit_side(room_id: StringName) -> StringName:
	return get_room(room_id).get("exit_side", SIDE_EAST)


static func get_entry(room_id: StringName) -> Vector2:
	return _entry_of(get_room(room_id))


static func _entry_of(room: Dictionary) -> Vector2:
	if room.has("entry"):
		return room["entry"]
	var size: Vector2 = room.get("size", DEFAULT_SIZE)
	var bounds := Rect2(-size / 2.0, size)
	match room.get("exit_side", SIDE_EAST):
		SIDE_NORTH:
			return Vector2(0.0, bounds.end.y - SIDE_ENTRY_MARGIN)
		SIDE_SOUTH:
			return Vector2(0.0, bounds.position.y + SIDE_ENTRY_MARGIN)
	return Vector2(bounds.position.x + ENTRY_MARGIN, 0.0)


## The only doorway: centred on the exit wall. Empty for a room with no exit.
static func get_exit(room_id: StringName) -> Rect2:
	var room := get_room(room_id)
	if room.is_empty() or room.get("kind", &"") == KIND_ARENA:
		return Rect2()
	return get_doors(room_id, 1)[0]


## `count` doorways along the exit wall, first door first: left to right on a
## north or south wall, top to bottom on the east wall.
static func get_doors(room_id: StringName, count: int) -> Array[Rect2]:
	var bounds := get_bounds(room_id)
	var side := get_exit_side(room_id)
	var length := DOOR_LENGTH if count == 1 else PAIR_DOOR_LENGTH
	var doors: Array[Rect2] = []
	for door in count:
		var along := 0.0 if count == 1 else (-PAIR_DOOR_OFFSET if door == 0 else PAIR_DOOR_OFFSET)
		match side:
			SIDE_NORTH:
				doors.append(Rect2(along - length / 2.0, bounds.position.y, length, DOOR_DEPTH))
			SIDE_SOUTH:
				doors.append(Rect2(along - length / 2.0, bounds.end.y - DOOR_DEPTH, length, DOOR_DEPTH))
			_:
				doors.append(Rect2(bounds.end.x - DOOR_DEPTH, along - length / 2.0, DOOR_DEPTH, length))
	return doors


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


## The XP the room pays in all, for a hero below the fade (see `ExperienceRules`).
static func get_xp(room_id: StringName) -> int:
	return get_room(room_id).get("xp", 0)


## Seconds a quick clear takes; the time bonus goal asks for this.
static func get_par(room_id: StringName) -> float:
	return get_room(room_id).get("par", 0.0)


static func get_objective(room_id: StringName) -> Dictionary:
	return get_room(room_id).get("objective", {"kind": &"clear"})


static func get_objective_kind(room_id: StringName) -> StringName:
	return get_objective(room_id).get("kind", &"clear")


static func get_stream(room_id: StringName) -> Dictionary:
	return get_room(room_id).get("stream", {})


static func get_hazards(room_id: StringName) -> Array:
	return get_room(room_id).get("hazards", [])


## The room's position in a run, or -1 for the open arena (see `RunPlan.position_of`).
static func get_tier(room_id: StringName) -> int:
	return -1 if room_id == ARENA_ROOM_ID else RunPlan.position_of(room_id)


## The XP an enemy gives when it is not paid from a room's budget; a linked pair
## counts both bodies.
static func natural_xp(enemy_id: StringName) -> int:
	var reward := 0
	for enemy in EnemyCatalog.instantiate_group(enemy_id):
		reward += enemy.experience_reward
		enemy.free()
	return reward


## Every enemy ID a room can field: waves, guards, the hunted elite and the stream.
static func enemy_ids(room_id: StringName) -> Array[StringName]:
	var ids: Array[StringName] = []
	for wave: Dictionary in get_waves(room_id):
		for spawn: Dictionary in wave["spawns"]:
			if not ids.has(spawn["enemy_id"]):
				ids.append(spawn["enemy_id"])
	var objective := get_objective(room_id)
	for spawn: Dictionary in objective.get("guard", []):
		if not ids.has(spawn["enemy_id"]):
			ids.append(spawn["enemy_id"])
	if objective.has("enemy_id") and not ids.has(objective["enemy_id"]):
		ids.append(objective["enemy_id"])
	for weighted: Array in get_stream(room_id).get("enemies", []):
		if not ids.has(weighted[0]):
			ids.append(weighted[0])
	return ids

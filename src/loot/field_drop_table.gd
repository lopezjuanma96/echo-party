class_name FieldDropTable
extends RefCounted
## What a kill leaves behind. Every kill draws from one stream that belongs to the
## room: seeded from the run seed and the room index, read in kill order, and at
## most one draw per `FieldDropCatalog.ORDER` entry. No other random stream is
## read, so a room's enemies, waves, Trial and loot are the same with or without
## drops.


## Keeps this stream apart from the room runner's and the loot's.
const SEED_SALT := 0x0d12f5
const MAX_ON_FLOOR := 4
const LIFETIME_SECONDS := 12.0
const BLINK_SECONDS := 3.0
const COLLECT_RADIUS := 30.0
const MAGNET_RADIUS := 90.0
const MAGNET_SPEED := 360.0


static func seed_for(run_seed: int, room_index: int) -> int:
	return ((run_seed * 2654435761) ^ ((room_index + 2) * 40503) ^ SEED_SALT) & 0x7fffffff


## One kill's roll: the ID of the drop, or empty. Always draws, whether or not the
## floor has room, so a full floor never shifts later kills.
static func roll(rng: RandomNumberGenerator) -> StringName:
	var dropped := &""
	for drop_id in FieldDropCatalog.ORDER:
		if rng.randf() < FieldDropCatalog.get_drop(drop_id).chance:
			dropped = drop_id
			break
	return dropped


## How many numbers `roll` took for this result: two at most.
static func draws_for(rolled: StringName) -> int:
	return FieldDropCatalog.ORDER.find(rolled) + 1 if not rolled.is_empty() else FieldDropCatalog.ORDER.size()

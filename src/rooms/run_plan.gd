class_name RunPlan
extends RefCounted
## The shape of a run: three zones of four rooms and a Trial, as positions 0 to 14,
## then the open arena. Every function is pure in the run seed and the position, so
## the same seed offers the same doors however the player got there. The only state
## a caller may add is `unavailable`, reward types that would pay nothing now.
##
## An exit has two doors, each a room from the next position's pool with a reward
## type of its own. It has one door when the next room is a Trial, when the room is
## the run's first, and after a Trial; the last Trial's exit has two special doors
## (see `HOME_ID`).

const REWARD_CHARM := &"charm"
const REWARD_CONSUMABLE := &"consumable"
const REWARD_EQUIPMENT := &"equipment"
const REWARD_HEALING := &"healing"
const REWARD_ECHO_XP := &"echo_xp"
const REWARD_NONE := &""
const REWARD_TYPES: Array[StringName] = [
	REWARD_CHARM, REWARD_CONSUMABLE, REWARD_EQUIPMENT, REWARD_HEALING, REWARD_ECHO_XP,
]
## The door out of the last Trial that ends the run in victory.
const HOME_ID := &"go_home"
const SEED_SALT := 0x51ab3d
const REWARD_SALT := 0x2c9e17


static func zone_count() -> int:
	return ZoneCatalog.order().size()


## Rooms in a run before the open arena.
static func total() -> int:
	return zone_count() * ZoneCatalog.ROOMS_PER_ZONE


## The zone of a position; the open arena belongs to the last one.
static func zone_at(position: int) -> StringName:
	var zones := ZoneCatalog.order()
	return zones[clampi(position / ZoneCatalog.ROOMS_PER_ZONE, 0, zones.size() - 1)]


static func zone_index_at(position: int) -> int:
	return clampi(position / ZoneCatalog.ROOMS_PER_ZONE, 0, zone_count() - 1)


## 0 to 3 for a room slot, 4 for the zone's Trial.
static func slot_at(position: int) -> int:
	return position % ZoneCatalog.ROOMS_PER_ZONE


static func is_trial(position: int) -> bool:
	return position >= 0 and position < total() and slot_at(position) == ZoneCatalog.SLOT_COUNT


static func is_last_trial(position: int) -> bool:
	return position == total() - 1


## The position a room fills in a run, or -1 (the open arena has `total()`).
## A room in several pools or the Trial Hall answers for the first zone.
static func position_of(room_id: StringName) -> int:
	if room_id == RoomCatalog.ARENA_ROOM_ID:
		return total()
	if room_id == RoomCatalog.TRIAL_ROOM_ID:
		return ZoneCatalog.SLOT_COUNT
	for zone_index in zone_count():
		var zone_id := ZoneCatalog.order()[zone_index]
		for slot in ZoneCatalog.SLOT_COUNT:
			if ZoneCatalog.get_slot(zone_id, slot).has(room_id):
				return zone_index * ZoneCatalog.ROOMS_PER_ZONE + slot
	return -1


## How many doors the exit of the room at `position` shows.
static func door_count(position: int) -> int:
	if position < 0 or position >= total() or position == 0:
		return 1
	if is_last_trial(position):
		return 2
	if is_trial(position) or is_trial(position + 1):
		return 1
	return mini(2, ZoneCatalog.get_slot(zone_at(position + 1), slot_at(position + 1)).size())


## The doors offered at an exit: [{"room", "reward"}], first door first. The exit of
## the last Trial offers HOME_ID and the open arena.
static func exit_options(run_seed: int, position: int, unavailable: Array[StringName] = []) -> Array[Dictionary]:
	if is_last_trial(position):
		return [
			{"room": HOME_ID, "reward": REWARD_NONE},
			{"room": RoomCatalog.ARENA_ROOM_ID, "reward": REWARD_NONE},
		]
	return options(run_seed, position + 1, unavailable).slice(0, door_count(position))


## The rooms that may stand at `position`, in door order, up to two. A room carries
## the reward the door promised.
static func options(run_seed: int, position: int, unavailable: Array[StringName] = []) -> Array[Dictionary]:
	if position >= total():
		return [{"room": RoomCatalog.ARENA_ROOM_ID, "reward": REWARD_NONE}]
	if is_trial(position):
		return [{"room": RoomCatalog.TRIAL_ROOM_ID, "reward": REWARD_NONE}]
	var pool := ZoneCatalog.get_slot(zone_at(position), slot_at(position))
	var picks: Array[StringName] = []
	var random := RandomNumberGenerator.new()
	random.seed = _seed_for(run_seed, position, SEED_SALT)
	while picks.size() < mini(2, pool.size()):
		var candidate := pool[random.randi_range(0, pool.size() - 1)]
		if not picks.has(candidate):
			picks.append(candidate)
	var rewards := reward_order(run_seed, position, unavailable)
	var result: Array[Dictionary] = []
	for door in picks.size():
		# The first room of a run keeps today's charm pair.
		var reward := REWARD_CHARM if position == 0 else rewards[door]
		result.append({"room": picks[door], "reward": reward})
	return result


## The reward types in the order the doors at `position` draw them.
static func reward_order(run_seed: int, position: int, unavailable: Array[StringName] = []) -> Array[StringName]:
	var random := RandomNumberGenerator.new()
	random.seed = _seed_for(run_seed, position, REWARD_SALT)
	var pool: Array[StringName] = []
	for reward in REWARD_TYPES:
		if not unavailable.has(reward):
			pool.append(reward)
	var ordered: Array[StringName] = []
	while not pool.is_empty():
		ordered.append(pool.pop_at(random.randi_range(0, pool.size() - 1)))
	return ordered


static func first_room(run_seed: int) -> StringName:
	return options(run_seed, 0)[0]["room"]


static func _seed_for(run_seed: int, position: int, salt: int) -> int:
	return ((run_seed * 2654435761) ^ ((position + 3) * 40503) ^ salt) & 0x7fffffff


static func reward_label(reward: StringName) -> String:
	match reward:
		REWARD_CHARM:
			return "Charm"
		REWARD_CONSUMABLE:
			return "Consumable"
		REWARD_EQUIPMENT:
			return "Equipment"
		REWARD_HEALING:
			return "Healing"
		REWARD_ECHO_XP:
			return "Echo XP"
	return ""

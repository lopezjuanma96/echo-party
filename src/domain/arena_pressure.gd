class_name ArenaPressure
extends RefCounted
## The open arena never runs out of enemies, so it has to run out of room. After
## the Trial the crowd grows with time spent there, until a party that has hit the
## level cap can no longer hold it. Pure: callers pass base population and time.

## Seconds of open-arena time (paused time excluded) per extra enemy.
const RAMP_SECONDS := 30.0
## The most enemies the ramp ever asks for in total.
const MAX_POPULATION := 16
## Once the crowd is full, enemies hit harder and last longer: this much more per ramp.
const HEALTH_PER_RAMP := 0.12
const DAMAGE_PER_RAMP := 0.10


## How many enemies beyond `base_population` the arena adds after `arena_seconds`.
static func extra_enemies(base_population: int, arena_seconds: float) -> int:
	if base_population <= 0 or arena_seconds <= 0.0:
		return 0
	var wanted := int(arena_seconds / RAMP_SECONDS)
	return clampi(wanted, 0, maxi(MAX_POPULATION - base_population, 0))


## {health, damage} multipliers on top of the zone's, 1.0 until the crowd is full.
static func toughness(base_population: int, arena_seconds: float) -> Dictionary:
	var ramps := maxi(int(arena_seconds / RAMP_SECONDS) - maxi(MAX_POPULATION - base_population, 0), 0)
	if base_population <= 0:
		ramps = 0
	return {"health": 1.0 + HEALTH_PER_RAMP * ramps, "damage": 1.0 + DAMAGE_PER_RAMP * ramps}

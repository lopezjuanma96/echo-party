class_name ArenaPressure
extends RefCounted
## The open arena never runs out of enemies, so it has to run out of room. After
## the Trial the crowd grows with time spent there, until a party that has hit the
## level cap can no longer hold it. Pure: callers pass base population and time.

## Seconds of open-arena time (paused time excluded) per extra enemy.
const RAMP_SECONDS := 30.0
## The most enemies the ramp ever asks for in total.
const MAX_POPULATION := 16


## How many enemies beyond `base_population` the arena adds after `arena_seconds`.
static func extra_enemies(base_population: int, arena_seconds: float) -> int:
	if base_population <= 0 or arena_seconds <= 0.0:
		return 0
	var wanted := int(arena_seconds / RAMP_SECONDS)
	return clampi(wanted, 0, maxi(MAX_POPULATION - base_population, 0))

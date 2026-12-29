class_name ZoneScaling
extends RefCounted
## How much harder the current zone is. `health` multiplies every enemy as it
## enters the tree; `damage` multiplies what the party takes from any source (the
## hero's `take_damage` reads it), so it covers enemies whose damage is a constant.
## Both are 1.0 in the first zone and outside a run.

const META_KEY := &"zone_scaled"

static var health := 1.0
static var damage := 1.0
static var _base_health := 1.0
static var _base_damage := 1.0


## A zone's Trial takes this share of the zone's extra health and damage: the
## Trials are tuned on their own and only lean on the zone.
const TRIAL_SHARE := 0.6


static func set_zone(zone_id: StringName, trial := false) -> void:
	var share := TRIAL_SHARE if trial else 1.0
	health = 1.0 + (ZoneCatalog.get_enemy_health(zone_id) - 1.0) * share
	damage = 1.0 + (ZoneCatalog.get_enemy_damage(zone_id) - 1.0) * share
	_base_health = health
	_base_damage = damage


## The open arena leans further on enemies that spawn from now on, and on every hit.
static func press(extra: Dictionary) -> void:
	health = _base_health * float(extra["health"])
	damage = _base_damage * float(extra["damage"])


static func reset() -> void:
	health = 1.0
	damage = 1.0
	_base_health = 1.0
	_base_damage = 1.0


## Once per enemy, before it is ready, so `health` starts full.
static func apply(enemy: EnemyActor) -> void:
	if enemy.has_meta(META_KEY):
		return
	enemy.set_meta(META_KEY, true)
	# A shard or a revived wisp copies a parent that is already scaled.
	if not enemy.health_fixed_by_parent:
		enemy.max_health *= health

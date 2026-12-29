class_name WeaponState
extends RefCounted
## What one hero's weapons are doing right now: the shield stance, the ward, a
## windup. Rules only; WeaponAura draws them. The owner calls `tick` once per
## physics step before it acts, so the stance a step starts with is the one held
## during the step before.

## Walking speed kept while a swing winds up.
const WINDUP_MOVE_SCALE := 0.5

var blocking := false
var block_weapon: WeaponDefinition
var ward_hits_left := 0
var ward_time_left := 0.0
var windup_left := 0.0
var windup_weapon: WeaponDefinition
## For the AI: how long the guard has been held without a break, and the rest it
## takes afterwards.
var blocking_for := 0.0
var block_rest_left := 0.0
var _block_refresh := false
var _aura: WeaponAura


func reset() -> void:
	blocking = false
	_block_refresh = false
	block_weapon = null
	ward_hits_left = 0
	ward_time_left = 0.0
	windup_left = 0.0
	windup_weapon = null
	blocking_for = 0.0
	block_rest_left = 0.0


func tick(actor: HeroActor, delta: float) -> void:
	blocking = _block_refresh and not actor.is_defeated
	_block_refresh = false
	blocking_for = blocking_for + delta if blocking else 0.0
	block_rest_left = maxf(block_rest_left - delta, 0.0)
	if ward_time_left > 0.0:
		ward_time_left = maxf(ward_time_left - delta, 0.0)
		if ward_time_left <= 0.0:
			ward_hits_left = 0
	if windup_left > 0.0:
		windup_left = maxf(windup_left - delta, 0.0)
		if actor.is_defeated:
			windup_left = 0.0
		elif windup_left <= 0.0:
			actor.swing_melee(windup_weapon)
	if _aura == null and (blocking or ward_hits_left > 0 or windup_left > 0.0):
		_aura = WeaponAura.attach(actor, self)


## The guard is up this step and stays up through the next one. Calling it every
## step is what holding the button does.
func hold_block(weapon: WeaponDefinition) -> void:
	blocking = true
	_block_refresh = true
	block_weapon = weapon


func begin_windup(weapon: WeaponDefinition) -> void:
	windup_weapon = weapon
	windup_left = weapon.windup


func raise_ward(weapon: WeaponDefinition) -> void:
	ward_hits_left = weapon.ward_hits
	ward_time_left = weapon.ward_duration


## Walking speed kept: the shield slows its holder, a windup slows whoever swings.
func movement_scale() -> float:
	var scale := 1.0
	if blocking and block_weapon != null:
		scale *= block_weapon.block_move_scale
	if windup_left > 0.0:
		scale *= WINDUP_MOVE_SCALE
	return scale


## Share of a hit that still lands: a raised shield ignores most of what comes from
## the front. A hit from nowhere in particular counts as from the front.
func block_factor(actor: HeroActor, from: Vector2) -> float:
	if not blocking or block_weapon == null:
		return 1.0
	if is_finite(from.x) and is_finite(from.y):
		var toward := from - actor.global_position
		var half_arc := deg_to_rad(block_weapon.block_arc_degrees * 0.5)
		if not toward.is_zero_approx() and absf(actor.aim_direction.angle_to(toward)) > half_arc:
			return 1.0
	return 1.0 - block_weapon.block_reduction


## Spends one ward hit on a blow; true when the ward took it whole.
func soak() -> bool:
	if ward_hits_left <= 0:
		return false
	ward_hits_left -= 1
	if ward_hits_left <= 0:
		ward_time_left = 0.0
	return true

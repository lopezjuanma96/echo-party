class_name HeroStats
extends RefCounted
## What a build's attributes are worth in a fight, derived from its ordered choices
## alone. Every weapon and spell names the attribute it scales with, and this answers
## for that name. All attribute numbers live here.

## The stable attribute IDs, as saved and as named by weapons and spells.
const MIGHT := &"might"
const VITALITY := &"vitality"
const INTELLECT := &"intellect"
const QUICKNESS := &"quickness"
## The Knife's: whichever of Might and Intellect is worth more.
const HIGHER := &"higher"
## Nothing raises it.
const NONE := &""

const BASE_MAX_HEALTH := 100
const BASE_ATTACK_DAMAGE := 25
## Weapon and strike damage per point of Might.
const MIGHT_ATTACK_BONUS := 4
## Magic damage per point of Intellect.
const INTELLECT_ATTACK_BONUS := 4
const VITALITY_HEALTH_BONUS := 20
## Attacks and spells come round this much more often per point of Quickness.
const QUICKNESS_HASTE := 0.1
## Intellect raises what spells heal, bless or hold; Vitality how long Guard and
## Challenge last. Both factors start here and climb per point, so 4 points give 1.
const EFFECT_FACTOR_BASE := 0.8
const EFFECT_FACTOR_STEP := 0.05

var max_health := float(BASE_MAX_HEALTH)
var might_power := float(BASE_ATTACK_DAMAGE)
var magic_power := float(BASE_ATTACK_DAMAGE)
var intellect_factor := EFFECT_FACTOR_BASE
var vitality_factor := EFFECT_FACTOR_BASE
## The share by which attacks and spells are faster.
var haste := 0.0


## A new `HeroStats` is a build with no points, the same as `from_points(0, 0)`.
static func from_points(might: int, vitality: int, intellect := 0, quickness := 0) -> HeroStats:
	var stats := HeroStats.new()
	stats.max_health = BASE_MAX_HEALTH + vitality * VITALITY_HEALTH_BONUS
	stats.might_power = BASE_ATTACK_DAMAGE + might * MIGHT_ATTACK_BONUS
	stats.magic_power = BASE_ATTACK_DAMAGE + intellect * INTELLECT_ATTACK_BONUS
	stats.intellect_factor = factor_for(intellect)
	stats.vitality_factor = factor_for(vitality)
	stats.haste = quickness * QUICKNESS_HASTE
	return stats


static func factor_for(points: int) -> float:
	return EFFECT_FACTOR_BASE + points * EFFECT_FACTOR_STEP


## The damage a weapon or spell of this attribute multiplies.
func get_power(scaling: StringName) -> float:
	match scaling:
		MIGHT:
			return might_power
		INTELLECT:
			return magic_power
		HIGHER:
			return maxf(might_power, magic_power)
	return 0.0


## What an amount or a duration of this attribute is multiplied by.
func get_effect_factor(scaling: StringName) -> float:
	match scaling:
		INTELLECT:
			return intellect_factor
		VITALITY:
			return vitality_factor
	return 1.0


## What every attack and spell cooldown is multiplied by.
func get_cooldown_scale() -> float:
	return 1.0 / (1.0 + haste)

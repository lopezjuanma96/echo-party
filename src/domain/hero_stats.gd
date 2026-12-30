class_name HeroStats
extends RefCounted
## What a build's attributes are worth in a fight, derived from its ordered choices
## alone. Every weapon and spell names the attribute it scales with, and this answers
## for that name. All attribute numbers live here.

## The names a weapon or spell can scale with. The first four are also the stable
## attribute IDs in saves.
const MIGHT := &"might"
const VITALITY := &"vitality"
## The Knife's: whichever of Might and Intellect is worth more.
const HIGHER := &"higher"
const INTELLECT := &"intellect"
## Nothing raises it.
const NONE := &""

const BASE_MAX_HEALTH := 100
const BASE_ATTACK_DAMAGE := 25
const MIGHT_ATTACK_BONUS := 5
const VITALITY_HEALTH_BONUS := 20

var max_health := float(BASE_MAX_HEALTH)
var might_power := float(BASE_ATTACK_DAMAGE)
var magic_power := float(BASE_ATTACK_DAMAGE)


static func from_points(might: int, vitality: int) -> HeroStats:
	var stats := HeroStats.new()
	stats.max_health = BASE_MAX_HEALTH + vitality * VITALITY_HEALTH_BONUS
	stats.might_power = BASE_ATTACK_DAMAGE + might * MIGHT_ATTACK_BONUS
	stats.magic_power = stats.might_power
	return stats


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
func get_effect_factor(_scaling: StringName) -> float:
	return 1.0

class_name SpellDefinition
extends Resource
## One spell as data. Targeting modes and effects are stable StringNames; every
## number here is provisional and tuned in the .tres, never in code. There is no
## mana: the cooldown is the only cost.

const TARGET_SELF := &"self"
const TARGET_AROUND_SELF := &"around_self"
const TARGET_FRIEND := &"friend"
const TARGET_ENEMY := &"enemy"
const TARGET_GROUND := &"ground"
const TARGETING_MODES: Array[StringName] = [
	TARGET_SELF, TARGET_AROUND_SELF, TARGET_FRIEND, TARGET_ENEMY, TARGET_GROUND,
]

const EFFECT_HEAL := &"heal"
const EFFECT_HEAL_ZONE := &"heal_zone"
const EFFECT_GUARD := &"guard"
const EFFECT_BASH := &"bash"
const EFFECT_FREEZE := &"freeze"
const EFFECT_METEOR := &"meteor"
const EFFECT_CHALLENGE := &"challenge"
const EFFECT_BELL_BREAKER := &"bell_breaker"
const EFFECT_EMBER_WALL := &"ember_wall"
const EFFECT_CHAIN_SPARK := &"chain_spark"
const EFFECT_BLESSING := &"blessing"
const EFFECT_STILL_AIR := &"still_air"

@export var id: StringName
@export var display_name: String
@export var cooldown := 6.0
@export var targeting: StringName = TARGET_FRIEND
## How far from the caster the target or point may be. 0 for self and around_self.
@export var cast_range := 0.0
## The area the spell covers: the circle around the caster or the chosen point.
@export var radius := 0.0
## A stable ID the HUD resolves to an emblem (CourtIcon.present).
@export var icon: StringName
@export var color := Color("5bd98a")
@export var effect: StringName
## Healing: Mend's amount, or Sanctuary's amount per second. Blessing: the share of
## attack damage it adds (0.25 is a quarter more).
@export var amount := 0.0
## Share of `amount` a caster heals when it targets itself.
@export var self_amount_fraction := 1.0
## How long a lasting spell stays: Sanctuary's circle, Guard's cover, a freeze.
@export var duration := 0.0
## Damage as a multiple of the caster's power in `scaling`.
@export var damage_multiplier := 0.0
## The attribute the spell scales with (a `HeroStats` name): its power for a spell that
## deals damage, and otherwise its effect factor on `factor_property`.
@export var scaling: StringName
## `amount` or `duration`, whichever the attribute raises; empty for a damage spell.
@export var factor_property: StringName
## Share of damage a protected friendly ignores.
@export var reduction := 0.0
@export var knockback := 0.0
@export var interrupts := false
## Seconds between the cast and the effect landing, shown as a ground telegraph.
@export var telegraph := 0.0
## Chain Spark: how many more enemies it leaps to after the first, how far one leap
## reaches, and the share of damage a leap keeps from the one before.
@export var jumps := 0
@export var jump_range := 0.0
@export var jump_falloff := 0.75
## Ember Wall: seconds between the burns of its lasting area.
@export var tick_interval := 0.0
## Blessing: the share of move speed it adds beside its damage.
@export var speed_bonus := 0.0


## Whether the player picks the spot or target, so holding the key shows an aim.
func is_aimed() -> bool:
	return targeting in [TARGET_FRIEND, TARGET_ENEMY, TARGET_GROUND]

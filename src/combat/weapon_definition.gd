class_name WeaponDefinition
extends Resource
## One weapon as data. `attack_kind` names what the button does; the fields after the
## shared ones belong to one kind and stay zero for the others.
##
## MELEE and PROJECTILE are plain hits. BLOCK is a shield: the press shoves with the
## melee fields, holding raises the guard. WHIRL swings a full circle after its
## windup, WARD raises a personal barrier, TOLL rings out around the user and CLOUD
## sets smoke where the user aims.


enum AttackKind { MELEE, PROJECTILE, BLOCK, WHIRL, WARD, TOLL, CLOUD }

@export var id: StringName
@export var display_name: String
@export var attack_kind: AttackKind = AttackKind.MELEE
@export var cooldown := 0.4
## Reach of a hit, flight distance of a projectile, radius of a whirl or a toll,
## throw distance of a cloud.
@export var attack_range := 80.0
@export var arc_degrees := 30.0
@export var projectile_speed := 560.0
@export var projectile_color := Color("78e6a3")
@export var damage_multiplier := 1.0
## The attribute whose power the damage multiplies (a `HeroStats` name), empty for a
## weapon that deals none.
@export var scaling: StringName
@export var interrupts := false
@export var splash_radius := 0.0
@export var splash_fraction := 0.6
## Seconds between the press and the swing; the user walks slower meanwhile.
@export var windup := 0.0
## Distance enemies are pushed away from the user by a hit.
@export var knockback := 0.0
## A projectile that goes on after a hit and hurts every enemy it passes once.
@export var pierces := false
## BLOCK: the share of a hit from the front that is ignored, the width of the front,
## and the share of walking speed kept while the guard is up.
@export var block_reduction := 0.0
@export var block_arc_degrees := 140.0
@export var block_move_scale := 1.0
## WARD: whole hits the barrier soaks and how long it stays up.
@export var ward_hits := 0
@export var ward_duration := 0.0
## TOLL: health given to each friend inside the ring.
@export var heal_amount := 0.0
## The attribute that raises `heal_amount`, or empty.
@export var heal_scaling: StringName
## CLOUD: size and length of the smoke, and the share of damage enemies inside lose.
@export var cloud_radius := 0.0
@export var cloud_duration := 0.0
@export var cloud_weaken := 0.0
## One line for the sheet: what the button does.
@export var summary := ""


## Whether an echo may pick this weapon by distance, as against one it uses by rule
## (block, ward, toll, smoke).
func is_attack() -> bool:
	return attack_kind in [AttackKind.MELEE, AttackKind.PROJECTILE, AttackKind.WHIRL]

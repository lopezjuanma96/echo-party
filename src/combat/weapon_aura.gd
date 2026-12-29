class_name WeaponAura
extends Node2D
## Draws a hero's weapon state on the hero: the raised shield as an arc in front,
## the ward as a ring with one pip per hit left, a windup as a ring closing in on
## the swing's reach. Presentation only.

const CourtEffects := preload("res://src/combat/court_effects.gd")
const IVORY := Color("fff4d6")
const WARD_COLOR := Color("5bd98a")

var _state: WeaponState
var _actor: HeroActor


static func attach(actor: HeroActor, state: WeaponState) -> WeaponAura:
	var aura := WeaponAura.new()
	aura._state = state
	aura._actor = actor
	aura.z_index = 2
	actor.add_child(aura)
	return aura


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if _state == null or not is_instance_valid(_actor):
		return
	if _state.blocking and _state.block_weapon != null:
		var half := deg_to_rad(_state.block_weapon.block_arc_degrees * 0.5)
		var centre := _actor.aim_direction.angle()
		CourtEffects.shield(self, centre, half)
	if _state.ward_hits_left > 0:
		CourtEffects.ward(self, _state.ward_hits_left, _state.ward_time_left)
	if _state.windup_left > 0.0 and _state.windup_weapon != null:
		var weapon := _state.windup_weapon
		var progress := 1.0 - _state.windup_left / maxf(weapon.windup, 0.001)
		PixelFX.ring(self, weapon.attack_range * (1.0 - 0.6 * progress), 2.0, Color(IVORY, 0.35 + 0.5 * progress))

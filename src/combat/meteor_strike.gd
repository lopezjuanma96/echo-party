class_name MeteorStrike
extends Node2D
## Meteor between the cast and the hit: a ground telegraph, then one blow on every
## enemy still inside the circle. Damage never touches friendlies and goes through
## `take_damage`, so kills credit normally and spawn grace still protects.

var radius := 110.0
var damage := 0.0
var telegraph := 0.9
var time_left := 0.9
var caster: HeroActor
var _visual: SpellVisual


func configure(spell: SpellDefinition, new_damage: float, new_caster: HeroActor = null) -> void:
	radius = spell.radius
	damage = new_damage
	caster = new_caster
	telegraph = maxf(spell.telegraph, 0.001)
	time_left = telegraph
	_visual = SpellVisual.spawn(get_parent(), spell.id, global_position, radius, telegraph)


func _physics_process(delta: float) -> void:
	time_left = maxf(time_left - delta, 0.0)
	if is_instance_valid(_visual):
		_visual.set_progress(1.0 - time_left / telegraph)
	if time_left > 0.0:
		return
	for enemy in SpellCasting.enemies_within(global_position, radius, self):
		enemy.take_damage(SkillEffects.damage_against(caster, enemy, damage), false)
	set_physics_process(false)
	queue_free()

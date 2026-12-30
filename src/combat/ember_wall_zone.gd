class_name EmberWallZone
extends Node2D
## Ember Wall's lasting burn: every enemy inside takes a small hit each interval for
## as long as it lasts. Friendlies are never touched. Rules only; SpellVisual draws it.

var radius := 90.0
var damage := 0.0
var interval := 0.5
var time_left := 5.0
var caster: HeroActor
var _since_burn := 0.0


func configure(new_caster: HeroActor, spell: SpellDefinition) -> void:
	caster = new_caster
	radius = spell.radius
	interval = maxf(spell.tick_interval, 0.05)
	time_left = spell.duration
	damage = new_caster.get_power(spell.scaling) * spell.damage_multiplier


func _physics_process(delta: float) -> void:
	_since_burn += minf(delta, time_left)
	time_left -= delta
	while _since_burn >= interval - 0.0001:
		_since_burn -= interval
		for enemy in SpellCasting.enemies_within(global_position, radius, self):
			enemy.take_damage(SkillEffects.damage_against(caster, enemy, damage), false)
	if time_left <= 0.0:
		queue_free()

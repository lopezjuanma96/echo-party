class_name SanctuaryZone
extends Node2D
## Sanctuary's lasting circle: heals every living friendly inside it each physics
## step, for as long as it lasts. Rules only; SpellVisual draws it.

var radius := 100.0
var heal_per_second := 8.0
var time_left := 5.0
var caster: HeroActor


func configure(new_caster: HeroActor, spell: SpellDefinition) -> void:
	caster = new_caster
	radius = spell.radius
	heal_per_second = spell.amount
	time_left = spell.duration


func _physics_process(delta: float) -> void:
	var step := minf(delta, time_left)
	time_left -= delta
	for node in get_tree().get_nodes_in_group(&"friendly_actors"):
		var actor := node as HeroActor
		if (
			actor == null
			or actor.is_queued_for_deletion()
			or actor.is_defeated
			or global_position.distance_to(actor.global_position) > radius
		):
			continue
		var applied := actor.heal(heal_per_second * step)
		# The report shows the party's total. A fallen caster is freed, so the friend
		# standing in the circle carries the amount from then on.
		var credited := caster if is_instance_valid(caster) else actor
		credited.total_healing_done += applied
	if time_left <= 0.0:
		queue_free()

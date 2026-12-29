class_name StillAirZone
extends Node2D
## Still Air's circle: an enemy shot that enters it is stopped. A shot already inside
## when it appears, such as one fired by a Slinger standing in the circle, flies on,
## so the circle belongs between the shooter and the party. Rules only.

var radius := 110.0
var time_left := 4.0
var stopped := 0
## Shots seen last step: instance ID to whether it was inside.
var _seen: Dictionary = {}


func configure(spell: SpellDefinition) -> void:
	radius = spell.radius
	time_left = spell.duration


func _physics_process(delta: float) -> void:
	time_left -= delta
	var now: Dictionary = {}
	for node in get_tree().get_nodes_in_group(EnemyShot.SHOT_GROUP):
		var shot := node as Node2D
		if shot == null or shot.is_queued_for_deletion():
			continue
		var id := shot.get_instance_id()
		var inside := global_position.distance_to(shot.global_position) <= radius
		if inside and _seen.has(id) and not bool(_seen[id]):
			stopped += 1
			SpellVisual.spawn(get_parent(), &"still_air_stop", shot.global_position, 18.0, 0.3)
			shot.queue_free()
			continue
		now[id] = inside
	_seen = now
	if time_left <= 0.0:
		queue_free()

class_name EnemyCatalog
extends RefCounted


const SCENES := {
	&"drifter": preload("res://src/enemy/enemy.tscn"),
	&"skitter": preload("res://src/enemy/skitter.tscn"),
	&"brute": preload("res://src/enemy/brute.tscn"),
	&"hexcaller": preload("res://src/enemy/hexcaller.tscn"),
	&"slinger": preload("res://src/enemy/slinger.tscn"),
	&"shieldbearer": preload("res://src/enemy/shieldbearer.tscn"),
	&"cinderling": preload("res://src/enemy/cinderling.tscn"),
	&"bellringer": preload("res://src/enemy/bellringer.tscn"),
	&"chanter": preload("res://src/enemy/chanter.tscn"),
	&"burrower": preload("res://src/enemy/burrower.tscn"),
	&"twin_wisp": preload("res://src/enemy/twin_wisp.tscn"),
}


static func get_scene(enemy_id: StringName) -> PackedScene:
	return SCENES.get(enemy_id) as PackedScene


static func instantiate(enemy_id: StringName) -> EnemyActor:
	var scene := get_scene(enemy_id)
	if scene == null:
		return null
	return scene.instantiate() as EnemyActor


## Everything one spawn of this ID brings: the enemy and, for a linked pair, its
## partner (unplaced; the caller puts it at `PARTNER_OFFSET` from the first).
static func instantiate_group(enemy_id: StringName) -> Array[EnemyActor]:
	var group: Array[EnemyActor] = []
	var first := instantiate(enemy_id)
	if first == null:
		return group
	group.append(first)
	if first.has_method(&"make_partner"):
		var partner := first.call(&"make_partner") as EnemyActor
		if partner != null:
			group.append(partner)
	return group

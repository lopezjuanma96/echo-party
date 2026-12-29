class_name SmokeCloud
extends Node2D
## The Censer's smoke: for as long as it lasts, every enemy standing in it deals
## less damage. Rules only; SpellVisual draws it. Nothing is random.

const SMOKE_GROUP := &"smoke_clouds"

var radius := 90.0
var weaken := 0.35
var time_left := 5.0


## The share of damage an enemy at `point` still deals: the strongest cloud over it.
static func damage_scale_at(point: Vector2) -> float:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return 1.0
	var scale := 1.0
	for node in tree.get_nodes_in_group(SMOKE_GROUP):
		var cloud := node as SmokeCloud
		if cloud != null and not cloud.is_queued_for_deletion() and cloud.covers(point):
			scale = minf(scale, 1.0 - cloud.weaken)
	return scale


static func spawn(actor: HeroActor, weapon: WeaponDefinition, point: Vector2) -> SmokeCloud:
	var cloud := SmokeCloud.new()
	cloud.radius = weapon.cloud_radius
	cloud.weaken = weapon.cloud_weaken
	cloud.time_left = weapon.cloud_duration
	var parent := actor.get_tree().current_scene
	parent.add_child(cloud)
	cloud.add_to_group(SMOKE_GROUP)
	cloud.add_to_group(HeroActor.TRANSIENT_COMBAT_GROUP)
	cloud.global_position = point
	SpellVisual.spawn(parent, &"censer_smoke", point, cloud.radius, cloud.time_left, cloud)
	return cloud


func covers(point: Vector2) -> bool:
	return global_position.distance_to(point) <= radius


func _physics_process(delta: float) -> void:
	time_left -= delta
	if time_left <= 0.0:
		queue_free()

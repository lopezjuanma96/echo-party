class_name EnemyShot
extends Area2D
## Slinger dart. Unlike Bolt it only hurts friendlies, so enemy fire cannot
## touch other enemies.


signal hit_friendly(target: Node, applied: float)

@export var move_speed := 420.0
@export var max_distance := 640.0
@export var damage := 14.0

## Radius of the dart's collision circle (enemy_shot.tscn).
const HIT_RADIUS := 6.0
const SHOT_GROUP := &"enemy_shots"

var travel_direction := Vector2.RIGHT
var distance_traveled := 0.0
## Bodies reached since the last step; `ShotContact` picks the one that is hit.
var _touched: Array[Node2D] = []
## Where the dart was fired from, for the smoke it left.
var origin := Vector2.ZERO


func _ready() -> void:
	add_to_group(SHOT_GROUP)
	CombatSprite.attach($Body, "dart")
	body_entered.connect(_touch)


func _physics_process(delta: float) -> void:
	while not _touched.is_empty():
		var struck := ShotContact.first(_touched, travel_direction)
		if struck == null:
			_touched.clear()
			break
		_touched.erase(struck)
		_on_body_entered(struck)
		if is_queued_for_deletion():
			return
	var movement := travel_direction * move_speed * delta
	position += movement
	distance_traveled += movement.length()
	if distance_traveled >= max_distance:
		queue_free()


## The rest of this dart's flight as a line threat, for echo tactics.
func get_threat() -> Dictionary:
	if is_queued_for_deletion():
		return {}
	return {
		"kind": &"line",
		"id": get_instance_id(),
		"origin": global_position,
		"direction": travel_direction,
		"length": maxf(max_distance - distance_traveled, 0.0),
		"speed": move_speed,
		"delay": 0.0,
		"radius": HIT_RADIUS,
		"damage": damage,
	}


func launch(
	spawn_position: Vector2,
	direction: Vector2,
	attack_damage: float,
	travel_speed: float,
	travel_distance: float
) -> void:
	global_position = spawn_position
	origin = spawn_position
	travel_direction = direction.normalized()
	rotation = travel_direction.angle()
	damage = attack_damage
	move_speed = travel_speed
	max_distance = travel_distance


func _touch(other: Node2D) -> void:
	_touched.append(other)


func _on_body_entered(other: Node2D) -> void:
	if is_queued_for_deletion():
		return
	if other.has_method(&"take_damage"):
		if bool(other.get("is_defeated")):
			return
		var health_before := float(other.get("health"))
		other.take_damage(damage * SmokeCloud.damage_scale_at(origin), global_position)
		hit_friendly.emit(other, health_before - float(other.get("health")))
	queue_free()

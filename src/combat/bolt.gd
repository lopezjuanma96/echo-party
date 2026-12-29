extends Area2D


@export var move_speed := 560.0
@export var max_distance := 650.0
@export var damage := 25.0

var travel_direction := Vector2.RIGHT
var distance_traveled := 0.0
## Bodies reached since the last step; `ShotContact` picks the one that is hit.
var _touched: Array[Node2D] = []
var interrupts := false
var splash_radius := 0.0
var splash_fraction := 0.6
## The hero who fired, for on-hit charms; may be gone by the time it lands.
var attacker: HeroActor
## Goes on after a hit, once per enemy, instead of stopping at the first.
var pierces := false
var _pierced: Array[Node2D] = []

@onready var body: Polygon2D = $Body


func _ready() -> void:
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


func launch(
	spawn_position: Vector2,
	direction: Vector2,
	attack_damage: float,
	travel_speed: float,
	travel_distance: float,
	color: Color,
	attack_interrupts: bool = false,
	area_radius: float = 0.0,
	area_fraction: float = 0.6,
	weapon_id: StringName = &"wand",
	firing_hero: HeroActor = null,
	piercing: bool = false
) -> void:
	attacker = firing_hero
	pierces = piercing
	global_position = spawn_position
	travel_direction = direction.normalized()
	rotation = travel_direction.angle()
	damage = attack_damage
	move_speed = travel_speed
	max_distance = travel_distance
	body.color = color
	match weapon_id:
		&"staff":
			body.polygon = PackedVector2Array([Vector2(-10, 0), Vector2(0, -10), Vector2(10, 0), Vector2(0, 10)])
			CombatSprite.attach(body, "staff_bolt")
		&"sling":
			body.scale = Vector2(0.65, 0.65)
			CombatSprite.attach(body, "sling_stone")
		&"storm_bolt":
			body.polygon = PackedVector2Array([Vector2(-16, -4), Vector2(16, 0), Vector2(-16, 4)])
			CombatSprite.attach(body, "storm_bolt")
		&"orb":
			body.polygon = PackedVector2Array([
				Vector2(-14, -6), Vector2(-6, -14), Vector2(6, -14), Vector2(14, -6),
				Vector2(14, 6), Vector2(6, 14), Vector2(-6, 14), Vector2(-14, 6),
			])
			(get_node("CollisionShape2D") as CollisionShape2D).scale = Vector2(1.5, 1.5)
			CombatSprite.attach(body, "orb")
		_:
			CombatSprite.attach(body, "bolt")
	interrupts = attack_interrupts
	splash_radius = area_radius
	splash_fraction = area_fraction


func _touch(other: Node2D) -> void:
	_touched.append(other)


func _on_body_entered(other: Node2D) -> void:
	if is_queued_for_deletion():
		return
	if pierces and other.is_in_group(&"enemies"):
		if _pierced.has(other):
			return
		_pierced.append(other)
	if other.has_method(&"take_damage"):
		var direct_interrupts := interrupts
		var direct_hits: Array[Node2D] = []
		if other.is_in_group(&"enemies") and is_instance_valid(attacker):
			if attacker.can_charm_hit(other):
				direct_hits.append(other)
			direct_interrupts = attacker.charm_hit_interrupts(other, interrupts)
		other.take_damage(SkillEffects.damage_against(attacker, other, damage), direct_interrupts, travel_direction)
		if other.is_in_group(&"enemies"):
			_splash_damage(other)
		if not direct_hits.is_empty():
			attacker.charm_after_attack(direct_hits, damage, splash_radius > 0.0)
		if pierces and other.is_in_group(&"enemies"):
			return
	queue_free()


func _splash_damage(hit_enemy: Node2D) -> void:
	if splash_radius <= 0.0:
		return
	HitEffect.spawn(hit_enemy, false, splash_radius)
	for enemy_node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := enemy_node as Node2D
		if (
			enemy == null
			or enemy == hit_enemy
			or enemy.is_queued_for_deletion()
			or hit_enemy.global_position.distance_to(enemy.global_position) > splash_radius
		):
			continue
		enemy.take_damage(SkillEffects.damage_against(attacker, enemy, damage * splash_fraction), interrupts)

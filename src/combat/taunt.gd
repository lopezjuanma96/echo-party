class_name Taunt
extends Node2D
## Challenge: the enemies that stood in the circle when it was cast target the
## caster for its duration. Enemies ask `holder` through `EnemyTargeting`, so every
## enemy that picks a friendly follows it and none needs to know about the spell.

const META := &"taunt"

var caster: HeroActor
var time_left := 0.0
## Untyped: a taunted enemy can be freed while it is listed here.
var _enemies: Array = []


## The friendly this enemy is made to target, or null.
static func holder(enemy: Node) -> Node2D:
	if enemy == null or not enemy.has_meta(META):
		return null
	var taunt := enemy.get_meta(META) as Taunt
	if not is_instance_valid(taunt) or taunt.time_left <= 0.0:
		return null
	var target := taunt.caster
	return target if is_instance_valid(target) and not target.is_defeated and not target.is_queued_for_deletion() else null


func configure(new_caster: HeroActor, spell: SpellDefinition) -> void:
	caster = new_caster
	time_left = spell.duration
	top_level = true
	z_index = 3
	for enemy in SpellCasting.enemies_within(caster.global_position, spell.radius, caster):
		_enemies.append(enemy)
		enemy.set_meta(META, self)


func get_enemies() -> Array[EnemyActor]:
	var alive: Array[EnemyActor] = []
	for entry: Variant in _enemies:
		if is_instance_valid(entry) and not (entry as EnemyActor).is_defeated:
			alive.append(entry as EnemyActor)
	return alive


func _physics_process(delta: float) -> void:
	time_left = maxf(time_left - delta, 0.0)
	if time_left <= 0.0 or not is_instance_valid(caster) or caster.is_defeated:
		time_left = 0.0
		queue_free()
		return
	queue_redraw()


func _exit_tree() -> void:
	for entry: Variant in _enemies:
		if is_instance_valid(entry) and entry.has_meta(META) and entry.get_meta(META) == self:
			entry.remove_meta(META)


## A small bracket over each taunted enemy pointing at the caster: friendly cyan, in
## the shape of an arrow, never the red of a threat.
func _draw() -> void:
	if not is_instance_valid(caster):
		return
	var blink := time_left < 0.8 and int(time_left * 8.0) % 2 == 0
	for enemy in get_enemies():
		var direction := enemy.global_position.direction_to(caster.global_position)
		if blink or direction.is_zero_approx():
			continue
		var tip := to_local(enemy.global_position) + Vector2(0, -42)
		var side := direction.orthogonal()
		var base := tip - direction * 10.0
		var points := PackedVector2Array([base + side * 6.0, tip + direction * 4.0, base - side * 6.0])
		draw_colored_polygon(points, Color("17172d"))
		var inner := PackedVector2Array([base + side * 3.0 - direction * 1.0, tip, base - side * 3.0 - direction * 1.0])
		draw_colored_polygon(inner, Color("71b9ff"))

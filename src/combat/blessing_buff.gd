class_name BlessingBuff
extends Node2D
## Blessing on one friend: more attack damage and a little speed for a while. It is
## a child of the blessed actor, named so there is only ever one. `HeroActor`
## reads both factors, so it never changes a stat another effect also scales.

const NODE_NAME := &"Blessing"

var attack_bonus := 0.0
var speed_bonus := 0.0
var time_left := 0.0
var _age := 0.0


## The factor on attack damage: 1.0 without a Blessing.
static func multiplier(actor: Node) -> float:
	var buff := actor.get_node_or_null(NodePath(NODE_NAME)) as BlessingBuff
	return 1.0 + buff.attack_bonus if buff != null and buff.time_left > 0.0 else 1.0


## The factor on walking speed: 1.0 without a Blessing.
static func speed_multiplier(actor: Node) -> float:
	var buff := get_on(actor)
	return 1.0 + buff.speed_bonus if buff != null else 1.0


static func get_on(actor: Node) -> BlessingBuff:
	var buff := actor.get_node_or_null(NodePath(NODE_NAME)) as BlessingBuff
	return buff if buff != null and buff.time_left > 0.0 else null


## Like Guard: a stronger blessing replaces a weaker, an equal one lasts the longer,
## a weaker one is ignored.
static func apply(target: HeroActor, spell: SpellDefinition) -> void:
	if target.is_defeated or spell.duration <= 0.0:
		return
	var buff := target.get_node_or_null(NodePath(NODE_NAME)) as BlessingBuff
	if buff == null:
		buff = BlessingBuff.new()
		buff.name = NODE_NAME
		target.add_child(buff)
		buff.add_to_group(HeroActor.TRANSIENT_COMBAT_GROUP)
	var equal := buff.time_left > 0.0 and is_equal_approx(spell.amount, buff.attack_bonus)
	if buff.time_left > 0.0 and spell.amount < buff.attack_bonus and not equal:
		return
	buff.time_left = maxf(spell.duration, buff.time_left if equal else 0.0)
	buff.attack_bonus = spell.amount
	buff.speed_bonus = spell.speed_bonus


func _ready() -> void:
	z_index = 3


func _physics_process(delta: float) -> void:
	_age += delta
	time_left = maxf(time_left - delta, 0.0)
	if time_left <= 0.0:
		queue_free()
		return
	queue_redraw()


## Two small gold chevrons beside the head, rising and falling: a shape no hit or
## telegraph uses, and it blinks in the last second.
func _draw() -> void:
	if time_left < 1.0 and int(_age * 8.0) % 2 == 0:
		return
	var lift := floorf(absf(sin(_age * 3.0)) * 3.0) * 2.0
	for row in 2:
		var tip := Vector2(26.0, -30.0 - lift - row * 8.0)
		var points := PackedVector2Array([tip + Vector2(-6, 5), tip, tip + Vector2(6, 5)])
		draw_polyline(points, Color("17172d"), 5.0)
		draw_polyline(points, Color("ffe376"), 3.0)

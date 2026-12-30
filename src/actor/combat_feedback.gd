class_name CombatFeedback
extends Node
## What a heavy blow feels like: a short camera shake. Presentation only: it reads
## signals, never changes a rule, and draws from no random stream. Pause can turn it off.

const DURATION := 0.2
const FREQUENCY := 46.0
const HERO_HIT := 5.0
const HEAVY_HERO_HIT := 9.0
## Share of max health that makes a hit on the hero heavy.
const HEAVY_SHARE := 0.2
## One hit on an enemy at or above this shakes a little.
const BIG_HIT := 60.0
const BIG_HIT_SHAKE := 2.5
const HEAVY_KILL_SHAKE := 6.0

var enabled := true
var camera: Camera2D
var hero: HeroActor
var _strength := 0.0
var _left := 0.0
var _last_health := 0.0


func setup(new_hero: HeroActor) -> void:
	name = "CombatFeedback"
	hero = new_hero
	camera = hero.get_node_or_null("Camera2D") as Camera2D
	_last_health = hero.health
	hero.health_changed.connect(_on_hero_health_changed)
	get_tree().node_added.connect(_on_node_added)


func shake(strength: float) -> void:
	if not enabled or camera == null:
		return
	# A stronger shake takes over; a weaker one never cuts it short.
	if _left <= 0.0 or strength >= _strength:
		_strength = strength
		_left = DURATION


func _process(delta: float) -> void:
	if _left <= 0.0:
		return
	_left = maxf(_left - delta, 0.0)
	var fade := _left / DURATION
	var phase := _left * FREQUENCY
	# The offset is in world pixels: a farther camera needs more of them for the same jolt.
	camera.offset = (Vector2(sin(phase * 1.7), cos(phase * 2.3)) * _strength * fade / camera.zoom.x).round()


func _on_hero_health_changed(current: float, maximum: float) -> void:
	var lost := _last_health - current
	_last_health = current
	if lost > 0.5:
		shake(HEAVY_HERO_HIT if lost >= maximum * HEAVY_SHARE else HERO_HIT)


func _on_node_added(node: Node) -> void:
	var enemy := node as EnemyActor
	if enemy == null or enemy.hurt.is_connected(_on_enemy_hurt):
		return
	enemy.hurt.connect(_on_enemy_hurt)
	enemy.killed.connect(_on_enemy_killed.bind(enemy))


func _on_enemy_hurt(amount: float) -> void:
	if amount >= BIG_HIT:
		shake(BIG_HIT_SHAKE)


func _on_enemy_killed(_at: Vector2, enemy: EnemyActor) -> void:
	if enemy.is_heavy():
		shake(HEAVY_KILL_SHAKE)

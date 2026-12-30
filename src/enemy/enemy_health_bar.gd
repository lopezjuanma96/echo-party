class_name EnemyHealthBar
extends Node2D
## A bar under an enemy that takes more than a few hits, shown once it is hurt. Small
## enemies have none: they die before it would be read.

const SIZE := Vector2(48.0, 6.0)
const GAP := 14.0
const INK := Color("17172d")
const FILL := Color("e64345")
const TRACK := Color("4a2338")

var enemy: EnemyActor
var _shown := 1.0


static func attach(body: EnemyActor) -> EnemyHealthBar:
	for child in body.get_children():
		if child is EnemyHealthBar:
			return child
	var bar := EnemyHealthBar.new()
	bar.enemy = body
	bar.position = Vector2(0.0, body.get_body_radius() + GAP)
	bar.z_index = 2
	bar.hide()
	body.add_child(bar)
	return bar


func _ready() -> void:
	scale = Vector2.ONE * CameraDistance.readable(self)


func _process(_delta: float) -> void:
	scale = Vector2.ONE * CameraDistance.readable(self)
	var fraction := clampf(enemy.health / enemy.max_health, 0.0, 1.0)
	visible = fraction < 1.0 and enemy.sprite.is_visible_in_tree() and not enemy.is_untargetable()
	if fraction != _shown:
		_shown = fraction
		queue_redraw()


func _draw() -> void:
	var at := Vector2(-SIZE.x / 2.0, 0.0)
	draw_rect(Rect2(at - Vector2.ONE * 2.0, SIZE + Vector2.ONE * 4.0), INK)
	draw_rect(Rect2(at, SIZE), TRACK)
	draw_rect(Rect2(at, Vector2(roundf(SIZE.x * _shown), SIZE.y)), FILL)

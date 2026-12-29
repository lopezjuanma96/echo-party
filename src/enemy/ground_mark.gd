class_name GroundMark
extends Node2D
## The only thing seen of a burrowed enemy: a mound of cracked earth that moves,
## with a short trail of dust behind it. When the eruption is locked the cracks
## spread wide. It is drawn under every actor.

const EARTH := Color("a78552")
const DARK := Color("3b2a18")
const TRAIL_LENGTH := 6
const TRAIL_STEP := 0.07

var enemy: EnemyActor
var locked := false
var _trail: Array[Vector2] = []
var _since_step := 0.0
var _age := 0.0


static func attach(target: EnemyActor) -> GroundMark:
	var mark := GroundMark.new()
	mark.name = "GroundMark"
	mark.enemy = target
	mark.visible = false
	target.add_child(mark)
	return mark


func show_mark() -> void:
	visible = true
	locked = false
	_trail.clear()
	_since_step = 0.0
	queue_redraw()


func hide_mark() -> void:
	visible = false
	_trail.clear()


func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta
	_since_step += delta
	if _since_step >= TRAIL_STEP:
		_since_step = 0.0
		_trail.push_front(enemy.global_position)
		if _trail.size() > TRAIL_LENGTH:
			_trail.pop_back()
	queue_redraw()


func _draw() -> void:
	for index in _trail.size():
		var at := to_local(_trail[index]).snapped(Vector2(2, 2))
		var size := maxf(3.0 - float(index) * 0.5, 1.0)
		draw_rect(Rect2(at - Vector2.ONE * size * 2.0, Vector2.ONE * size * 4.0), Color(DARK, 0.6 - float(index) * 0.08))
	if enemy.sprite != null and enemy.sprite.texture != null:
		var frame := 9 + 2 * (int(_age * 10.0) % 2)
		draw_texture_rect_region(enemy.sprite.texture, Rect2(-32, -32, 64, 64), Rect2(32 * frame, 0, 32, 32))
	else:
		_draw_mound()
	var reach := 40.0 if locked else 30.0
	for index in 5:
		var angle := TAU * (float(index) + 0.5) / 5.0 + 0.3
		var start := Vector2.from_angle(angle) * 16.0
		var middle := start + Vector2.from_angle(angle + 0.35) * (reach - 16.0) * 0.5
		var end := Vector2.from_angle(angle) * reach
		draw_polyline(PackedVector2Array([start, middle, end]), DARK, 4.0)


## A flat mound, ringed and cracked, for when there is no art.
func _draw_mound() -> void:
	var wobble := 1.0 + 0.08 * sin(_age * 18.0)
	var mound := PackedVector2Array()
	for step in 13:
		var angle := TAU * float(step) / 12.0
		mound.append((Vector2(cos(angle) * 22.0, sin(angle) * 13.0) * wobble).snapped(Vector2(2, 2)))
	draw_colored_polygon(mound.slice(0, 12), Color(EARTH, 0.85))
	draw_polyline(mound, DARK, 4.0)

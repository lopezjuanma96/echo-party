class_name LinkMark
extends Node2D
## The ward on an enemy a Chanter protects: a diamond around its body, drawn only
## while the link holds. The line back to the Chanter is drawn by the Chanter.

const COLOR := Color("9d8bff")

var enemy: EnemyActor


static func attach(target: EnemyActor) -> void:
	if target.get_node_or_null("LinkMark") != null:
		return
	var mark := LinkMark.new()
	mark.name = "LinkMark"
	mark.enemy = target
	mark.z_index = 2
	target.add_child(mark)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(enemy.warded_by) or not enemy.warded_by.is_warding():
		return
	var reach := enemy.get_body_radius() + 10.0
	var points := PackedVector2Array([
		Vector2(0.0, -reach), Vector2(reach, 0.0), Vector2(0.0, reach), Vector2(-reach, 0.0), Vector2(0.0, -reach),
	])
	draw_polyline(points, PixelFX.INK, 7.0)
	draw_polyline(points, COLOR, 3.0)

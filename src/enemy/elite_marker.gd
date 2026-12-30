class_name EliteMarker
extends Node2D
## The drawn mark of an elite modifier and its name. Each modifier has its own
## shape, so a crowd of elites is readable without colour: swift is a pair of
## chevrons, armoured four corner brackets, splitting two overlapping circles,
## warding a ring of beads that goes dark while the ward is down.

const EliteArt := preload("res://src/actor/elite_art.gd")
const GOLD := Color("ffd24a")
const INK := PixelFX.INK

var enemy: EnemyActor
var _label: Label


static func attach(target: EnemyActor) -> EliteMarker:
	var marker := EliteMarker.new()
	marker.name = "EliteMarker"
	marker.enemy = target
	marker.z_index = 3
	target.add_child(marker)
	return marker


func _ready() -> void:
	_label = Label.new()
	_label.text = enemy.get_display_name().to_upper()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 11)
	_label.add_theme_color_override("font_color", GOLD)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	_label.size = Vector2(140.0, 16.0)
	add_child(_label)
	_place_label()


## The name keeps its screen size and sits on top of the mark.
func _place_label() -> void:
	CameraDistance.pin(_label, Vector2(0.0, -enemy.get_body_radius() - 26.0), Vector2(-70.0, -16.0))


func _process(_delta: float) -> void:
	_place_label()
	if enemy.elite_id == &"warding":
		queue_redraw()


func _draw() -> void:
	var radius := enemy.get_body_radius()
	if EliteArt.draw(self, enemy.elite_id, Vector2(0.0, -radius - 14.0), enemy.ward_left <= 0.0):
		return
	match enemy.elite_id:
		&"swift":
			for step in 2:
				_chevron(Vector2(radius + 10.0 + step * 9.0, 0.0))
		&"armoured":
			_brackets(radius + 7.0)
		&"splitting":
			var centre := Vector2(0.0, -radius - 20.0)
			PixelFX.ring(self, 7.0, 4.0, INK, centre + Vector2(-5.0, 0.0))
			PixelFX.ring(self, 7.0, 4.0, INK, centre + Vector2(5.0, 0.0))
			PixelFX.ring(self, 7.0, 2.0, GOLD, centre + Vector2(-5.0, 0.0))
			PixelFX.ring(self, 7.0, 2.0, GOLD, centre + Vector2(5.0, 0.0))
		&"warding":
			_beads(radius + 9.0, enemy.ward_left <= 0.0)


func _chevron(at: Vector2) -> void:
	var points := PackedVector2Array([at + Vector2(-5.0, -9.0), at + Vector2(3.0, 0.0), at + Vector2(-5.0, 9.0)])
	draw_polyline(points, INK, 6.0)
	draw_polyline(points, GOLD, 3.0)


func _brackets(reach: float) -> void:
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var tip := corner * reach
		var points := PackedVector2Array([
			tip + Vector2(-corner.x * 9.0, 0.0), tip, tip + Vector2(0.0, -corner.y * 9.0)
		])
		draw_polyline(points, INK, 6.0)
		draw_polyline(points, GOLD, 3.0)


func _beads(reach: float, charged: bool) -> void:
	var color := GOLD if charged else Color(GOLD, 0.25)
	for index in 8:
		var at := Vector2.from_angle(TAU * float(index) / 8.0) * reach
		draw_rect(Rect2(at - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), INK)
		draw_rect(Rect2(at - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), color)

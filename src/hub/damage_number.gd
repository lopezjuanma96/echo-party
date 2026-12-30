class_name DamageNumber
extends Node2D
## A figure that rises and fades where a hit landed. Presentation only.

const LIFETIME := 0.9
const RISE := 46.0

var text := ""
var tint := Color("fff4d6")
var font_size := 20
var _age := 0.0


static func spawn(parent: Node, at: Vector2, amount: float, slot: int = 0) -> DamageNumber:
	var number := DamageNumber.new()
	number.text = str(roundi(amount))
	number.font_size = 20 if amount < 40.0 else 26
	number.z_index = 6
	parent.add_child(number)
	var grow := CameraDistance.readable(number)
	number.position = at + Vector2(float(slot % 5 - 2) * 12.0 * grow, -34.0)
	number.scale = Vector2.ONE * grow
	number.add_to_group(HeroActor.TRANSIENT_COMBAT_GROUP)
	return number


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	modulate.a = clampf(2.0 - 2.0 * _age / LIFETIME, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var lift := Vector2(0.0, -RISE * _age / LIFETIME).round()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var origin := lift + Vector2(-width * 0.5, 0.0)
	draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color("101226"))
	draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)

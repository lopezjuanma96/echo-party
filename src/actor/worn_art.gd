extends Node2D
## The active keeper only. A roll and the original contact poses already include hands.

const SETS := [&"knife", &"sword_lance", &"sword_shield", &"greatsword", &"wand_staff",
	&"storm_rod", &"orb_ward", &"mace_sling", &"bell_staff", &"censer"]
const HATS := [&"iron_helm", &"bell_crown", &"scout_hood"]
const PATH := "res://assets/art/worn.png"
var _texture: Texture2D
var _weapon := -1
var _hat := -1
var _striking := false


func update_gear(sprite: Sprite2D, set_id: StringName, head: StringName, striking := false) -> void:
	visible = sprite.frame < 6
	if not visible:
		return
	scale.x = -1 if sprite.flip_h else 1
	position.y = -1 if sprite.frame in [1, 2, 4] else 0
	var weapon := SETS.find(set_id)
	var hat := HATS.find(head)
	if weapon == _weapon and hat == _hat and striking == _striking:
		return
	_weapon = weapon
	_hat = hat
	_striking = striking
	if not _texture and ResourceLoader.exists(PATH):
		_texture = load(PATH)
	queue_redraw()


func _draw() -> void:
	if not _texture:
		return
	var dest := Rect2(-16, -16, 32, 32)
	if _weapon >= 0:
		var hand := dest
		if _striking:
			hand.position += Vector2(2, -1)
		draw_texture_rect_region(_texture, hand, Rect2(32 * _weapon, 0, 32, 32))
	if _hat >= 0:
		draw_texture_rect_region(_texture, dest, Rect2(32 * (SETS.size() + _hat), 0, 32, 32))

class_name CombatSprite
extends Sprite2D
## Presentation only. The polygon remains in the scene for asset-free runs.

var _body: Polygon2D
var _art_id := ""
var _age := 0.0
var _moving := false
var _flash_left := 0.0


static func attach(body: Polygon2D, art_id: String) -> CombatSprite:
	var sprite := CombatSprite.new()
	sprite.name = "CombatSprite"
	sprite._body = body
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(2, 2)
	# Ground fields from later enemies must pass under every actor and shot.
	body.z_index = 1
	sprite.z_index = body.z_index
	body.add_sibling(sprite)
	sprite.show_art(art_id)
	return sprite


func show_art(art_id: String) -> void:
	if _art_id == art_id:
		return
	_art_id = art_id
	var path := "res://assets/art/%s.png" % art_id
	texture = load(path) as Texture2D if ResourceLoader.exists(path) else null
	visible = texture != null
	_body.visible = not visible
	if visible:
		hframes = texture.get_width() / texture.get_height()
		frame = 0
		_age = 0.0


func flash() -> void:
	_flash_left = 0.12


func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta
	if hframes == 2:
		frame = int(_age * 12.0) % 2
	if _flash_left > 0.0:
		_flash_left = maxf(0.0, _flash_left - delta)
		self_modulate = Color.WHITE.lerp(Color(2.3, 1.8, 1.5), _flash_left / 0.12)


func animate(velocity: Vector2, facing: Vector2, pose: int = -1) -> void:
	if not visible:
		return
	if absf(facing.x) > 0.05:
		flip_h = facing.x < 0.0
	var moving := not velocity.is_zero_approx()
	if moving != _moving:
		_age = 0.0
		_moving = moving
	if pose >= 0:
		frame = pose
	elif moving:
		frame = 2 + int(_age * 10.0) % 4
	else:
		frame = int(_age * 2.0) % 2

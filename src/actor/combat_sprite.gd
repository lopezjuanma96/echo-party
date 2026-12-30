class_name CombatSprite
extends Sprite2D
## Presentation only. The polygon remains in the scene for asset-free runs.

const CONTACT_TIME := 0.067
const ACTION_TIME := 0.15
## A solid hit holds the target's frame and jolts it: hit-stop the simulation never sees.
const HOLD_TIME := 0.08
const FLASH := Color(3.0, 2.4, 2.0)
const CHIP_FRAMES := 4
const ROLL_FRAMES := 4
const ROCK_ANGLE := 0.35
const ROCK_TIME := 0.7

var _action_left := 0.0
var _contact_frame := 6
var _body: Polygon2D
var _art_id := ""
var _age := 0.0
var _moving := false
var _flash_left := 0.0
var _hold_left := 0.0
var _rocking: Tween
## True holds the current frame: no idle or walk cycle and no action timer.
var frozen := false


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
	_action_left = 0.0
	texture = load(path) as Texture2D if ResourceLoader.exists(path) else null
	visible = texture != null
	_body.visible = not visible
	if visible:
		hframes = texture.get_width() / texture.get_height()
		frame = 0
		_age = 0.0


## Snapshot the release direction. Strafing, a weapon switch or a new target
## during follow-through must not turn an already resolved attack around.
func strike(weapon: StringName, direction: Vector2) -> void:
	match weapon:
		# Each class has two strikes of its own; every weapon set borrows them.
		&"lance", &"staff", &"sling", &"greatsword_whirl", &"storm_burst", &"ward": _contact_frame = 8
		&"mend", &"bell_toll", &"censer_smoke": _contact_frame = 10
		# The shield is part of the body: step into it.
		&"shield": _contact_frame = 2
		_: _contact_frame = 6
	if absf(direction.x) > 0.05:
		flip_h = direction.x < 0.0
	_action_left = ACTION_TIME


static func release_pose(elapsed: float, contact_frame: int, rest := -1) -> int:
	if elapsed >= ACTION_TIME:
		return rest
	return contact_frame if elapsed < CONTACT_TIME else contact_frame + 1


func roll(direction: Vector2, progress: float) -> void:
	if not visible:
		return
	_action_left = 0.0
	flip_h = direction.x < 0.0
	frame = hframes - CHIP_FRAMES - ROLL_FRAMES + mini(int(progress * ROLL_FRAMES), ROLL_FRAMES - 1)


## Only the chips outlive their actor. A player's death can immediately move
## the camera or pause for the roster, so keep those chips in screen space.
func shatter(player := false) -> void:
	_action_left = 0.0
	_flash_left = 0.0
	self_modulate = Color.WHITE
	var scene := get_tree().current_scene
	if not visible or scene == null:
		return
	var chips := Sprite2D.new()
	chips.texture = texture
	chips.texture_filter = texture_filter
	chips.hframes = hframes
	chips.frame = hframes - CHIP_FRAMES
	chips.flip_h = flip_h
	chips.scale = scale
	var owner_node: Node = chips
	if player:
		var layer := CanvasLayer.new()
		layer.layer = 2
		layer.process_mode = Node.PROCESS_MODE_ALWAYS
		scene.add_child(layer)
		layer.add_child(chips)
		chips.position = get_global_transform_with_canvas().origin
		chips.scale = scale * CameraDistance.zoom_of(self)
		owner_node = layer
	else:
		scene.add_child(chips)
		chips.add_to_group(HeroActor.TRANSIENT_COMBAT_GROUP)
		chips.global_position = global_position
		chips.z_index = 1
	var tween := chips.create_tween()
	for step in range(1, CHIP_FRAMES):
		tween.tween_interval(0.05)
		tween.tween_property(chips, "frame", hframes - CHIP_FRAMES + step, 0.0)
	tween.tween_property(chips, "modulate:a", 0.0, 0.05)
	tween.tween_callback(owner_node.queue_free)


## Leans away from a push and swings back, turning about the feet.
func rock(motion: Vector2) -> void:
	if _rocking != null:
		_rocking.kill()
	var lean := ROCK_ANGLE * (-1.0 if motion.x < 0.0 else 1.0)
	_rocking = create_tween()
	_rocking.tween_method(_lean, lean, 0.0, ROCK_TIME).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _lean(angle: float) -> void:
	var foot := Vector2(0.0, texture.get_height() * scale.y / 2.0) if texture != null else Vector2.ZERO
	rotation = angle
	position = foot - foot.rotated(angle)


func hold() -> void:
	_hold_left = HOLD_TIME


func flash() -> void:
	_flash_left = 0.12
	self_modulate = FLASH


func _process(delta: float) -> void:
	if not visible:
		return
	if _hold_left > 0.0:
		_hold_left = maxf(0.0, _hold_left - delta)
		offset.x = 0.0 if _hold_left == 0.0 else (1.5 if int(_hold_left * 50.0) % 2 == 0 else -1.5)
	elif not frozen:
		_age += delta
		_action_left = maxf(0.0, _action_left - delta)
		if hframes == 2:
			frame = int(_age * 12.0) % 2
	if _flash_left > 0.0:
		_flash_left = maxf(0.0, _flash_left - delta)
		self_modulate = Color.WHITE.lerp(FLASH, _flash_left / 0.12)


func animate(velocity: Vector2, facing: Vector2, pose: int = -1) -> void:
	if not visible or _hold_left > 0.0:
		return
	if pose < 0 and _action_left > 0.0:
		frame = release_pose(ACTION_TIME - _action_left, _contact_frame, 0)
		_face_shield(facing)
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
	_face_shield(facing)


func _face_shield(facing: Vector2) -> void:
	if _art_id != "shieldbearer":
		return
	var step := roundi(Vector2(absf(facing.x), facing.y).angle() / (PI / 4))
	var band := -step + 2 if step < 0 else step
	frame += 11 * band

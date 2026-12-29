extends EnemyActor
## Tests target priority. Two linked bodies: when one dies the other mourns for a
## few seconds and then brings it back at half health, unless it dies first. A
## revived body gives no XP, so a pair is worth exactly two kills however it ends.

const REVIVE_DURATION := 4.0
const REVIVE_HEALTH := 0.5
const REVIVE_GRACE := 0.8
const MOURN_SPEED_SCALE := 1.25
const MOURN_FLEE_DISTANCE := 320.0
const PARTNER_OFFSET := Vector2(56.0, 0.0)
const SCENE_PATH := "res://src/enemy/twin_wisp.tscn"
const COLOR := Color("c3b6ff")

var partner: EnemyActor
var state := &"chase"
var state_time_left := 0.0
var target: Node2D
var _pulse := 0.0


func _ready() -> void:
	super()
	body.polygon = _crescent()
	if stable_spawn_order % 2 == 1:
		body.scale.x = -1.0


## Spawners ask for the second body of the pair; it comes linked and unplaced.
func make_partner() -> EnemyActor:
	var other := (load(SCENE_PATH) as PackedScene).instantiate() as EnemyActor
	if other == null:
		return null
	other.set(&"partner", self)
	partner = other
	return other


func _sprite_pose() -> int:
	return 8 if state == &"mourn" else -1


func _physics_process(delta: float) -> void:
	if _advance_spawn_grace(delta):
		velocity = Vector2.ZERO
		return
	_pulse += delta
	target = EnemyTargeting.nearest_friendly(self)
	velocity = Vector2.ZERO
	if state == &"mourn":
		_tick_mourn(delta)
	elif is_instance_valid(target):
		velocity = EnemyChase.velocity(self, target, move_speed)
	move_and_slide()
	if state != &"mourn":
		_damage_contact(delta)
	queue_redraw()


func _tick_mourn(delta: float) -> void:
	state_time_left = maxf(state_time_left - delta, 0.0)
	if is_instance_valid(target):
		var away := global_position - target.global_position
		if away.length() < MOURN_FLEE_DISTANCE and not away.is_zero_approx():
			velocity = away.normalized() * move_speed * MOURN_SPEED_SCALE
	if state_time_left <= 0.0:
		_revive_partner()


func _revive_partner() -> void:
	state = &"chase"
	var revived := (load(SCENE_PATH) as PackedScene).instantiate() as EnemyActor
	if revived == null:
		return
	if not elite_id.is_empty():
		revived.apply_modifier(elite_id)
	revived.max_health = max_health
	revived.health_fixed_by_parent = true
	revived.experience_reward = 0
	revived.spawn_grace = REVIVE_GRACE
	revived.start_health_fraction = REVIVE_HEALTH
	revived.set_simulation_seed(random.randi())
	revived.set(&"partner", self)
	if spawn_adopted(revived, position + PARTNER_OFFSET * 0.9):
		partner = revived


func _on_death() -> void:
	super()
	if is_instance_valid(partner):
		var other := partner
		if not other.is_defeated and other.has_method(&"_partner_died"):
			other.call(&"_partner_died")
	partner = null


func _partner_died() -> void:
	partner = null
	state = &"mourn"
	state_time_left = REVIVE_DURATION
	EnemyPopup.show_on(self, "REVIVING", EnemyPopup.WARD_COLOR)


func is_mourning() -> bool:
	return state == &"mourn"


func _crescent() -> PackedVector2Array:
	var points := PackedVector2Array()
	for step in 9:
		var angle := deg_to_rad(-115.0 + 230.0 * float(step) / 8.0)
		points.append(Vector2.from_angle(angle) * 17.0)
	for step in 9:
		var angle := deg_to_rad(115.0 - 230.0 * float(step) / 8.0)
		points.append(Vector2(7.0, 0.0) + Vector2.from_angle(angle) * 12.0)
	return points


func _draw() -> void:
	if state == &"mourn":
		var share := state_time_left / REVIVE_DURATION
		var points := PackedVector2Array()
		for step in 25:
			var angle := -PI * 0.5 + TAU * share * float(step) / 24.0
			points.append((Vector2.from_angle(angle) * 30.0).snapped(Vector2(2, 2)))
		if points.size() > 1:
			draw_polyline(points, PixelFX.INK, 7.0)
			draw_polyline(points, COLOR, 3.0)
		return
	if is_instance_valid(partner) and stable_spawn_order < partner.stable_spawn_order:
		var end := to_local(partner.global_position)
		var length := end.length()
		var count := int(length / 18.0)
		for index in count:
			if (index + int(_pulse * 6.0)) % 2 == 0:
				continue
			var at := (end * (float(index) + 0.5) / float(count)).snapped(Vector2(2, 2))
			draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), PixelFX.INK)
			draw_rect(Rect2(at - Vector2(1, 1), Vector2(2, 2)), COLOR)


func _mcp_state() -> Dictionary:
	return _state_dict(state, state_time_left, {
		"has_partner": is_instance_valid(partner),
		"mourning": is_mourning(),
		"target": String(target.name) if is_instance_valid(target) else "",
	})

extends EnemyActor
## Tests target priority. While it lives it links to the nearest enemies around it
## and every linked enemy takes only part of each hit. It stays behind its flock and
## attacks nobody: reach it first. The link is drawn as a line to each ward.

const LINK_RADIUS := 300.0
const MAX_LINKS := 4
const LINK_INTERVAL := 0.4
const FLEE_DISTANCE := 200.0
const KEEP_DISTANCE := 340.0
const BEHIND_FLOCK := 110.0
const COLOR := Color("9d8bff")

@export var flee_distance := FLEE_DISTANCE
@export var keep_distance := KEEP_DISTANCE

var linked: Array[EnemyActor] = []
var target: Node2D
var _link_timer := 0.0
var _pulse := 0.0


func _physics_process(delta: float) -> void:
	if _advance_spawn_grace(delta):
		velocity = Vector2.ZERO
		return
	_pulse += delta
	_link_timer = maxf(_link_timer - delta, 0.0)
	if _link_timer <= 0.0:
		_link_timer = LINK_INTERVAL
		_relink()
	_move()
	move_and_slide()
	queue_redraw()


func _sprite_pose() -> int:
	return -1 if linked.is_empty() else 6 + int(Time.get_ticks_msec() / 400.0) % 2


func is_warding() -> bool:
	return spawn_grace <= 0.0 and not is_defeated and not is_frozen()


## Picks the nearest enemies in range, ties to the older one, and lets go of the
## rest. An enemy already linked by a living Chanter stays with that one.
func _relink() -> void:
	var candidates: Array[EnemyActor] = []
	for enemy_node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := enemy_node as EnemyActor
		if (
			enemy == null
			or enemy == self
			or enemy.enemy_id == enemy_id
			or enemy.is_defeated
			or enemy.is_queued_for_deletion()
			or global_position.distance_to(enemy.global_position) > LINK_RADIUS
		):
			continue
		if is_instance_valid(enemy.warded_by) and enemy.warded_by != self and enemy.warded_by.is_warding():
			continue
		candidates.append(enemy)
	candidates.sort_custom(_closer)
	for old in linked:
		if is_instance_valid(old) and old.warded_by == self:
			old.warded_by = null
	linked.clear()
	for index in mini(candidates.size(), MAX_LINKS):
		var chosen := candidates[index]
		chosen.warded_by = self
		LinkMark.attach(chosen)
		linked.append(chosen)


func _closer(a: EnemyActor, b: EnemyActor) -> bool:
	var da := global_position.distance_squared_to(a.global_position)
	var db := global_position.distance_squared_to(b.global_position)
	if not is_equal_approx(da, db):
		return da < db
	return a.stable_spawn_order < b.stable_spawn_order


func _move() -> void:
	target = EnemyTargeting.nearest_friendly(self)
	velocity = Vector2.ZERO
	if not is_instance_valid(target):
		return
	var to_target := target.global_position - global_position
	if to_target.is_zero_approx():
		return
	if to_target.length() < flee_distance:
		velocity = -to_target.normalized() * move_speed
		return
	var flock := _flock_center()
	if flock != Vector2.INF:
		# Stand just behind the flock, on the side away from the party.
		var away := (flock - target.global_position).normalized()
		var post := flock + away * BEHIND_FLOCK
		if global_position.distance_to(post) > 30.0:
			velocity = (post - global_position).normalized() * move_speed
	elif to_target.length() > keep_distance:
		velocity = to_target.normalized() * move_speed


func _flock_center() -> Vector2:
	var total := Vector2.ZERO
	var count := 0
	for enemy in linked:
		if is_instance_valid(enemy) and not enemy.is_defeated:
			total += enemy.global_position
			count += 1
	return total / float(count) if count > 0 else Vector2.INF


func _on_death() -> void:
	super()
	for enemy in linked:
		if is_instance_valid(enemy) and enemy.warded_by == self:
			enemy.warded_by = null
	linked.clear()


func _draw() -> void:
	if not is_warding():
		return
	for enemy in linked:
		if not is_instance_valid(enemy) or enemy.is_defeated:
			continue
		var end := to_local(enemy.global_position)
		draw_line(Vector2.ZERO, end, PixelFX.INK, 6.0)
		draw_line(Vector2.ZERO, end, COLOR, 2.0)
		# Beads run from the Chanter to its ward.
		for bead in 3:
			var along := fmod(_pulse * 0.8 + float(bead) / 3.0, 1.0)
			var at := (end * along).snapped(Vector2(2, 2))
			draw_rect(Rect2(at - Vector2(4, 4), Vector2(8, 8)), PixelFX.INK)
			draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)), Color.WHITE.lerp(COLOR, 0.4))


func _mcp_state() -> Dictionary:
	var ids: Array[String] = []
	for enemy in linked:
		if is_instance_valid(enemy):
			ids.append(String(enemy.name))
	return _state_dict(&"chant", 0.0, {
		"linked": ids,
		"target": String(target.name) if is_instance_valid(target) else "",
	})

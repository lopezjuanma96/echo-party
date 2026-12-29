class_name ObjectiveRunner
extends Node
## Runs the current room's objective beside `RoomRunner`: `clear`, `survive`,
## `find`, `destroy`, `hunt` or `defend`. In every kind but `clear` an endless
## stream of monsters comes in from the room's edges (a rate and a living cap per
## room) until the objective is done; then the rest leave.
##
## The room pays `RoomCatalog.get_xp` in all, whatever happens: authored enemies
## split a share of it by their usual worth, stream monsters pay a small capped
## amount, and finishing pays what is left. So the stream cannot be farmed and the
## total is the same in every run.

signal experience_awarded(amount: int)

const STREAM_SHARE := 0.4
const AUTHORED_SHARE_WITH_STREAM := 0.4
const STREAM_WORTH := 0.5
const SPAWN_INSET := 70.0
const MIN_SPAWN_DISTANCE := 380.0
const CLAPPER_SPACING := 500.0
const HINT_AFTER_FIND := 35.0
const HINT_AFTER_HUNT := 12.0
const BELL_RING_AGAIN := 6.0
const BELL_RESTORED_FRACTION := 0.5
const TOTEM_SCENE := preload("res://src/rooms/props/hex_totem.tscn")
const BELL_SCENE := preload("res://src/rooms/props/old_bell.tscn")
const FADE_SECONDS := 0.6
const STREAMED_META := &"streamed"

var runner: RoomRunner
var room_id := &""
var kind := &"clear"
var data: Dictionary = {}
var complete := false
var elapsed := 0.0
var random := RandomNumberGenerator.new()
## Enemies the stream has added.
var stream_spawned := 0
var paid_xp := 0
var props: Array[Node2D] = []
var clappers: Array[LostClapper] = []
var clappers_found := 0
var totems: Array[HexTotem] = []
var totems_total := 0
var elite: EnemyActor
var bell: OldBell
var toll_left := 0.0
var bell_falls := 0
var bell_lull := 0.0
## Targets the edge arrow points at: [{"position", "label"}].
var hint_targets: Array[Dictionary] = []
var _stream: Dictionary = {}
var _stream_timer := 0.0
var _stream_xp_left := 0
var _authored_rewards: Array[int] = []
var _authored_cursor := 0
var _since_progress := 0.0


func begin(new_room_id: StringName, run_seed: int, index: int) -> void:
	end()
	room_id = new_room_id
	data = RoomCatalog.get_objective(room_id)
	kind = data.get("kind", &"clear")
	random.seed = ((run_seed * 2654435761) ^ ((index + 7) * 40503) ^ 0x0b1ec7) & 0x7fffffff
	complete = false
	elapsed = 0.0
	stream_spawned = 0
	paid_xp = 0
	_since_progress = 0.0
	_authored_cursor = 0
	_stream = RoomCatalog.get_stream(room_id) if kind != &"clear" else {}
	_stream_timer = float(_stream.get("first", 3.0))
	_stream_xp_left = roundi(RoomCatalog.get_xp(room_id) * STREAM_SHARE) if not _stream.is_empty() else 0
	_plan_authored_rewards()
	match kind:
		&"find":
			_place_clappers()
		&"destroy":
			_place_totems()
		&"hunt":
			_place_elite()
		&"defend":
			_place_bell()
		&"survive":
			pass


## Frees the room's props and forgets its enemies' bookkeeping.
func end() -> void:
	for prop in props:
		if is_instance_valid(prop):
			prop.free()
	props.clear()
	clappers.clear()
	totems.clear()
	clappers_found = 0
	totems_total = 0
	elite = null
	bell = null
	bell_falls = 0
	bell_lull = 0.0
	toll_left = 0.0
	hint_targets.clear()
	_stream = {}
	room_id = &""
	kind = &"clear"
	data = {}
	complete = false


# --- XP ---


func _plan_authored_rewards() -> void:
	_authored_rewards.clear()
	var ids: Array[StringName] = []
	var weights: Array[float] = []
	if kind == &"hunt":
		for guard: Dictionary in data.get("guard", []):
			for _member in int(guard.get("count", 1)):
				ids.append(guard["enemy_id"])
				weights.append(float(RoomCatalog.natural_xp(guard["enemy_id"])))
		ids.append(data["enemy_id"])
		weights.append(float(RoomCatalog.natural_xp(data["enemy_id"])) * 2.0)
	for wave: Dictionary in RoomCatalog.get_waves(room_id):
		for spawn: Dictionary in wave["spawns"]:
			for _member in int(spawn.get("count", 1)):
				ids.append(spawn["enemy_id"])
				weights.append(float(RoomCatalog.natural_xp(spawn["enemy_id"])))
	var total_weight := 0.0
	for weight in weights:
		total_weight += weight
	var share := 1.0 if kind == &"clear" else AUTHORED_SHARE_WITH_STREAM
	var budget := RoomCatalog.get_xp(room_id) * share
	var given := 0
	for weight in weights:
		var reward := roundi(budget * weight / total_weight) if total_weight > 0.0 else 0
		_authored_rewards.append(reward)
		given += reward
	# Rounding must never pay more than the room's budget.
	var excess := given - roundi(budget)
	var last := _authored_rewards.size() - 1
	while excess > 0 and last >= 0:
		var cut := mini(excess, _authored_rewards[last])
		_authored_rewards[last] -= cut
		excess -= cut
		last -= 1


## The next authored enemy's reward, in the order the room spawns them.
func next_authored_reward() -> int:
	var reward := _authored_rewards[_authored_cursor] if _authored_cursor < _authored_rewards.size() else 0
	_authored_cursor += 1
	return reward


func on_enemy_defeated(amount: int) -> void:
	paid_xp += amount


func _pay_remainder() -> void:
	var left := RoomCatalog.get_xp(room_id) - paid_xp
	if left > 0:
		paid_xp += left
		experience_awarded.emit(left)


# --- Placement ---


func _place_clappers() -> void:
	var candidates: Array[Vector2] = []
	candidates.assign(data["candidates"])
	var order: Array[Vector2] = []
	while not candidates.is_empty():
		order.append(candidates.pop_at(random.randi_range(0, candidates.size() - 1)))
	var chosen: Array[Vector2] = []
	for point in order:
		if chosen.size() >= int(data.get("count", 3)):
			break
		var apart := true
		for other in chosen:
			apart = apart and point.distance_to(other) >= CLAPPER_SPACING
		if apart:
			chosen.append(point)
	for point in chosen:
		var clapper := LostClapper.new()
		clapper.name = "LostClapper%d" % (clappers.size() + 1)
		clapper.hero = runner.hero
		clapper.position = point
		clapper.found.connect(_on_clapper_found)
		runner.props_root.add_child(clapper)
		clappers.append(clapper)
		props.append(clapper)


func _on_clapper_found(clapper: LostClapper) -> void:
	clappers_found += 1
	_since_progress = 0.0
	clapper.hide()
	runner.announce("Lost clapper found")


func _place_totems() -> void:
	for point: Vector2 in data["totems"]:
		var totem := TOTEM_SCENE.instantiate() as HexTotem
		totem.name = "HexTotem%d" % (totems.size() + 1)
		totem.max_health = float(data.get("health", 150.0))
		totem.position = point
		totem.set_meta(ZoneScaling.META_KEY, true)
		totem.stable_spawn_order = 20000 + totems.size()
		totem.defeated.connect(_on_totem_defeated.unbind(1))
		runner.props_root.add_child(totem)
		totems.append(totem)
		props.append(totem)
	totems_total = totems.size()


func _on_totem_defeated() -> void:
	_since_progress = 0.0
	runner.announce("Hex totem broken")


func _place_elite() -> void:
	for guard: Dictionary in data.get("guard", []):
		for member in int(guard.get("count", 1)):
			var spawn_position: Vector2 = guard["position"]
			if member > 0:
				spawn_position += Vector2.RIGHT.rotated(random.randf_range(0.0, TAU)) * sqrt(random.randf()) * RoomRunner.PACK_JITTER_RADIUS
			var enemy := runner.spawn_enemy(guard["enemy_id"], spawn_position, next_authored_reward(), -1, guard.get("modifier", &""))
			enemy.set_meta(&"guard", true)
	elite = runner.spawn_enemy(data["enemy_id"], data["position"], next_authored_reward(), -1, data.get("modifier", &""))
	elite.max_health *= float(data.get("health", 3.0))
	elite.health = elite.max_health
	elite.set_meta(&"elite", true)
	elite.add_child(EliteMark.new())
	EnemyHealthBar.attach(elite)


func _place_bell() -> void:
	bell = BELL_SCENE.instantiate() as OldBell
	bell.position = data["position"]
	bell.setup(float(data.get("bell_health", 500.0)))
	bell.tolling = true
	toll_left = float(data["seconds"])
	bell.defeated.connect(on_bell_fell)
	runner.props_root.add_child(bell)
	props.append(bell)


# --- Per step ---


## Returns true once the objective is done.
func step(delta: float) -> bool:
	if complete or room_id.is_empty():
		return complete
	elapsed += delta
	_since_progress += delta
	match kind:
		&"clear":
			runner.spawn_due_waves()
			complete = runner.waves_spawned >= RoomCatalog.get_waves(room_id).size() and runner.get_alive_enemy_count() == 0
		&"survive":
			runner.spawn_due_waves()
			complete = elapsed >= float(data["seconds"])
		&"find":
			runner.spawn_due_waves()
			for clapper in clappers:
				clapper.step()
			complete = clappers_found >= clappers.size()
		&"destroy":
			runner.spawn_due_waves()
			complete = _totems_broken() >= totems_total
		&"hunt":
			runner.spawn_due_waves()
			complete = not is_instance_valid(elite) or elite.is_defeated
		&"defend":
			runner.spawn_due_waves()
			_step_bell(delta)
			complete = toll_left <= 0.0
	if not complete:
		_step_stream(delta)
		_update_hints()
		return false
	finish()
	return true


func _step_bell(delta: float) -> void:
	if bell.is_defeated:
		bell_lull -= delta
		bell.tolling = false
		if bell_lull <= 0.0:
			bell.restore(BELL_RESTORED_FRACTION)
			bell.tolling = true
			toll_left = float(data["seconds"])
			runner.announce("The bell rings again")
		return
	toll_left = maxf(toll_left - delta, 0.0)
	if bell.health <= 0.0:
		return


func on_bell_fell() -> void:
	bell_falls += 1
	bell_lull = BELL_RING_AGAIN
	runner.announce("The bell has fallen")


## The objective is done: no more monsters, the ones left fall away, and the XP
## the room promised is paid in full.
func finish(pay := true) -> void:
	complete = true
	hint_targets.clear()
	if kind != &"clear":
		runner.dismiss_enemies(FADE_SECONDS)
	if bell != null:
		bell.tolling = false
	if pay:
		_pay_remainder()


# --- Stream ---


func _step_stream(delta: float) -> void:
	if _stream.is_empty():
		return
	_stream_timer -= delta
	if _stream_timer > 0.0:
		return
	# The cap counts the stream's own monsters; the room's authored ones are extra.
	var cap := int(_stream.get("cap", 5)) + runner.echo_count
	if _streamed_alive() >= cap:
		_stream_timer = 0.25
		return
	_spawn_stream_enemy()
	_stream_timer = float(_stream.get("interval", 4.0))


func _spawn_stream_enemy() -> void:
	var enemy_id := _roll_enemy()
	var spawn_position := _roll_position()
	var reward := mini(maxi(1, roundi(RoomCatalog.natural_xp(enemy_id) * STREAM_WORTH)), _stream_xp_left)
	_stream_xp_left -= reward
	var enemy := runner.spawn_enemy(enemy_id, spawn_position, reward)
	enemy.set_meta(STREAMED_META, true)
	stream_spawned += 1


func _streamed_alive() -> int:
	var alive := 0
	for child in runner.spawner.get_children():
		var enemy := child as EnemyActor
		if enemy != null and enemy.has_meta(STREAMED_META) and not enemy.is_defeated and not enemy.is_queued_for_deletion():
			alive += 1
	return alive


func _roll_enemy() -> StringName:
	var weighted: Array = _stream["enemies"]
	var total := 0.0
	for entry: Array in weighted:
		total += float(entry[1])
	var roll := random.randf_range(0.0, total)
	for entry: Array in weighted:
		roll -= float(entry[1])
		if roll <= 0.0:
			return entry[0]
	return weighted[0][0]


## A point on one of the stream's edges, away from the hero and the pillars; or,
## for a room whose elite keeps a guard, a ring around the elite.
func _roll_position() -> Vector2:
	var bounds := RoomCatalog.get_bounds(room_id).grow(-SPAWN_INSET)
	var edges: Array = _stream.get("edges", [&"west", &"east", &"north", &"south"])
	var obstacles := RoomCatalog.get_obstacles(room_id)
	var best := bounds.get_center()
	var best_distance := -1.0
	for attempt in 12:
		var candidate := Vector2.ZERO
		if bool(_stream.get("near_elite", false)) and is_instance_valid(elite):
			candidate = elite.position + Vector2.RIGHT.rotated(random.randf_range(0.0, TAU)) * random.randf_range(240.0, 420.0)
			candidate = candidate.clamp(bounds.position, bounds.end)
		else:
			var edge: StringName = edges[random.randi_range(0, edges.size() - 1)]
			var along := random.randf()
			match edge:
				&"west":
					candidate = Vector2(bounds.position.x, lerpf(bounds.position.y, bounds.end.y, along))
				&"east":
					candidate = Vector2(bounds.end.x, lerpf(bounds.position.y, bounds.end.y, along))
				&"north":
					candidate = Vector2(lerpf(bounds.position.x, bounds.end.x, along), bounds.position.y)
				_:
					candidate = Vector2(lerpf(bounds.position.x, bounds.end.x, along), bounds.end.y)
		var blocked := false
		for rect in obstacles:
			blocked = blocked or rect.grow(48.0).has_point(candidate)
		var distance := candidate.distance_to(runner.hero.position)
		if blocked:
			continue
		if distance >= MIN_SPAWN_DISTANCE:
			return candidate
		if distance > best_distance:
			best = candidate
			best_distance = distance
	return best


# --- Reporting ---


func _update_hints() -> void:
	hint_targets.clear()
	match kind:
		&"find":
			if _since_progress < HINT_AFTER_FIND:
				return
			var nearest := _nearest_unfound()
			if nearest != null:
				hint_targets.append({"position": nearest.position, "label": "Lost clapper"})
		&"hunt":
			if _since_progress >= HINT_AFTER_HUNT and is_instance_valid(elite):
				hint_targets.append({"position": elite.position, "label": "Marked"})
		&"destroy":
			for totem in totems:
				if is_instance_valid(totem) and not totem.is_defeated:
					hint_targets.append({"position": totem.position, "label": "Totem"})
					break
		&"defend":
			if is_instance_valid(bell) and bell.global_position.distance_to(runner.hero.global_position) > 700.0:
				hint_targets.append({"position": bell.position, "label": "Bell"})


func _nearest_unfound() -> LostClapper:
	var best: LostClapper
	for clapper in clappers:
		if clapper.is_found:
			continue
		if best == null or runner.hero.position.distance_to(clapper.position) < runner.hero.position.distance_to(best.position):
			best = clapper
	return best


## One short line for the HUD: the objective and how far along it is.
func get_status_text() -> String:
	if complete:
		return "Done"
	match kind:
		&"survive":
			return "Hold out · %d s" % ceili(float(data["seconds"]) - elapsed)
		&"find":
			var line := "Find the lost clappers %d/%d" % [clappers_found, clappers.size()]
			return line + (" · follow the arrow" if _since_progress >= HINT_AFTER_FIND else "")
		&"destroy":
			return "Break the hex totems %d/%d" % [_totems_broken(), totems_total]
		&"hunt":
			if not is_instance_valid(elite):
				return "Marked elite down"
			return "Kill the marked %s · %d%%" % [elite.enemy_name, ceili(100.0 * elite.health / elite.max_health)]
		&"defend":
			if is_instance_valid(bell) and bell.is_defeated:
				return "The bell has fallen · ringing again in %d s" % ceili(bell_lull)
			return "Keep the bell alive · %d s · %d%%" % [ceili(toll_left), ceili(100.0 * bell.health / bell.max_health)]
	return ""


func _totems_broken() -> int:
	var broken := 0
	for totem in totems:
		if not is_instance_valid(totem) or totem.is_defeated:
			broken += 1
	return broken


func _mcp_state() -> Dictionary:
	return {
		"kind": String(kind),
		"complete": complete,
		"elapsed": elapsed,
		"status": get_status_text(),
		"stream_spawned": stream_spawned,
		"paid_xp": paid_xp,
		"clappers_found": clappers_found,
		"clappers": clappers.size(),
		"totems_broken": _totems_broken(),
		"totems": totems_total,
		"toll_left": toll_left,
		"bell_falls": bell_falls,
		"hint": not hint_targets.is_empty(),
	}

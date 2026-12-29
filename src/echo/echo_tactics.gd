class_name EchoTactics
extends RefCounted
## Movement tactics for an AI echo: leave telegraphed circles, sidestep darts, keep
## ranged and support echoes off the enemy crowd and walls, and return a holding
## echo to its post. Pure data in, a direction out: no nodes, no clock, no RNG, so
## the same inputs always give the same trace.
##
## The caller builds one context Dictionary per tick (see `evade`) from enemy
## `get_threat()` data and the room, and owns the instance because it remembers how
## long each threat has been seen, the dart cooldown, and the last direction chosen.

const REACTION_DELAY := 0.25
const DART_COOLDOWN := 1.5
## A dodge keeps its side for this long, so the echo does not flip while a dart passes.
const DART_COMMIT := 0.45
## Circle test points are actor centres; keep this far outside the edge when leaving.
const EXIT_MARGIN := 14.0
## Extra lateral room beyond the dart and the body when sidestepping.
const DART_CLEARANCE := 12.0
## The 36x48 body as a circle that covers its longest half-extent, for dart tests.
const BODY_RADIUS := 24.0
## A dart still counts as a hit this far past the real overlap, so a sidestep that
## stops at the edge of the lane does not stop inside it.
const LANE_MARGIN := 6.0
## A path or exit point must keep the body's centre this far from walls and pillars
## (half the body, less a little slack so sliding along a wall is not "blocked").
const BODY_CLEARANCE := Vector2(16.0, 22.0)
const DIRECTION_COUNT := 24
## Seconds of spare time an interrupter needs before it may stay inside a hex.
const INTERRUPT_SLACK := 0.2
const SAME_DIRECTION_BONUS := 0.18
const ENEMY_CROWD_RADIUS := 130.0
const WALL_LOOKAHEAD := 90.0
const SPACING_RELEASE := 1.15
const GUARD_LEASH := 170.0
const GUARD_ARRIVE := 10.0

var dart_cooldown_left := 0.0
var _circle_age: Dictionary = {}
var _line_age := 0.0
var _last_direction := Vector2.ZERO
var _dodge_direction := Vector2.ZERO
var _dodge_left := 0.0
var _evading_circle := 0
var _spacing_active := false
var _spacing_direction := Vector2.ZERO


## Threat evasion for one tick. Returns {"active": bool, "direction": Vector2,
## "kind": &"circle" | &"dart" | &"", "wait": bool}. `wait` is true when the echo
## should stay put because it is about to interrupt the caster.
##
## Optional `dodge_lines` (false ignores darts) and `dart_cooldown` set the strategy.
##
## Context keys: position, speed, bounds (Rect2), obstacles (Array[Rect2]),
## threats (Array[Dictionary] from `get_threat()`), enemies (Array[Vector2]),
## hero_position, and optionally anchor (Vector2) with anchor_leash (float) to limit
## how far a holding echo may move, interrupt_id (instance id of the caster the echo
## is walking at) and interrupt_eta (seconds until its interrupt would land).
func evade(context: Dictionary, delta: float) -> Dictionary:
	dart_cooldown_left = maxf(dart_cooldown_left - delta, 0.0)
	_dodge_left = maxf(_dodge_left - delta, 0.0)
	var position: Vector2 = context["position"]
	var circles: Array[Dictionary] = []
	var lines: Array[Dictionary] = []
	var seen: Dictionary = {}
	var any_line := false
	var wait := false
	var dodge_lines := bool(context.get("dodge_lines", true))
	var interrupt_id := int(context.get("interrupt_id", 0))
	var interrupt_eta := float(context.get("interrupt_eta", INF))
	for threat: Dictionary in context["threats"]:
		var kind: StringName = threat["kind"]
		if kind == &"circle":
			var center: Vector2 = threat["center"]
			# Keep leaving until clear of the edge by half the exit margin, so one step
			# past the line does not hand control back to a walk that re-enters it.
			if position.distance_to(center) > float(threat["radius"]) + EXIT_MARGIN * 0.5:
				continue
			var id := int(threat["id"])
			seen[id] = true
			_circle_age[id] = float(_circle_age.get(id, 0.0)) + delta
			if (
				bool(threat.get("interruptible", false))
				and id == interrupt_id
				and interrupt_eta <= float(threat["time_left"]) - INTERRUPT_SLACK
			):
				wait = true
				continue
			if float(_circle_age[id]) >= REACTION_DELAY:
				circles.append(threat)
		elif dodge_lines and line_hits(position, threat):
			any_line = true
			lines.append(threat)
	for id: int in _circle_age.keys():
		if not seen.has(id):
			_circle_age.erase(id)
	_line_age = _line_age + delta if any_line else 0.0

	if not circles.is_empty():
		var circle := _most_urgent_circle(circles)
		var choice := _circle_exit(context, circle, true)
		if bool(choice["found"]):
			_evading_circle = int(circle["id"])
			return _result(choice["direction"], &"circle")
		if int(circle["id"]) == _evading_circle:
			var fallback := _circle_exit(context, circle, false)
			if bool(fallback["found"]):
				return _result(fallback["direction"], &"circle")
	else:
		_evading_circle = 0
	if wait:
		return {"active": false, "direction": Vector2.ZERO, "kind": &"", "wait": true}

	if _dodge_left > 0.0 and not lines.is_empty():
		return _result(_dodge_direction, &"dart")
	if not lines.is_empty() and _line_age >= REACTION_DELAY and dart_cooldown_left <= 0.0:
		var dodge := _dart_sidestep(context, lines)
		if bool(dodge["found"]):
			dart_cooldown_left = float(context.get("dart_cooldown", DART_COOLDOWN))
			_dodge_left = DART_COMMIT
			_dodge_direction = dodge["direction"]
			return _result(_dodge_direction, &"dart")
	if _dodge_left <= 0.0:
		_dodge_direction = Vector2.ZERO
	_last_direction = Vector2.ZERO
	return {"active": false, "direction": Vector2.ZERO, "kind": &"", "wait": false}


func _result(direction: Vector2, kind: StringName) -> Dictionary:
	_last_direction = direction
	return {"active": true, "direction": direction, "kind": kind, "wait": false}


static func _most_urgent_circle(circles: Array[Dictionary]) -> Dictionary:
	var best := circles[0]
	for circle in circles:
		if float(circle["time_left"]) < float(best["time_left"]):
			best = circle
	return best


## Cheapest reachable way out of one circle. With `require_time` the exit must be
## reachable before the circle resolves.
func _circle_exit(context: Dictionary, circle: Dictionary, require_time: bool) -> Dictionary:
	var position: Vector2 = context["position"]
	var speed: float = context["speed"]
	var center: Vector2 = circle["center"]
	var radius := float(circle["radius"]) + EXIT_MARGIN
	var time_left := float(circle["time_left"])
	var best_cost := INF
	var best_direction := Vector2.ZERO
	for index in DIRECTION_COUNT:
		var direction := Vector2.from_angle(TAU * float(index) / float(DIRECTION_COUNT))
		var exit_distance := circle_exit_distance(position, direction, center, radius)
		var exit_time := exit_distance / speed
		if require_time and exit_time > time_left - 0.02:
			continue
		var path := _free_distance(context, position, direction, exit_distance)
		if path < exit_distance:
			continue
		var end := position + direction * exit_distance
		var cost := exit_time + _endpoint_cost(context, end, circle)
		if _last_direction != Vector2.ZERO and direction.dot(_last_direction) > 0.95:
			cost -= SAME_DIRECTION_BONUS
		if cost < best_cost - 0.0001:
			best_cost = cost
			best_direction = direction
	return {"found": best_direction != Vector2.ZERO, "direction": best_direction}


## Where the echo would stand if it left now, as a cost in seconds-equivalents:
## inside another circle or a dart lane is bad, so are walls and the enemy crowd.
func _endpoint_cost(context: Dictionary, end: Vector2, ignore: Dictionary) -> float:
	var cost := 0.0
	var ignore_id := int(ignore.get("id", -1))
	for threat: Dictionary in context["threats"]:
		if threat["kind"] == &"circle":
			if int(threat["id"]) == ignore_id:
				continue
			if end.distance_to(threat["center"]) <= float(threat["radius"]) + 8.0:
				cost += 4.0
		elif line_hits(end, threat):
			cost += 1.0
	for enemy: Vector2 in context["enemies"]:
		var gap := end.distance_to(enemy)
		if gap < ENEMY_CROWD_RADIUS:
			cost += (1.0 - gap / ENEMY_CROWD_RADIUS) * 0.6
	var bounds: Rect2 = context["bounds"]
	var margin := minf(
		minf(end.x - bounds.position.x, bounds.end.x - end.x),
		minf(end.y - bounds.position.y, bounds.end.y - end.y)
	)
	if margin < 70.0:
		cost += (1.0 - maxf(margin, 0.0) / 70.0) * 0.4
	var hero: Vector2 = context.get("hero_position", end)
	cost += end.distance_to(hero) * 0.0008
	if context.has("anchor"):
		var anchor: Vector2 = context["anchor"]
		var leash := float(context.get("anchor_leash", GUARD_LEASH))
		if end.distance_to(anchor) > leash:
			cost += 2.0 + (end.distance_to(anchor) - leash) * 0.01
	return cost


## The quickest sideways step that clears every dart lane that would hit.
func _dart_sidestep(context: Dictionary, lines: Array[Dictionary]) -> Dictionary:
	var position: Vector2 = context["position"]
	var speed: float = context["speed"]
	var soonest := INF
	for line in lines:
		soonest = minf(soonest, line_arrival(position, line))
	var best_cost := INF
	var best_direction := Vector2.ZERO
	for index in DIRECTION_COUNT:
		var direction := Vector2.from_angle(TAU * float(index) / float(DIRECTION_COUNT))
		var clear_distance := 0.0
		for line in lines:
			clear_distance = maxf(clear_distance, line_clear_distance(position, direction, line))
		if clear_distance == INF:
			continue
		var clear_time := clear_distance / speed
		# A dart that arrives before the step finishes still hits; give up on those.
		if clear_time > soonest + 0.02:
			continue
		if _free_distance(context, position, direction, clear_distance) < clear_distance:
			continue
		var end := position + direction * clear_distance
		var cost := clear_time + _endpoint_cost(context, end, {})
		if _dodge_direction != Vector2.ZERO and direction.dot(_dodge_direction) > 0.95:
			cost -= SAME_DIRECTION_BONUS
		if cost < best_cost - 0.0001:
			best_cost = cost
			best_direction = direction
	return {"found": best_direction != Vector2.ZERO, "direction": best_direction}


## Slides `velocity_direction` along any active circle instead of into it, and
## returns it unchanged otherwise. `lookahead` is how far ahead one step is tested.
## Circles the echo is already inside are left to `evade`. A circle whose caster
## the echo is about to interrupt (`allow_id`) does not block.
static func avoid_circles(
	position: Vector2,
	velocity_direction: Vector2,
	threats: Array,
	allow_id: int = 0,
	lookahead: float = 14.0
) -> Dictionary:
	var direction := velocity_direction
	var changed := false
	if direction == Vector2.ZERO:
		return {"direction": direction, "changed": false}
	for threat: Dictionary in threats:
		if threat["kind"] != &"circle" or int(threat["id"]) == allow_id:
			continue
		var center: Vector2 = threat["center"]
		var edge := float(threat["radius"]) + EXIT_MARGIN * 0.5
		var offset := position - center
		var distance := offset.length()
		if distance <= float(threat["radius"]):
			continue
		if (position + direction * lookahead).distance_to(center) >= edge:
			continue
		if distance > edge + lookahead * 2.0:
			continue
		var outward := offset.normalized() if distance > 0.0 else Vector2.RIGHT
		var inward_part := direction.dot(outward)
		if inward_part >= 0.0:
			continue
		direction -= outward * inward_part
		changed = true
		if direction.length() < 0.2:
			direction = Vector2.ZERO
			break
		direction = direction.normalized()
	return {"direction": direction, "changed": changed}


## Spacing for ranged and support echoes. Every enemy inside `radius` pushes the
## echo away, nearer ones harder; `toward` pulls it back to the hero's side. Returns
## {"pressure": float, "direction": Vector2}; pressure 0 means nobody is close.
## Directions that run into a wall or pillar lose to ones that slide along it or
## turn into the room, so a cornered echo gets out instead of backing into the wall.
func spacing(context: Dictionary, radius: float, toward: Vector2, toward_weight: float) -> Dictionary:
	var position: Vector2 = context["position"]
	var push := Vector2.ZERO
	var pressure := 0.0
	for enemy: Vector2 in context["enemies"]:
		var offset := position - enemy
		var distance := offset.length()
		if distance >= radius:
			continue
		var weight := 1.0 - distance / radius
		pressure += weight
		push += (offset / distance if distance > 0.001 else Vector2.RIGHT) * weight
	if pressure <= 0.0:
		return {"pressure": 0.0, "direction": Vector2.ZERO}
	var desired := push.normalized()
	if toward_weight > 0.0 and toward != Vector2.ZERO:
		desired = (desired + toward.normalized() * toward_weight).normalized()
	return {"pressure": pressure, "direction": _slide_direction(context, desired, position)}


## A wall-aware step toward `desired` (a unit vector): slides along walls and pillars
## and turns into the room instead of pressing into them.
func steer(context: Dictionary, desired: Vector2) -> Vector2:
	return _slide_direction(context, desired.normalized(), context["position"])


## Picks the free direction closest to `desired`: candidates near it that would hit a
## wall within WALL_LOOKAHEAD lose score, and near a wall the room's centre is
## preferred so the echo turns inward in a corner.
func _slide_direction(context: Dictionary, desired: Vector2, position: Vector2) -> Vector2:
	var bounds: Rect2 = context["bounds"]
	var inward := (bounds.get_center() - position).normalized()
	var best_score := -INF
	var best := Vector2.ZERO
	for index in DIRECTION_COUNT:
		var direction := Vector2.from_angle(TAU * float(index) / float(DIRECTION_COUNT))
		var free := _free_distance(context, position, direction, WALL_LOOKAHEAD)
		var score := direction.dot(desired)
		if free < WALL_LOOKAHEAD:
			score -= (1.0 - free / WALL_LOOKAHEAD) * 1.6
		if free < 24.0:
			score -= 3.0
		score += 0.15 * direction.dot(inward) * _wall_nearness(bounds, position)
		if context.has("leash_center"):
			var leash_center: Vector2 = context["leash_center"]
			var leash := float(context["leash"])
			if (position + direction * 40.0).distance_to(leash_center) > leash:
				score -= 0.8
		if _spacing_direction != Vector2.ZERO and direction.dot(_spacing_direction) > 0.95:
			score += SAME_DIRECTION_BONUS
		if score > best_score + 0.0001:
			best_score = score
			best = direction
	_spacing_direction = best
	return best


## 0 in open floor, up to 1 hard against a wall.
static func _wall_nearness(bounds: Rect2, position: Vector2) -> float:
	var margin := minf(
		minf(position.x - bounds.position.x, bounds.end.x - position.x),
		minf(position.y - bounds.position.y, bounds.end.y - position.y)
	)
	return clampf(1.0 - margin / 140.0, 0.0, 1.0)


## Spacing with release hysteresis: once pushed, keep backing off until the nearest
## enemy is `SPACING_RELEASE` times the trigger distance away.
func should_space(nearest_enemy_distance: float, trigger_distance: float) -> bool:
	var limit := trigger_distance * (SPACING_RELEASE if _spacing_active else 1.0)
	_spacing_active = nearest_enemy_distance < limit
	if not _spacing_active:
		_spacing_direction = Vector2.ZERO
	return _spacing_active


# --- geometry -------------------------------------------------------------------


## Distance along `direction` from `position` until it leaves the circle at `radius`.
static func circle_exit_distance(
	position: Vector2, direction: Vector2, center: Vector2, radius: float
) -> float:
	var offset := position - center
	var b := offset.dot(direction)
	var c := offset.length_squared() - radius * radius
	if c >= 0.0:
		return 0.0
	return -b + sqrt(maxf(b * b - c, 0.0))


## Whether a line threat (dart in flight or locked aim) would hit a body at `position`.
static func line_hits(position: Vector2, line: Dictionary, margin: float = LANE_MARGIN) -> bool:
	var origin: Vector2 = line["origin"]
	var direction: Vector2 = line["direction"]
	var offset := position - origin
	var along := offset.dot(direction)
	var length := float(line["length"])
	if along < -BODY_RADIUS or along > length + BODY_RADIUS:
		return false
	return absf(direction.cross(offset)) < float(line["radius"]) + BODY_RADIUS + margin


## Seconds until a line threat reaches `position`.
static func line_arrival(position: Vector2, line: Dictionary) -> float:
	var origin: Vector2 = line["origin"]
	var direction: Vector2 = line["direction"]
	var along := maxf((position - origin).dot(direction) - BODY_RADIUS, 0.0)
	return float(line["delay"]) + along / float(line["speed"])


## Distance to walk along `direction` until `position` is out of the line's lane by
## the clearance, or INF when that direction never clears it.
static func line_clear_distance(position: Vector2, direction: Vector2, line: Dictionary) -> float:
	var line_direction: Vector2 = line["direction"]
	var origin: Vector2 = line["origin"]
	var lateral := line_direction.cross(position - origin)
	var needed := float(line["radius"]) + BODY_RADIUS + DART_CLEARANCE
	if absf(lateral) >= needed:
		return 0.0
	var rate := line_direction.cross(direction)
	if absf(rate) < 0.05:
		return INF
	var best := INF
	for side in [-1.0, 1.0]:
		var t: float = (needed * side - lateral) / rate
		if t >= 0.0 and t < best:
			best = t
	return best


## How far the body can travel from `position` along `direction` (up to `limit`)
## before touching a pillar or the room's walls.
func _free_distance(context: Dictionary, position: Vector2, direction: Vector2, limit: float) -> float:
	return free_distance(position, direction, limit, context["bounds"], context["obstacles"])


static func free_distance(
	position: Vector2, direction: Vector2, limit: float, bounds: Rect2, obstacles: Array
) -> float:
	var inner := bounds.grow_individual(
		-BODY_CLEARANCE.x, -BODY_CLEARANCE.y, -BODY_CLEARANCE.x, -BODY_CLEARANCE.y
	)
	var best := limit
	best = minf(best, _distance_to_leave(position, direction, inner))
	for obstacle: Rect2 in obstacles:
		var inflated := obstacle.grow_individual(
			BODY_CLEARANCE.x, BODY_CLEARANCE.y, BODY_CLEARANCE.x, BODY_CLEARANCE.y
		)
		best = minf(best, _distance_to_enter(position, direction, inflated))
	return best


static func _distance_to_leave(position: Vector2, direction: Vector2, rect: Rect2) -> float:
	var best := INF
	for axis in 2:
		var d: float = direction[axis]
		if absf(d) < 0.000001:
			continue
		var edge: float = rect.end[axis] if d > 0.0 else rect.position[axis]
		best = minf(best, maxf((edge - position[axis]) / d, 0.0))
	return best


static func _distance_to_enter(position: Vector2, direction: Vector2, rect: Rect2) -> float:
	var t_min := -INF
	var t_max := INF
	for axis in 2:
		var d: float = direction[axis]
		var low: float = rect.position[axis]
		var high: float = rect.end[axis]
		var p: float = position[axis]
		if absf(d) < 0.000001:
			if p <= low or p >= high:
				return INF
			continue
		var t1 := (low - p) / d
		var t2 := (high - p) / d
		t_min = maxf(t_min, minf(t1, t2))
		t_max = minf(t_max, maxf(t1, t2))
	if t_max <= t_min or t_max <= 0.0:
		return INF
	return maxf(t_min, 0.0)

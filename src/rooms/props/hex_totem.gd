class_name HexTotem
extends EnemyActor
## The `destroy` objective's prop: a stationary enemy that every attack and spell
## can hit. Every few seconds it marks a ring on the ground and then hexes whoever
## stands in it, so the party has to keep moving while it breaks the totem.

const PULSE_INTERVAL := 7.0
const WARNING_SECONDS := 1.6
const PULSE_RADIUS := 120.0
const PULSE_DAMAGE := 22.0
const PULSE_COLOR := Color("c2409a")
const BAR_SIZE := Vector2(48.0, 6.0)
const BAR_OFFSET := Vector2(-24.0, -52.0)

var telegraph: Telegraph
var pulse_left := PULSE_INTERVAL
var warning_left := 0.0


func _ready() -> void:
	super()
	add_to_group(CameraDistance.REDRAW_GROUP)
	telegraph = Telegraph.new()
	add_child(telegraph)
	move_child(telegraph, 0)
	telegraph.clear()


func _physics_process(delta: float) -> void:
	if _advance_spawn_grace(delta):
		return
	if warning_left > 0.0:
		warning_left = maxf(warning_left - delta, 0.0)
		telegraph.set_progress(1.0 - warning_left / WARNING_SECONDS, warning_left <= 0.1)
		if warning_left <= 0.0:
			_pulse()
		return
	pulse_left -= delta
	if pulse_left <= 0.0:
		warning_left = WARNING_SECONDS
		telegraph.show_area(PULSE_RADIUS, PULSE_COLOR, true)


func _pulse() -> void:
	telegraph.clear()
	pulse_left = PULSE_INTERVAL
	for actor_node in get_tree().get_nodes_in_group(&"friendly_actors"):
		var actor := actor_node as Node2D
		if (
			actor == null
			or actor.is_queued_for_deletion()
			or bool(actor.get("is_defeated"))
			or global_position.distance_to(actor.global_position) > PULSE_RADIUS
		):
			continue
		_deal_damage(actor, PULSE_DAMAGE)


func get_threat() -> Dictionary:
	if warning_left <= 0.0 or spawn_grace > 0.0:
		return {}
	return {
		"kind": &"circle",
		"id": get_instance_id(),
		"center": global_position,
		"radius": PULSE_RADIUS,
		"time_left": warning_left + get_freeze_left(),
		"damage": PULSE_DAMAGE,
		"interruptible": false,
		"source_position": global_position,
	}


func _on_damaged(amount: float, interrupts: bool) -> void:
	super(amount, interrupts)
	queue_redraw()


## A bar, because the party needs to see how close it is to done.
func _draw() -> void:
	var fraction := clampf(health / max_health, 0.0, 1.0)
	CameraDistance.draw_at(self, Vector2(0.0, BAR_OFFSET.y + BAR_SIZE.y))
	var corner := Vector2(BAR_OFFSET.x, -BAR_SIZE.y)
	draw_rect(Rect2(corner, BAR_SIZE), Color("17172d"))
	draw_rect(Rect2(corner + Vector2.ONE, (BAR_SIZE - Vector2(2, 2)) * Vector2(fraction, 1.0)), Color("e64345"))
	draw_rect(Rect2(corner, BAR_SIZE), Color("17172d"), false, 1.0)
	draw_set_transform(Vector2.ZERO)


func _mcp_state() -> Dictionary:
	var state := super()
	state["state"] = "warning" if warning_left > 0.0 else state["state"]
	return state

class_name TrainingDummy
extends EnemyActor
## A post in the hub. It takes every attack and spell, shows each hit and a rolling
## damage per second, and never falls: no XP, no drop, no kill.

const WINDOW := 5.0
const MIN_SPAN := 1.0

var total_damage := 0.0
var hit_count := 0
var last_damage := 0.0
var _clock := 0.0
## {time, amount} for each hit inside the window.
var _recent: Array[Vector2] = []
var _readout: Label


func _ready() -> void:
	super()
	move_speed = 0.0
	contact_damage = 0.0
	_readout = Label.new()
	_readout.theme_type_variation = &"Caption"
	_readout.add_theme_font_size_override(&"font_size", 15)
	_readout.add_theme_color_override(&"font_outline_color", Color("101226"))
	_readout.add_theme_constant_override(&"outline_size", 5)
	_readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_readout.position = Vector2(-90.0, -82.0)
	_readout.size = Vector2(180.0, 40.0)
	_readout.z_index = 5
	add_child(_readout)
	_refresh_readout()


## The dummy stands still: only the frost from a spell and its own clock run.
func _physics_process(delta: float) -> void:
	_clock += delta
	_advance_freeze(delta)
	var before := _recent.size()
	while not _recent.is_empty() and _clock - _recent[0].x > WINDOW:
		_recent.pop_front()
	if before != _recent.size() or not _recent.is_empty():
		_refresh_readout()


func take_damage(amount: float, _interrupts := false, _hit_direction := Vector2.ZERO) -> void:
	if amount <= 0.0:
		return
	total_damage += amount
	hit_count += 1
	last_damage = amount
	_recent.append(Vector2(_clock, amount))
	HitEffect.spawn(self, false)
	sprite.flash()
	var scene := get_tree().current_scene
	if scene != null:
		DamageNumber.spawn(scene, global_position, amount, hit_count)
	_refresh_readout()


## Damage inside the last few seconds, per second. A lone hit counts as one second.
func get_dps() -> float:
	if _recent.is_empty():
		return 0.0
	var sum := 0.0
	for hit in _recent:
		sum += hit.y
	return sum / clampf(_clock - _recent[0].x, MIN_SPAN, WINDOW)


func reset_counter() -> void:
	total_damage = 0.0
	hit_count = 0
	last_damage = 0.0
	_recent.clear()
	_refresh_readout()


func _refresh_readout() -> void:
	if _readout == null:
		return
	_readout.text = "%.0f damage / s\n%d hits · %d total" % [get_dps(), hit_count, roundi(total_damage)]


func _mcp_state() -> Dictionary:
	var state := super()
	state["dps"] = get_dps()
	state["total_damage"] = total_damage
	state["hit_count"] = hit_count
	return state

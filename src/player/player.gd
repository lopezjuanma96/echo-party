extends HeroActor


## Spell keys by slot. Holding one aims the spell, releasing it casts.
const SPELL_ACTIONS: Array[StringName] = [&"spell_1", &"spell_2", &"spell_3", &"spell_4"]
const ATTACK_ACTIONS: Array[StringName] = [&"basic_attack", &"secondary_attack"]

@export var move_speed := 260.0
@export var dodge_speed := 720.0
@export var dodge_duration := 0.18
@export var dodge_cooldown := 0.55
@onready var body: Polygon2D = $Body
@onready var facing_marker: Polygon2D = $FacingMarker

var facing := Vector2.DOWN
var dodge_direction := Vector2.ZERO
var dodge_time_left := 0.0
var dodge_cooldown_left := 0.0
var suppress_combat_input := false
## The slot being aimed (key held, spell not cast yet), or -1.
var targeting_slot := -1
## Tests and replays set this to aim attacks and spells without a mouse.
var spell_aim_override: Variant = null
## A slot whose self-centred spell cast on press and still shows its radius while held.
var _held_preview_slot := -1
## An attack button cancelled a spell: it stays quiet until it is let go.
var _blocked_attacks: Dictionary = {}
var _preview: SpellPreview


func _process(delta: float) -> void:
	super(delta)
	if sprite != null and sprite.visible:
		if dodge_time_left > 0.0:
			sprite.roll(dodge_direction, 1.0 - dodge_time_left / dodge_duration)
		sprite.modulate = Color(1.25, 1.55, 1.8, 0.8) if dodge_time_left > 0.0 else Color.WHITE
		facing_marker.position = facing * 22.0
		facing_marker.rotation = facing.angle() + PI / 2.0
		facing_marker.color = Color("3467d6")


func _physics_process(delta: float) -> void:
	tick_combat(delta)
	dodge_cooldown_left = maxf(dodge_cooldown_left - delta, 0.0)
	_update_aim()

	if dodge_time_left > 0.0:
		dodge_time_left -= delta
		velocity = dodge_direction * dodge_speed
		body.color = Color("65a0ff")
	else:
		body.color = Color("1a61f2")
		var input_direction := Input.get_vector(
			&"move_left", &"move_right", &"move_up", &"move_down"
		)
		if not input_direction.is_zero_approx():
			facing = input_direction.normalized()
			facing_marker.rotation = facing.angle() + PI / 2.0

		if Input.is_action_just_pressed(&"dodge") and dodge_cooldown_left <= 0.0:
			_start_dodge(input_direction)
		else:
			velocity = input_direction * move_speed

	move_and_slide()

	if not suppress_combat_input:
		_update_spell_input()
	if not suppress_combat_input and dodge_time_left <= 0.0 and targeting_slot < 0:
		# Holding a button repeats its attack each time it comes off cooldown.
		# A click pressed and released between two ticks still counts once.
		for slot in ATTACK_ACTIONS.size():
			var action := ATTACK_ACTIONS[slot]
			if _blocked_attacks.has(action):
				continue
			if Input.is_action_pressed(action) or Input.is_action_just_pressed(action):
				attack_slot(slot)
		if Input.is_action_just_pressed(&"use_item"):
			use_item()
	# Last, so a cancelling click that is already over does not attack this tick.
	for action in ATTACK_ACTIONS:
		if _blocked_attacks.has(action) and not Input.is_action_pressed(action):
			_blocked_attacks.erase(action)
	if suppress_combat_input and not _is_combat_input_pressed():
		suppress_combat_input = false


func _start_dodge(input_direction: Vector2) -> void:
	dodge_direction = facing if input_direction.is_zero_approx() else input_direction.normalized()
	dodge_time_left = dodge_duration
	dodge_cooldown_left = dodge_cooldown
	velocity = dodge_direction * dodge_speed


func _update_aim() -> void:
	set_aim_direction(get_spell_aim() - global_position)


func suppress_combat_input_until_released() -> void:
	suppress_combat_input = true
	cancel_spell_targeting()


func get_spell_aim() -> Vector2:
	return spell_aim_override if spell_aim_override is Vector2 else get_global_mouse_position()


func is_targeting_slot(slot: int) -> bool:
	return targeting_slot == slot


## Press shows the range and area under the cursor; release casts there.
func _update_spell_input() -> void:
	for slot in SPELL_ACTIONS.size():
		var action := SPELL_ACTIONS[slot]
		if Input.is_action_just_pressed(action):
			begin_spell_targeting(slot)
		if Input.is_action_just_released(action):
			if targeting_slot == slot:
				release_spell_targeting()
			if _held_preview_slot == slot:
				_clear_held_preview()
	if targeting_slot >= 0 and not Input.is_action_pressed(SPELL_ACTIONS[targeting_slot]):
		release_spell_targeting()
	if _held_preview_slot >= 0 and not Input.is_action_pressed(SPELL_ACTIONS[_held_preview_slot]):
		_clear_held_preview()
	if targeting_slot >= 0:
		_show_spell_preview(get_spell(targeting_slot), get_spell_aim())


## Starts aiming a slot. A spell that targets you or your surroundings casts at once
## and only keeps showing its radius while the key is held.
func begin_spell_targeting(slot: int) -> bool:
	cancel_spell_targeting()
	var spell := get_spell(slot)
	if spell == null or is_defeated:
		return false
	var left := get_spell_cooldown_left(spell.id)
	if left > 0.0:
		spell_feedback.emit("%s — %.1fs" % [spell.display_name, left])
		return false
	if spell.is_aimed():
		targeting_slot = slot
		_show_spell_preview(spell, get_spell_aim())
		return true
	cast_spell(spell.id)
	_held_preview_slot = slot
	_show_spell_preview(spell, null)
	return true


## Casts the aimed spell where the cursor is now. False, with the reason said and
## nothing spent, when that is not a valid cast.
func release_spell_targeting() -> bool:
	if targeting_slot < 0:
		return false
	var spell := get_spell(targeting_slot)
	targeting_slot = -1
	_hide_spell_preview()
	if spell == null:
		return false
	return cast_spell(spell.id, get_spell_aim())


## Drops the aim without casting or spending. The cancelling input is not an attack.
func cancel_spell_targeting() -> void:
	if targeting_slot >= 0:
		targeting_slot = -1
	_clear_held_preview()
	_hide_spell_preview()


func _clear_held_preview() -> void:
	_held_preview_slot = -1
	if targeting_slot < 0:
		_hide_spell_preview()


func _show_spell_preview(spell: SpellDefinition, aim: Variant) -> void:
	if spell == null:
		return
	if _preview == null:
		_preview = SpellPreview.new()
		add_child(_preview)
	var resolution := SpellCasting.resolve(self, spell, aim)
	var valid := bool(resolution["valid"])
	_preview.clear()
	if spell.cast_range > 0.0:
		_preview.show_range(global_position, spell.cast_range)
	if spell.radius > 0.0:
		_preview.show_area(resolution["point"], spell.radius, valid)
	var target := resolution["target"] as Node2D
	if target != null and spell.targeting in [SpellDefinition.TARGET_FRIEND, SpellDefinition.TARGET_ENEMY]:
		_preview.show_target(target, valid)


func _hide_spell_preview() -> void:
	if _preview != null:
		_preview.clear()


## Right click or Esc while aiming cancels. The same input must not also attack
## (right click) or open the pause menu (Esc), so it is consumed here, before the
## scene's own handlers see it.
func _unhandled_input(event: InputEvent) -> void:
	if targeting_slot < 0:
		return
	var cancelled := false
	if event.is_action_pressed(&"secondary_attack"):
		_blocked_attacks[&"secondary_attack"] = true
		cancelled = true
	elif event.is_action_pressed(&"pause"):
		cancelled = true
	elif event.is_action_pressed(&"basic_attack"):
		_blocked_attacks[&"basic_attack"] = true
		get_viewport().set_input_as_handled()
		return
	if cancelled:
		cancel_spell_targeting()
		get_viewport().set_input_as_handled()


func _is_combat_input_pressed() -> bool:
	return (
		Input.is_action_pressed(&"basic_attack")
		or Input.is_action_pressed(&"secondary_attack")
		or Input.is_action_pressed(&"use_item")
		or SPELL_ACTIONS.any(func(action: StringName) -> bool: return Input.is_action_pressed(action))
	)


func take_damage(amount: float) -> void:
	if dodge_time_left > 0.0:
		return
	super(amount)


func reset_for_new_run(spawn_position: Vector2) -> void:
	max_health = HeroProgression.BASE_MAX_HEALTH
	attack_damage = HeroProgression.BASE_ATTACK_DAMAGE
	job_id = HeroProgression.JOB_NOVICE
	weapon_loadout = WeaponCatalog.get_loadout(HeroProgression.JOB_NOVICE)
	selected_weapon_id = weapon_loadout[0]
	attack_cooldowns.clear()
	attack_cooldowns[selected_weapon_id] = 0.0
	spell_cooldowns.clear()
	spell_level = 1
	cancel_spell_targeting()
	_blocked_attacks.clear()
	facing = Vector2.DOWN
	dodge_direction = Vector2.ZERO
	dodge_time_left = 0.0
	dodge_cooldown_left = 0.0
	suppress_combat_input = false
	set_aim_direction(Vector2.RIGHT)
	reset_actor(spawn_position, true)
	weapon_changed.emit(selected_weapon_id)


func _mcp_state() -> Dictionary:
	return {
		"pos_x": global_position.x,
		"pos_y": global_position.y,
		"health": health,
		"max_health": max_health,
		"job_id": String(job_id),
		"weapon_id": String(selected_weapon_id),
		"weapon_loadout": Array(weapon_loadout).map(func(id: StringName) -> String: return String(id)),
		"weapon_cooldown_left": float(attack_cooldowns.get(selected_weapon_id, 0.0)),
		"spells": Array(get_spell_slots()).map(func(id: StringName) -> String: return String(id)),
		"spell_cooldowns": spell_cooldowns.duplicate(),
		"targeting_slot": targeting_slot,
		"total_healing_done": total_healing_done,
		"dodge_time_left": dodge_time_left,
		"dodge_cooldown_left": dodge_cooldown_left,
		"is_defeated": is_defeated,
	}

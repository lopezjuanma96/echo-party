class_name ClickCasting
extends RefCounted
## Casting by clicking: a spell key arms the spell, the attack button casts it where the
## aim is, the second attack button (or Pause, or the same key) cancels. Spells that
## centre on the hero cast on the press. `Player` calls `update` once per physics tick
## in place of its hold-to-aim input when the Pause setting is Click.

## A spell key pressed this close to the end of its cooldown waits for it.
const BUFFER := 0.15

## The slot waiting for its cooldown to end, or -1.
var buffered_slot := -1


func update(hero: Node) -> void:
	if hero.is_defeated:
		hero.disarm()
		return
	if hero.targeting_slot >= 0 and hero.get_spell(hero.targeting_slot) == null:
		hero.cancel_spell_targeting()
	for slot in hero.SPELL_ACTIONS.size():
		if Input.is_action_just_pressed(hero.SPELL_ACTIONS[slot]):
			_press(hero, slot)
	_release_buffer(hero)
	if hero._held_preview_slot >= 0 and not Input.is_action_pressed(hero.SPELL_ACTIONS[hero._held_preview_slot]):
		hero._clear_held_preview()
	if hero.targeting_slot < 0:
		return
	if Input.is_action_just_pressed(&"secondary_attack"):
		hero.block_attack(&"secondary_attack")
		hero.cancel_spell_targeting()
		hero.clear_input_buffer()
	elif Input.is_action_just_pressed(&"basic_attack"):
		_confirm(hero)
	if hero.targeting_slot >= 0:
		hero._show_spell_preview(hero.get_spell(hero.targeting_slot), hero.get_spell_aim())


func _press(hero: Node, slot: int) -> void:
	var spell: SpellDefinition = hero.get_spell(slot)
	if spell == null:
		return
	if buffered_slot != slot:
		buffered_slot = -1
	if hero.targeting_slot == slot:
		hero.cancel_spell_targeting()
		return
	var left: float = hero.get_spell_cooldown_left(spell.id)
	if left > BUFFER:
		hero.spell_feedback.emit("%s — %.1fs" % [spell.display_name, left])
	elif left > 0.0:
		buffered_slot = slot
	else:
		_arm(hero, slot)


func _release_buffer(hero: Node) -> void:
	if buffered_slot < 0:
		return
	var spell: SpellDefinition = hero.get_spell(buffered_slot)
	if spell == null:
		buffered_slot = -1
	elif hero.get_spell_cooldown_left(spell.id) <= 0.0:
		var slot := buffered_slot
		buffered_slot = -1
		_arm(hero, slot)


## An aimed spell is armed and the attack buttons wait for a fresh press. One that
## centres on the hero casts now and leaves any armed spell as it is.
func _arm(hero: Node, slot: int) -> void:
	var spell: SpellDefinition = hero.get_spell(slot)
	if spell.is_aimed():
		hero.begin_spell_targeting(slot)
		hero.block_held_attacks()
	elif hero.cast_spell(spell.id):
		hero._held_preview_slot = slot
		hero._show_spell_preview(spell, null)


## The click that casts is never an attack. A refusal says why and keeps the spell armed.
func _confirm(hero: Node) -> void:
	hero.block_attack(&"basic_attack")
	var spell: SpellDefinition = hero.get_spell(hero.targeting_slot)
	if spell == null or hero.cast_spell(spell.id, hero.get_spell_aim()):
		hero.cancel_spell_targeting()

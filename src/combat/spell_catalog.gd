class_name SpellCatalog
extends RefCounted
## Every spell by stable ID. Jobs grant them by level through JobCatalog.

const SPELLS := {
	&"mend": preload("res://src/combat/spells/mend.tres"),
	&"sanctuary": preload("res://src/combat/spells/sanctuary.tres"),
	&"guard": preload("res://src/combat/spells/guard.tres"),
	&"shield_bash": preload("res://src/combat/spells/shield_bash.tres"),
	&"frost_ring": preload("res://src/combat/spells/frost_ring.tres"),
	&"meteor": preload("res://src/combat/spells/meteor.tres"),
}


static func get_spell(spell_id: StringName) -> SpellDefinition:
	return SPELLS.get(spell_id)


static func get_display_name(spell_id: StringName) -> String:
	var spell := get_spell(spell_id)
	return spell.display_name if spell != null else String(spell_id)

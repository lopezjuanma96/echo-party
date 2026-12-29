class_name FieldDropCatalog
extends RefCounted


const EMBER_HEART: FieldDropDefinition = preload("res://src/loot/drops/ember_heart.tres")
const FROST_BELL: FieldDropDefinition = preload("res://src/loot/drops/frost_bell.tres")

## Roll order. A kill tries each in turn, so a later drop only happens when the
## earlier ones did not: 12% heart, else 2% bell.
const ORDER: Array[StringName] = [&"ember_heart", &"frost_bell"]
const DROPS := {
	&"ember_heart": EMBER_HEART,
	&"frost_bell": FROST_BELL,
}


static func get_drop(drop_id: StringName) -> FieldDropDefinition:
	return DROPS.get(drop_id)

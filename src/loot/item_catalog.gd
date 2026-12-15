class_name ItemCatalog
extends RefCounted


const CLAPPER_CHARM: ItemDefinition = preload("res://src/loot/items/clapper_charm.tres")

const SALVE_KNOT: ItemDefinition = preload("res://src/loot/items/salve_knot.tres")
const SPLINTER_BEAD: ItemDefinition = preload("res://src/loot/items/splinter_bead.tres")

const ITEMS := {
	&"clapper_charm": CLAPPER_CHARM,
	&"salve_knot": SALVE_KNOT,
	&"splinter_bead": SPLINTER_BEAD,
}


static func get_item(item_id: StringName) -> ItemDefinition:
	return ITEMS.get(item_id)


static func get_display_name(item_id: StringName) -> String:
	var item := get_item(item_id)
	return item.display_name if item != null else String(item_id)

class_name ItemCatalog
extends RefCounted


const CLAPPER_CHARM: ItemDefinition = preload("res://src/loot/items/clapper_charm.tres")

const ITEMS := {
	&"clapper_charm": CLAPPER_CHARM,
}


static func get_item(item_id: StringName) -> ItemDefinition:
	return ITEMS.get(item_id)


static func get_display_name(item_id: StringName) -> String:
	var item := get_item(item_id)
	return item.display_name if item != null else String(item_id)

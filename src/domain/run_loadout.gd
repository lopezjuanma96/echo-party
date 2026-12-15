class_name RunLoadout
extends RefCounted
## The two run-only loot slots. Run state like XP or cooldowns: never part of a
## HeroRecord or the save document.


var charm_id := &""
var item_id := &""


## Puts an item in its slot, destroying whatever was there.
func take(new_item_id: StringName) -> bool:
	var item := ItemCatalog.get_item(new_item_id)
	if item == null:
		return false
	if item.kind == ItemDefinition.Kind.CHARM:
		charm_id = new_item_id
	else:
		item_id = new_item_id
	return true


## Empties the consumable slot and returns what it held.
func spend_item() -> StringName:
	var spent := item_id
	item_id = &""
	return spent


func clear() -> void:
	charm_id = &""
	item_id = &""

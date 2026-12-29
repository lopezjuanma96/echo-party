class_name FieldDropDefinition
extends Resource
## One instant-use drop left by a killed enemy. `id` is a stable content ID;
## numbers live in the .tres. Field drops are separate from `ItemDefinition`: they
## never enter a loadout and are used by walking over them.


@export var id: StringName
@export var display_name: String
## One line for the controls guide and the MCP state.
@export var summary: String
## Shown where the drop is collected.
@export var callout: String
## Chance of this drop on a kill that no earlier drop in the catalog order took.
@export var chance := 0.0
## Share of maximum health restored to the hero and each living echo, or 0.
@export var heal_fraction := 0.0
## Seconds every living enemy is frozen, or 0.
@export var freeze_seconds := 0.0

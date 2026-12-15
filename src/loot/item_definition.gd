class_name ItemDefinition
extends Resource
## One run-only item. `id` is a stable content ID; numbers live in the .tres.


enum Kind { CHARM, CONSUMABLE }

@export var id: StringName
@export var display_name: String
## One word for tight spaces, such as the Trial panel chips.
@export var short_name: String
@export var kind: Kind = Kind.CHARM
## One line shown on the pickup.
@export var summary: String
## The Trial need this item helps with, or empty. It never counts as covering it.
@export var assists_need := &""
@export var cooldown := 0.0
@export var radius := 0.0
@export var amount := 0.0
@export var fraction := 0.0

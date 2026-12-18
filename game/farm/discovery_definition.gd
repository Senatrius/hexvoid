class_name DiscoveryDefinition
extends Resource
## Something the settlement learns once and for all. Tiers and craft buildings
## that name it can't be built before. New ones are a file like this, listed in
## farm_balance.tres.

## Saves refer to this. Never change it once players have saves.
@export var id: StringName
@export var display_name := ""
## Short text for the player about what it allows.
@export var description := ""
## Discoveries that have to come first.
@export var prerequisites: Array[DiscoveryDefinition] = []

@export_group("Cost")
## Paid with the product of balance.knowledge_source.
@export_range(0, 1000000, 1, "or_greater") var knowledge_cost := 50
## Products of craft buildings, besides knowledge.
@export var product_costs: Dictionary[CraftBuildingDefinition, int] = {}

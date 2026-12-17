class_name HomeNeeds
extends Resource
## What a home uses up per minute, whether or not all its workers are hired.
## Research that add room raise this in proportion.

@export_range(0.0, 10000.0, 0.1, "or_greater") var food := 0.0
@export_range(0.0, 10000.0, 0.1, "or_greater") var wood := 0.0
@export var minerals: Dictionary[MineralDefinition, float] = {}
## Products of craft buildings.
@export var products: Dictionary[CraftBuildingDefinition, float] = {}


## Amounts per minute by ingredient: &"food", &"wood", a [MineralDefinition] or
## a [CraftBuildingDefinition].
func get_per_minute() -> Dictionary:
	var result := {}
	if food > 0.0:
		result[&"food"] = food
	if wood > 0.0:
		result[&"wood"] = wood
	result.merge(minerals)
	result.merge(products)
	return result

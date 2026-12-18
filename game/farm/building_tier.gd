class_name BuildingTier
extends Resource
## A better version that a building can be rebuilt into. Saves refer to the
## position in its list, so only ever add new ones at the end of a list.

@export var display_name := ""
## One or two letters shown on the map. Mines keep those of their mineral.
@export var map_letter := ""
@export var map_color := Color.WHITE
## Has to be made before this version can be built. Empty means none.
@export var discovery: DiscoveryDefinition

@export_group("Cost")
@export_range(0, 1000000, 1, "or_greater") var food_cost := 800
@export_range(0, 1000000, 1, "or_greater") var wood_cost := 100
## Products of craft buildings that are built in. This version becomes known
## once all of those buildings stand.
@export var product_costs: Dictionary[CraftBuildingDefinition, int] = {}
## Applies to every cost, for each building that is already this good.
@export_range(1.0, 10.0, 0.01) var cost_growth := 1.2

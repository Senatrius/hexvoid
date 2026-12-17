class_name HomeDefinition
extends Resource
## Something a hut can be rebuilt into. The list in farm_balance.tres is the
## order they follow each other in, starting from a plain hut. Saves refer to
## the position in that list, so only ever add new homes at the end.

@export var display_name := ""
## One or two letters shown on the map.
@export var map_letter := ""
@export var map_color := Color.WHITE
## Room for workers, replacing that of the previous home.
@export_range(1, 1000, 1, "or_greater") var housing := 7

@export_group("Cost")
@export_range(0, 1000000, 1, "or_greater") var food_cost := 800
@export_range(0, 1000000, 1, "or_greater") var wood_cost := 100
## Products of craft buildings that go into the walls.
@export var product_costs: Dictionary[CraftBuildingDefinition, int] = {}
## Applies to every cost, for each home that is already this good.
@export_range(1.0, 10.0, 0.01) var cost_growth := 1.2

class_name CraftBuildingDefinition
extends Resource
## A village building whose workers turn resources into a product, which pays
## for research and better buildings. New kinds of craft building only need a
## new file like this, listed in farm_balance.tres.

## Identifies this in save files, so never change it once players have saves.
@export var id: StringName
@export var display_name := ""
## One or two letters shown on the map.
@export var map_letter := ""
@export var map_color := Color.WHITE
## Has to be made before this can be built. Empty means none.
@export var discovery: DiscoveryDefinition
## How much less fuel the homes next to it burn: 0.3 is 30% less.
@export_range(0.0, 1.0, 0.05) var warmth := 0.0
## Name of what it makes, in plural.
@export var product_name := ""

@export_group("Crafting")
## Used up for each product.
@export_range(0, 1000, 1, "or_greater") var food_per_product := 0
@export_range(0, 1000, 1, "or_greater") var wood_per_product := 0
## Minerals used up for each product. The building can only be built once all
## of them have been discovered.
@export var minerals_per_product: Dictionary[MineralDefinition, int] = {}
## Clicks on the building that make one product without any workers.
@export_range(1, 1000, 1, "or_greater") var clicks_per_product := 12
## Time one worker needs for one product.
@export_range(0.1, 600.0, 0.1, "or_greater") var seconds_per_product := 8.0

@export_group("Building cost")
@export_range(0, 10000, 1, "or_greater") var base_food_cost := 250
@export_range(0, 10000, 1, "or_greater") var base_wood_cost := 30
## Applies to both the food and the wood cost.
@export_range(1.0, 10.0, 0.01) var cost_growth := 4.0

## How much of this product the camp holds, compared with the usual cap.
@export_range(0.05, 100.0, 0.05, "or_greater") var storage_scale := 1.0

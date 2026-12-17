class_name CraftBuildingDefinition
extends Resource
## A village building whose workers turn food or wood into a product, which pays
## for the upgrades this building offers. New kinds of craft building only need
## a new file like this, listed in farm_balance.tres.

@export var display_name := ""
## Single letter shown on the map.
@export var map_letter := ""
@export var map_color := Color.WHITE
## Name of what it makes, in plural.
@export var product_name := ""

@export_group("Crafting")
## Used up for each product.
@export_range(0, 1000, 1, "or_greater") var food_per_product := 0
@export_range(0, 1000, 1, "or_greater") var wood_per_product := 0
## Time one worker needs for one product.
@export_range(0.1, 600.0, 0.1, "or_greater") var seconds_per_product := 8.0

@export_group("Building cost")
@export_range(0, 10000, 1, "or_greater") var base_food_cost := 250
@export_range(0, 10000, 1, "or_greater") var base_wood_cost := 30
## Applies to both the food and the wood cost.
@export_range(1.0, 10.0, 0.01) var cost_growth := 2.0

@export_group("")
@export var upgrades: Array[UpgradeDefinition] = []

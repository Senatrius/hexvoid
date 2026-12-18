class_name ResearchDefinition
extends Resource
## One line of research that can be bought level by level. It belongs to the kind of
## building it improves and applies to every building of that kind. New ones are
## a new file like this, listed in farm_balance.tres.

enum Place {
	FARMSTEADS,
	LUMBER_CAMPS,
	MINES,
	HOMES,
	CRAFT_BUILDINGS,
	CARRIERS, ## Every farmstead, lumber camp and mine.
}

enum Effect {
	GROWTH_SPEED, ## Share added to farmland's natural growth speed. Clicks stay the same.
	SOIL_YIELD, ## Share of the soil's basic food added to every harvest.
	FARMSTEAD_REACH, ## Hexes added to every farmstead's reach.
	HARVEST_SPEED, ## Share added to the speed of farm workers.
	WOOD_PER_CHOP, ## Wood added to every chop.
	HUT_HOUSING, ## Workers added to the room in every hut and better home.
	MINING_SPEED, ## Share added to the speed of miners.
	CHOP_SPEED, ## Share added to the speed of lumber workers.
	CRAFT_SPEED, ## Share added to the speed of workers in craft buildings.
	CRAFT_CLICKS, ## Share added to what a click on a craft building does.
	WORKER_PRICE, ## How much cheaper workers get: 1.0 halves the price.
	OWN_CRAFT_SPEED, ## Like CRAFT_SPEED, but only for the kind named in craft_building.
	BUILDING_WOOD, ## How much less wood building takes: 1.0 halves it.
	CARRIER_LOAD, ## Share added to what one carrier takes on a trip.
	CARRIER_SPEED, ## Share added to how fast carriers walk.
}

## Identifies this in save files, so never change it once players have saves.
@export var id: StringName
@export var display_name := ""
## Short text for the player about what one level does.
@export var description := ""
## The kind of building it improves.
@export var place := Place.FARMSTEADS
## Limits CRAFT_BUILDINGS to one kind. Empty means all of them.
@export var craft_building: CraftBuildingDefinition
@export var effect := Effect.GROWTH_SPEED
@export var amount_per_level := 1.0
## 0 means there is no last level.
@export_range(0, 100, 1, "or_greater") var max_level := 1

@export_group("Cost")
## The craft building whose product pays for it. Known once one is built.
@export var paid_with: CraftBuildingDefinition
@export_range(1, 10000, 1, "or_greater") var base_cost := 5
## Each level costs this many times more than the one before.
@export_range(1.0, 10.0, 0.01) var cost_growth := 2.0

class_name FarmBalance
extends Resource
## Tuning numbers for the settlement. Edit farm_balance.tres in the inspector;
## the game never changes these values while running.

@export_group("Farmland")
## Seconds for farmland to go from bare to ripe.
@export_range(0.1, 60.0, 0.1, "or_greater") var grow_seconds := 4.0
## Clicks to take farmland from bare to harvested with no waiting at all.
@export_range(1, 1000, 1, "or_greater") var farmland_clicks := 8
## Food per harvest on each soil, by hand or by a worker.
@export_range(1, 100, 1, "or_greater") var poor_soil_food := 1
@export_range(1, 100, 1, "or_greater") var normal_soil_food := 2
@export_range(1, 100, 1, "or_greater") var rich_soil_food := 3
## Cost of the first farmland the player adds to the starting field.
@export_range(1, 1000, 1, "or_greater") var farmland_base_cost := 12
## Price increase for each extra field per farmstead.
@export_range(1.0, 3.0, 0.01) var farmland_cost_growth := 1.2

@export_group("Farmsteads")
## How many hexes away a farmstead makes farmland grow on its own.
@export_range(1, 5) var farmstead_reach := 2
@export_range(0, 1000, 1, "or_greater") var first_farmstead_cost := 24
## Cost of the second farmstead.
@export_range(0, 1000, 1, "or_greater") var farmstead_base_cost := 150
@export_range(0, 1000, 1, "or_greater") var farmstead_base_wood_cost := 15
## Applies to both the food and the wood cost.
@export_range(1.0, 5.0, 0.01) var farmstead_cost_growth := 1.8

@export_group("Ruins")
@export_range(0, 1000, 1, "or_greater") var ruins_food := 40
@export_range(0, 1000, 1, "or_greater") var ruins_wood := 10

@export_group("Forest")
## Seconds for a chopped forest to grow back.
@export_range(0.1, 300.0, 0.1, "or_greater") var forest_regrow_seconds := 30.0
## Clicks to take a forest from bare to chopped with no waiting at all.
@export_range(1, 1000, 1, "or_greater") var forest_clicks := 20
@export_range(1, 100, 1, "or_greater") var wood_per_chop := 1
## Wood from clearing a fully grown forest for farmland. Happens only once.
@export_range(0, 100, 1, "or_greater") var wood_from_clearing := 4

@export_group("Lumber camps")
## How many hexes away a camp can chop.
@export_range(1, 5) var camp_reach := 2
## Seconds a worker needs between two chops.
@export_range(0.1, 60.0, 0.1, "or_greater") var worker_chop_seconds := 6.0
@export_range(0, 1000, 1, "or_greater") var camp_base_cost := 120
## Wood cost of the second camp. The first one needs none.
@export_range(0, 1000, 1, "or_greater") var camp_base_wood_cost := 10
## Applies to both the food and the wood cost.
@export_range(1.0, 3.0, 0.01) var camp_cost_growth := 1.6

@export_group("Housing")
## Workers the settlers' camp houses without any huts.
@export_range(1, 100, 1, "or_greater") var settlement_housing := 2
@export_range(1, 100, 1, "or_greater") var hut_housing := 3
@export_range(0, 10000, 1, "or_greater") var hut_base_cost := 150
@export_range(0, 10000, 1, "or_greater") var hut_base_wood_cost := 25
## Applies to both the food and the wood cost.
@export_range(1.0, 5.0, 0.01) var hut_cost_growth := 1.6

@export_group("Workers")
@export_range(1, 1000, 1, "or_greater") var worker_base_cost := 80
@export_range(1.0, 3.0, 0.01) var worker_cost_growth := 1.2
## Seconds a worker needs between two harvests.
@export_range(0.1, 60.0, 0.1, "or_greater") var worker_harvest_seconds := 2.0

@export_group("Mining")
## Everything caves can hold.
@export var minerals: Array[MineralDefinition] = []
## The craft building whose product explorers and miners are equipped with.
@export var mining_equipment: CraftBuildingDefinition
@export_range(0, 10000, 1, "or_greater") var cave_base_cost := 200
@export_range(0, 1000, 1, "or_greater") var cave_base_equipment := 8
@export_range(0, 10000, 1, "or_greater") var mine_base_cost := 400
@export_range(0, 10000, 1, "or_greater") var mine_base_wood_cost := 60
@export_range(0, 1000, 1, "or_greater") var mine_base_equipment := 12
## Applies to every cost of exploring caves and of building mines.
@export_range(1.0, 5.0, 0.01) var mining_cost_growth := 1.5

@export_group("Craft buildings")
## Every kind of craft building, in the order the panel shows them.
@export var craft_buildings: Array[CraftBuildingDefinition] = []


func get_soil_food(soil: TerrainMap.Soil) -> int:
	match soil:
		TerrainMap.Soil.POOR:
			return poor_soil_food
		TerrainMap.Soil.RICH:
			return rich_soil_food
		_:
			return normal_soil_food

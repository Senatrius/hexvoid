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
@export_range(1, 1000, 1, "or_greater") var farmland_base_cost := 64
## Price increase for each extra field per farmstead.
@export_range(1.0, 3.0, 0.01) var farmland_cost_growth := 1.6
## Price increase of all further farmland for each extra farmstead. Without it,
## every new farmstead would make fields cheap again.
@export_range(1.0, 10.0, 0.01) var farmland_cost_per_farmstead := 10.0

@export_group("Farmsteads")
## How many hexes away a farmstead makes farmland grow on its own.
@export_range(1, 5) var farmstead_reach := 2
@export_range(0, 1000, 1, "or_greater") var first_farmstead_cost := 120
## Cost of the second farmstead.
@export_range(0, 1000, 1, "or_greater") var farmstead_base_cost := 240
@export_range(0, 1000, 1, "or_greater") var farmstead_base_wood_cost := 40
## Applies to both the food and the wood cost.
@export_range(1.0, 10.0, 0.01) var farmstead_cost_growth := 4.0

## What farmsteads can be rebuilt into, one after the other.
@export var farmstead_tiers: Array[WorkplaceTier] = []

@export_group("Ruins")
@export_range(0, 1000, 1, "or_greater") var ruins_food := 40
@export_range(0, 1000, 1, "or_greater") var ruins_wood := 10
## Every further ruin gives this many times more than the one before.
@export_range(1.0, 10.0, 0.1) var ruins_reward_growth := 3.0

@export_group("Sight")
## How many hexes around each thing are revealed.
@export_range(1, 20) var settlement_sight := 4
## Farmsteads, lumber camps and mines.
@export_range(0, 20) var outpost_sight := 3
## Huts and craft buildings.
@export_range(0, 20) var village_sight := 2
@export_range(0, 20) var farmland_sight := 1
## Exploring ruins turns up old maps of the land around them.
@export_range(0, 20) var ruins_sight := 2

@export_group("Forest")
## Seconds for a chopped forest to grow back.
@export_range(0.1, 300.0, 0.1, "or_greater") var forest_regrow_seconds := 30.0
## Clicks to take a forest from bare to chopped with no waiting at all.
@export_range(1, 1000, 1, "or_greater") var forest_clicks := 20
@export_range(1, 100, 1, "or_greater") var wood_per_chop := 1
## Wood from clearing a fully grown forest for farmland. Happens only once.
@export_range(0, 100, 1, "or_greater") var wood_from_clearing := 4

@export_group("Hunting")
## How many hexes away a hunter's cabin hunts.
@export_range(1, 5) var hunting_reach := 2
## Seconds a hunter needs between two animals.
@export_range(0.1, 120.0, 0.1, "or_greater") var hunt_seconds := 10.0
@export_range(1, 1000, 1, "or_greater") var food_per_animal := 12
## How many animals a forest holds when nobody hunts there.
@export_range(1, 20, 1, "or_greater") var game_per_forest := 3
## Seconds for a forest to get one animal back.
@export_range(1.0, 3600.0, 1.0, "or_greater") var game_regrow_seconds := 120.0
@export_range(0, 10000, 1, "or_greater") var cabin_base_cost := 300
@export_range(0, 1000, 1, "or_greater") var cabin_base_wood_cost := 40
## Applies to both the food and the wood cost.
@export_range(1.0, 10.0, 0.05) var cabin_cost_growth := 3.0
## Food for a cabin's first upgrade.
@export_range(1, 100000, 1, "or_greater") var cabin_upgrade_food := 100

@export_group("Lumber camps")
## How many hexes away a camp can chop.
@export_range(1, 5) var camp_reach := 1
## Seconds a worker needs between two chops.
@export_range(0.1, 60.0, 0.1, "or_greater") var worker_chop_seconds := 6.0
@export_range(0, 1000, 1, "or_greater") var camp_base_cost := 360
## Wood cost of the second camp. The first one needs none.
@export_range(0, 1000, 1, "or_greater") var camp_base_wood_cost := 40
## Applies to both the food and the wood cost.
@export_range(1.0, 10.0, 0.01) var camp_cost_growth := 3.0
## What lumber camps can be rebuilt into, one after the other.
@export var lumber_camp_tiers: Array[WorkplaceTier] = []

@export_group("Housing")
## Workers the settlers' camp houses without any huts.
@export_range(1, 100, 1, "or_greater") var settlement_housing := 2
@export_range(1, 100, 1, "or_greater") var hut_housing := 2
@export_range(0, 10000, 1, "or_greater") var hut_base_cost := 150
@export_range(0, 10000, 1, "or_greater") var hut_base_wood_cost := 25
## Applies to both the food and the wood cost.
@export_range(1.0, 10.0, 0.01) var hut_cost_growth := 2.2
@export var hut_needs: HomeNeeds
## How much slower workers get when their home lacks everything: 0.5 is half.
@export_range(0.0, 0.9, 0.05) var shortage_slowdown := 0.5
## Crafts leave enough in stock for this many minutes of what homes need.
@export_range(0.0, 60.0, 0.5, "or_greater") var home_reserve_minutes := 1.0
## What huts can be rebuilt into, one after the other.
@export var homes: Array[HomeDefinition] = []

@export_group("Climate")
## How much fuel (wood and minerals) homes burn, compared with temperate land.
@export_range(0.0, 10.0, 0.05) var cold_heating := 2.0
@export_range(0.0, 10.0, 0.05) var hot_heating := 0.5
## How fast fields grow on their own, compared with temperate land.
@export_range(0.05, 10.0, 0.05) var cold_growth := 0.6
@export_range(0.05, 10.0, 0.05) var hot_growth := 1.3
## How much less fuel a home burns for each neighbour: the camp, another home or
## a craft building, which has its own warmth.
@export_range(0.0, 1.0, 0.05) var camp_warmth := 0.25
@export_range(0.0, 1.0, 0.05) var home_warmth := 0.1
## Neighbours can never bring the fuel below this share.
@export_range(0.0, 1.0, 0.05) var least_heating_share := 0.3

@export_group("Knowledge")
## The craft building whose product is knowledge. Ruins, caves and new climates
## give some too.
@export var knowledge_source: CraftBuildingDefinition
## Knowledge from the first ruins; each further one gives ruins_reward_growth
## times more, like food and wood.
@export_range(0, 1000, 1, "or_greater") var ruins_knowledge := 10
@export_range(0, 1000, 1, "or_greater") var cave_knowledge := 15
## For the first building in a climate band the camp isn't in.
@export_range(0, 10000, 1, "or_greater") var new_climate_knowledge := 60
## In the order the panel shows them.
@export var discoveries: Array[DiscoveryDefinition] = []
## Lets gathering buildings send to craft buildings, and craft buildings stand
## out of town.
@export var routing: DiscoveryDefinition
## How far from a craft building its button switches gathering buildings to it.
@export_range(1, 10, 1, "or_greater") var route_reach := 3

@export_group("Landmarks")
## Every kind there can be. Only add at the end: saves store the ids.
@export var landmarks: Array[LandmarkDefinition] = []
## How many different landmarks a new map gets. Meant to be 1, rarely 2; for
## now as many as there are kinds, so each can be tested on every map.
@export_range(0, 20, 1, "or_greater") var landmarks_per_map := 20

@export_group("Travellers")
## Every kind that can visit. Only add at the end: saves may store the ids.
@export var travellers: Array[TravellerDefinition] = []
## Minutes of play from the first lumber camp until the first visit.
@export_range(0.0, 60.0, 0.5) var traveller_first_minutes := 2.0
## Minutes of play between visits, picked between these.
@export_range(0.0, 120.0, 0.5) var traveller_min_minutes := 3.0
@export_range(0.0, 120.0, 0.5) var traveller_max_minutes := 6.0
## How long a traveller waits for an answer.
@export_range(0.5, 30.0, 0.5) var traveller_stay_minutes := 2.0
## What one unit of any mineral is worth in food when trading.
@export_range(0.1, 1000.0, 0.1) var mineral_trade_value := 6.0

@export_group("Storage")
## What the camp holds of each resource before any storehouse. What arrives
## at a full camp is lost.
@export_range(1, 10000000, 1, "or_greater") var food_storage := 5000
@export_range(1, 10000000, 1, "or_greater") var wood_storage := 1000
## For every mineral and every product, times its own storage_scale.
@export_range(1, 10000000, 1, "or_greater") var mineral_storage := 500
@export_range(1, 10000000, 1, "or_greater") var product_storage := 500
## Every storehouse multiplies all caps by this.
@export_range(1.0, 10.0, 0.05) var storehouse_storage_growth := 1.5
@export_range(0, 1000000, 1, "or_greater") var storehouse_base_cost := 1500
@export_range(0, 1000000, 1, "or_greater") var storehouse_base_wood_cost := 300
## Kept no higher than storehouse_storage_growth, so a full camp can always
## afford the next storehouse.
@export_range(1.0, 10.0, 0.05) var storehouse_cost_growth := 1.5

@export_group("Carriers and roads")
## Units one carrier takes on a trip, whatever they are.
@export_range(1, 10000, 1, "or_greater") var carrier_load := 30
## Hexes per second on open land.
@export_range(0.1, 100.0, 0.1, "or_greater") var carrier_speed := 1.2
## How many times faster carriers walk on roads.
@export_range(1.0, 20.0, 0.1) var road_speed := 2.0
## How much slower forests and farmland are to cross than open land.
@export_range(1.0, 10.0, 0.1) var rough_step_cost := 1.5
## A building holds this many loads; when it is full, its workers wait.
@export_range(1, 100, 1, "or_greater") var store_loads := 4
## Carrier passes that turn a hex into road.
@export_range(1.0, 1000.0, 0.5, "or_greater") var road_wear := 6.0
## How long wear takes to fade to about a third, without traffic.
@export_range(0.5, 1000.0, 0.5, "or_greater") var road_fade_minutes := 15.0

@export_group("Workers")
@export_range(1, 1000, 1, "or_greater") var worker_base_cost := 80
@export_range(1.0, 3.0, 0.01) var worker_cost_growth := 1.1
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
@export_range(1.0, 10.0, 0.01) var mining_cost_growth := 2.2
## What mines can be rebuilt into, one after the other.
@export var mine_tiers: Array[WorkplaceTier] = []

@export_group("Offline")
## Longer absences count as this many hours.
@export_range(0.0, 1000.0, 0.5, "or_greater") var max_offline_hours := 12.0

@export_group("Craft buildings")
## Every kind of craft building, in the order the panel shows them.
@export var craft_buildings: Array[CraftBuildingDefinition] = []
## Better versions of all craft buildings. They are listed here and not in the
## buildings, because their costs name buildings too and Godot can't load
## resources that refer to each other in a circle.
@export var craft_building_tiers: Array[WorkplaceTier] = []

@export_group("Materials")
## What buildings need besides food and wood.
@export var building_materials: Array[BuildingMaterial] = []

@export_group("Demolition")
## Share of everything spent on a building or field that comes back when it is
## taken down.
@export_range(0.0, 1.0, 0.05) var refund_share := 0.2

@export_group("Building upgrades")
## Share added to the work speed of a building's workers with each level.
@export_range(0.0, 1.0, 0.001) var upgrade_bonus_per_level := 0.01
## Each level costs this many times more than the one before. There is no last
## level, so keep this low: it sets how far players get.
@export_range(1.0, 2.0, 0.005) var upgrade_cost_growth := 1.07
## Cost of the first level. A building's upgrades are paid with what it makes
## itself, so whatever piles up has a use.
@export_range(1, 100000, 1, "or_greater") var farmstead_upgrade_food := 100
@export_range(1, 100000, 1, "or_greater") var lumber_camp_upgrade_wood := 30
## In the mine's own mineral.
@export_range(1, 100000, 1, "or_greater") var mine_upgrade_pieces := 20
## In the craft building's own product.
@export_range(1, 100000, 1, "or_greater") var craft_upgrade_products := 10

@export_group("Research")
## Every research, in the order the panel shows them.
@export var research: Array[ResearchDefinition] = []


func get_climate_heating(climate: TerrainMap.Climate) -> float:
	match climate:
		TerrainMap.Climate.FREEZING, TerrainMap.Climate.COLD:
			return cold_heating
		TerrainMap.Climate.HOT, TerrainMap.Climate.SCORCHING:
			return hot_heating
		_:
			return 1.0


func get_climate_growth(climate: TerrainMap.Climate) -> float:
	match climate:
		TerrainMap.Climate.FREEZING, TerrainMap.Climate.COLD:
			return cold_growth
		TerrainMap.Climate.HOT, TerrainMap.Climate.SCORCHING:
			return hot_growth
		_:
			return 1.0


func get_soil_food(soil: TerrainMap.Soil) -> int:
	match soil:
		TerrainMap.Soil.POOR:
			return poor_soil_food
		TerrainMap.Soil.RICH:
			return rich_soil_food
		TerrainMap.Soil.NORMAL, TerrainMap.Soil.FROZEN:
			return normal_soil_food
		_:
			return normal_soil_food


## Returns null if there is no such mineral (any more).
func find_landmark(id: StringName) -> LandmarkDefinition:
	for landmark in landmarks:
		if landmark.id == id:
			return landmark
	return null


func find_mineral(id: StringName) -> MineralDefinition:
	for mineral in minerals:
		if mineral.id == id:
			return mineral
	return null


func find_craft_building(id: StringName) -> CraftBuildingDefinition:
	for definition in craft_buildings:
		if definition.id == id:
			return definition
	return null


## What a craft building can be rebuilt into, one after the other.
func get_craft_building_tiers(definition: CraftBuildingDefinition) -> Array[WorkplaceTier]:
	return craft_building_tiers.filter(func(tier: WorkplaceTier) -> bool:
		return tier.craft_building == definition)


func find_discovery(id: StringName) -> DiscoveryDefinition:
	for discovery in discoveries:
		if discovery.id == id:
			return discovery
	return null


func find_research(id: StringName) -> ResearchDefinition:
	for line in research:
		if line.id == id:
			return line
	return null

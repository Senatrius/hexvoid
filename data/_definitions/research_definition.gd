class_name ResearchDef extends DataDef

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
	OWN_CRAFT_SPEED, ## Like CRAFT_SPEED, but only for the kind named in building.
	BUILDING_WOOD, ## How much less wood building takes: 1.0 halves it.
	CARRIER_LOAD, ## Share added to what one carrier takes on a trip.
	CARRIER_SPEED, ## Share added to how fast carriers walk.
}

@export var effect := Effect.GROWTH_SPEED
@export var amount_per_level := 1.0
@export_range(0, 100, 1, "or_greater") var max_level := 1

## The one building it belongs to, if it isn't for all of them.
@export var building: BuildingDef

## Price of the first level. Each next one costs cost_growth times more.
@export var cost: Dictionary[ResourceDef, float] = {}
@export_range(1.0, 10.0, 0.01) var cost_growth := 2.0

class_name ModifierDef extends Resource
## One bonus or penalty. Research, discoveries, landmarks and blessings all
## describe what they do with these, so a new one needs a file and no code.
## [Modifiers] adds them up.

## Saved in data files as numbers, so only add new ones at the end.
enum Stat {
	GROWTH_SPEED, ## Share faster that a tile grows by itself. Clicks stay the same.
	YIELD_SHARE, ## Share added to what a tile gives.
	YIELD, ## Amount added to what a tile gives.
	WORK_SPEED, ## Share faster that workers in a building work.
	REACH, ## Hexes added to how far a building works.
	HOUSING, ## Workers added to the room in a home.
	CLICK_POWER, ## Share added to what a click on a building does.
	WORKER_PRICE, ## How much cheaper workers get: 1.0 halves the price.
	BUILDING_WOOD, ## How much less wood building takes: 1.0 halves it.
	CARRIER_LOAD, ## Share added to what one carrier takes on a trip.
	CARRIER_SPEED, ## Share added to how fast carriers walk.
	HEATING, ## Share added to the fuel homes burn. Below zero saves fuel.
	FOOD_NEEDS, ## Share added to the food homes use. Below zero saves food.
	BUILD_PRICE, ## Share added to every price on a hex. Below zero is a discount.
	ROAD_SPEED, ## Share added to how much faster carriers are on roads.
	DISCOVERY_PRICE, ## Share added to what discoveries cost. Below zero is a discount.
	WATER_SPEED, ## Share added to how fast carriers cross water, up to road speed.
	SIGHT, ## Hexes added to how far a building sees.
	WAGON_LOAD, ## Share added to what fits on a wagon.
	RATIONS, ## Share added to the food explorers carry.
	THAW, ## Above zero, freezing land is only cold and frozen soil can be farmed.
	STRENGTH, ## Share added to the strength of explorers.
	STORAGE, ## Share added to how much a settlement can hold.
	OUTPUT, ## Share added to everything workers make, from the same work and goods.
	FUEL_USE, ## Share added to the fuel that workshops burn. Below zero saves fuel.
	PRECIOUS_FINDS, ## Pieces of precious ore that turn up with each piece of ore.
	ORE_FINDS, ## Pieces of any ore that turn up with each piece of something else.
	WORKER_KNOWLEDGE, ## Knowledge per minute that every person brings in.
	TRADE_PRICE, ## Share added to what travellers ask. Below zero is a better deal.
	RIVER_SPEED, ## Share faster that carriers are on water than on roads. Gives them boats.
	SKY_EVENTS, ## Share more often that something happens in the sky.
	SKY_POWER, ## Share added to what that is worth.
	START_LEVEL, ## The level every building has at least.
	FERTILE, ## Above zero, everything can be planted on any land, and land never slows it.
	WAGON_SPEED, ## Share added to how fast wagons are.
	STEADY_INCOME, ## Share added to what comes in without workers.
	STALLS, ## More travellers who can stay there at the same time.
}

## Those where less is better.
const COSTS: Array[Stat] = [Stat.WORKER_PRICE, Stat.BUILDING_WOOD, Stat.HEATING,
		Stat.FOOD_NEEDS, Stat.BUILD_PRICE, Stat.DISCOVERY_PRICE, Stat.FUEL_USE, Stat.TRADE_PRICE]

@export var stat := Stat.GROWTH_SPEED
@export var amount := 0.0
## Ids of the tiles or buildings it is for, or a group: "home", "gathering" or
## "production", which is all "crafts" and all "learning". Goods can be "food". Empty means
## all.
@export var targets: Array[StringName] = []
## Only on land in one of these climates. Empty means everywhere.
@export var climates: Array[TerrainMap.Climate] = []
@export var only_by_mountain := false
## Only on land next to open water.
@export var only_watered := false


## Whether it helps, rather than being a weakness.
func is_helpful() -> bool:
	return amount < 0.0 if COSTS.has(stat) else amount > 0.0


func is_for(def: DataDef) -> bool:
	return targets.is_empty() or (def != null and def.get_groups().any(
			func(group: StringName) -> bool: return targets.has(group)))

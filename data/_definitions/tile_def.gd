class_name TileDef extends DataDef
## Something on the land that grows and is gathered, by hand or by workers of a
## building that lists it in its [GatheringSpec].

enum Origin {
	PLANTED, ## Bought by the player, one hex at a time.
	FORESTS, ## On every forest from the start, and gone once that is cleared.
}

@export var origin := Origin.PLANTED

@export_group("Where")
@export var allowed_ground: Array[TerrainMap.Ground]
@export var allowed_soil: Array[TerrainMap.Soil]
@export var allowed_climate: Array[TerrainMap.Climate]

@export_group("Cost")
@export var cost: Dictionary[ResourceDef, float]
## Times pricier with each one more per building that gathers it.
@export var cost_growth := 1.25
## Times pricier with every further building that gathers it. Without this, a new
## farmstead would make fields cheap again, until they fill the map.
@export var cost_growth_per_gatherer := 1.0

@export_group("Growing")
@export var grow_seconds := 4.0
## Clicks that grow it from nothing. 0 means it can't be worked by hand.
@export var clicks := 0
## How many harvests one hex holds when it is full.
@export var capacity := 1
## Only grows by itself within reach of a building that gathers it.
@export var needs_gatherer := false
## Times the normal speed, by climate. Those not listed grow normally.
@export var climate_growth: Dictionary[TerrainMap.Climate, float] = {}

@export_group("Harvest")
## What one harvest gives.
@export var yields: Dictionary[ResourceDef, float] = {}
## Times that amount, by soil. Those not listed give the normal amount.
@export var soil_yield: Dictionary[TerrainMap.Soil, float] = {}
## Seconds one worker needs for one harvest.
@export var work_seconds := 2.0
## What clearing a full one gives, once.
@export var clearing_yield: Dictionary[ResourceDef, float] = {}


## Whether the land itself allows it, whatever stands there.
func fits(terrain: TerrainMap, hex: Vector2i) -> bool:
	return terrain.soil.has(hex) and allowed_soil.has(terrain.soil[hex]) \
			and allowed_ground.has(terrain.ground.get(hex, TerrainMap.Ground.SOIL)) \
			and allowed_climate.has(terrain.get_climate(hex))

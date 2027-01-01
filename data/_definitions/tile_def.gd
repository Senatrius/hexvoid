class_name TileDef extends DataDef
## Something on the land that grows and is gathered, by hand or by workers of a
## building that lists it in its [GatheringSpec].

enum Origin {
	PLANTED, ## Bought by the player, one hex at a time.
	FORESTS, ## On every forest from the start, and gone once that is cleared.
	ROCKS, ## The same on all rocky ground.
	SANDS, ## The same on all sandy ground without trees.
	WATERS, ## The same in all rivers and lakes, under ice too.
}

## Why the land doesn't allow a tile.
enum Obstacle { NONE, CLIMATE, GROUND, SOIL }

@export var origin := Origin.PLANTED

@export_group("Where")
@export var allowed_ground: Array[TerrainMap.Ground]
## On top of those, where there is water next to it.
@export var allowed_watered_ground: Array[TerrainMap.Ground]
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
## The same by soil. The land only decides how fast something grows; how much a
## harvest gives is the same everywhere, until bonuses add to it.
@export var soil_growth: Dictionary[TerrainMap.Soil, float] = {}

@export_group("Harvest")
## What one harvest gives.
@export var yields: Dictionary[ResourceDef, float] = {}
## Seconds one worker needs for one harvest.
@export var work_seconds := 2.0
## What clearing a full one gives, once.
@export var clearing_yield: Dictionary[ResourceDef, float] = {}


## What keeps it from growing on a kind of land.
func get_obstacle(ground: TerrainMap.Ground, soil: TerrainMap.Soil,
		climate: TerrainMap.Climate, is_watered := false) -> Obstacle:
	if not allowed_climate.has(climate):
		return Obstacle.CLIMATE
	if not allowed_ground.has(ground) \
			and not (is_watered and allowed_watered_ground.has(ground)):
		return Obstacle.GROUND
	if not allowed_soil.has(soil):
		return Obstacle.SOIL
	return Obstacle.NONE


## Whether the player can plant it. Forests can only be planted once all land is
## fertile, and only if they have a price.
func can_be_planted(is_land_fertile: bool) -> bool:
	return origin == Origin.PLANTED \
			or (is_land_fertile and origin == Origin.FORESTS and not cost.is_empty())


## Whether it grows on untouched land. For what has changed since, ask [RegionMap].
func fits(terrain: TerrainMap, hex: Vector2i) -> bool:
	return terrain.soil.has(hex) and get_obstacle(terrain.ground.get(hex, TerrainMap.Ground.SOIL),
			terrain.soil[hex], terrain.get_climate(hex)) == Obstacle.NONE


## How fast the land lets it grow, compared to the normal speed.
func get_land_growth(soil: TerrainMap.Soil, climate: TerrainMap.Climate) -> float:
	return soil_growth.get(soil, 1.0) * climate_growth.get(climate, 1.0)

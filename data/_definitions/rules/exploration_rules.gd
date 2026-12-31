class_name ExplorationRules extends Resource

## What grows on the one field that is there from the start.
@export var starting_tile: TileDef
## Hexes of the first map.
@export_range(61, 20000) var home_size := 8000
## Climates of the first map, from the top down, each in a band of the same width.
@export var home_climates: Array[TerrainMap.Climate] = [
	TerrainMap.Climate.FREEZING, TerrainMap.Climate.COLD, TerrainMap.Climate.TEMPERATE,
	TerrainMap.Climate.HOT, TerrainMap.Climate.SCORCHING,
]

@export_group("Sight")
@export_range(1, 20) var camp_sight := 6
@export_range(0, 20) var tile_sight := 2
## Around each hex of a wonder that settlers find on their land.
@export_range(0, 20) var ruin_sight := 3
@export_range(0, 20) var ruins_sight := 5

@export_group("Ruins")
@export var ruins_reward: Dictionary[ResourceDef, float] = {}
## Each explored one makes the next give this many times more.
@export_range(1.0, 10.0, 0.1) var ruins_reward_growth := 3.0

@export_group("Caves")
## Nobody explores caves before this. Null means there is nothing to learn first.
@export var cave_discovery: DiscoveryDef
@export var cave_cost: Dictionary[ResourceDef, float] = {}
@export_range(1.0, 10.0, 0.01) var cave_cost_growth := 2.2
@export var cave_reward: Dictionary[ResourceDef, float] = {}

@export_group("Land")
## For the first building in every new climate.
@export var new_climate_reward: Dictionary[ResourceDef, float] = {}
## What landmarks teach when they are found, times their amount.
@export var lookout_reward: Dictionary[ResourceDef, float] = {}
## Set high for testing, so every map has one of each. Meant to be 1, rarely 2.
@export_range(0, 20, 1, "or_greater") var landmarks_per_map := 20

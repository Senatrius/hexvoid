class_name WorldRules extends Resource
## The map of the world and those who explore it.

@export_group("Land")
## How many hexes the land of one region has.
@export_range(61, 20000) var region_size := 3000
## Landmarks on the land of one region.
@export_range(0, 20) var landmarks_per_region := 5
## Regions from home to the edge of the world.
@export_range(1, 40) var radius := 20
@export_range(0.0, 0.8, 0.01) var sea_share := 0.35
@export_range(0.0, 0.8, 0.01) var highland_share := 0.1
## Settlements are at least this many regions apart.
@export_range(1, 20) var settlement_distance := 4
@export var home_name := "Home"

@export_group("Way out")
## Shows the map of the world.
@export var map_discovery: DiscoveryDef
## Has to stand before anyone can leave for good. Scouts leave earlier, see below.
@export var gate: ProjectDef
## How many regions far scouts can go after the first stage of the gate, after the
## second and so on. With more stages than there are numbers, as far as they like.
@export var scouting_distances: Array[int] = [3, 6]
## Lets scouts cross the sea and travel faster.
@export var boat_discovery: DiscoveryDef

@export_group("Sight")
## How far the player sees when the map of the world is first opened.
@export_range(1, 40) var first_sight := 6
## How far one sees from land that has been scouted.
@export_range(1, 20) var sight := 4

@export_group("Scouts")
## Everything this close to where they go gets scouted.
@export_range(0, 10) var scouted_around_target := 2
## The same for the way there.
@export_range(0, 10) var scouted_along_way := 1
## For every region on the way.
@export var scout_cost: Dictionary[ResourceDef, float] = {}
## For every region on the way, there and back.
@export_range(0.1, 1000.0, 0.1) var scout_minutes := 5.0
@export_range(1.0, 10.0, 0.1) var boat_speed := 2.0
## What they bring back for every region that wasn't scouted before.
@export var scout_reward: Dictionary[ResourceDef, float] = {}

@export_group("Expeditions")
## Allows settling in other regions.
@export var settling_discovery: DiscoveryDef
@export_range(1, 50) var most_settlers := 10
@export_range(1, 50) var most_wagons := 12
## For every wagon that goes along.
@export var wagon_cost: Dictionary[ResourceDef, float] = {}
## For every settler and wagon, for every region on the way.
@export var travel_food: Dictionary[ResourceDef, float] = {}
## For a new settlement.
@export var founding_cost: Dictionary[ResourceDef, float] = {}
## What settlers always have with them, so nobody starts with nothing.
@export var settler_supplies: Dictionary[ResourceDef, float] = {}
## For a settlement that wants to live from something else than before.
@export var calling_change_cost: Dictionary[ResourceDef, float] = {}
## What settlers put up when they arrive, and how many fields they plant.
@export var first_buildings: Array[BuildingDef] = []
@export_range(0, 50) var first_fields := 6
## For every region on the way. They don't come back.
@export_range(0.1, 1000.0, 0.1) var expedition_minutes := 12.0

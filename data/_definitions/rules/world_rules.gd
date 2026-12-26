class_name WorldRules extends Resource
## The map of the world and those who explore it.

@export_group("Land")
## How many hexes the land of one region has.
@export_range(61, 2000) var region_size := 700
## Landmarks on the land of one region.
@export_range(0, 20) var landmarks_per_region := 3
## Regions from home to the edge of the world.
@export_range(1, 20) var radius := 5
@export_range(0.0, 0.8, 0.01) var sea_share := 0.2
@export_range(0.0, 0.8, 0.01) var highland_share := 0.12
@export var home_name := "Home"

@export_group("Way out")
## Shows the map of the world.
@export var map_discovery: DiscoveryDef
## Has to stand before anyone can leave.
@export var gate: ProjectDef
## Lets scouts cross the sea and travel faster.
@export var boat_discovery: DiscoveryDef

@export_group("Scouts")
## For every region on the way.
@export var scout_cost: Dictionary[ResourceDef, float] = {}
## For every region on the way, there and back.
@export_range(0.1, 1000.0, 0.1) var scout_minutes := 30.0
@export_range(1.0, 10.0, 0.1) var boat_speed := 2.0
## What they bring back from a region.
@export var scout_reward: Dictionary[ResourceDef, float] = {}

@export_group("Expeditions")
## Allows settling in other regions.
@export var settling_discovery: DiscoveryDef
@export_range(1, 50) var most_settlers := 10
@export_range(1, 50) var most_wagons := 12
## How much one wagon takes, times the usual amount of a resource.
@export var wagon_load := 1000.0
@export var wagon_cost: Dictionary[ResourceDef, float] = {}
## For every settler and wagon, for every region on the way.
@export var travel_food: Dictionary[ResourceDef, float] = {}
## For a new settlement.
@export var founding_cost: Dictionary[ResourceDef, float] = {}
## What settlers always have with them, so nobody starts with nothing.
@export var settler_supplies: Dictionary[ResourceDef, float] = {}
## For every region on the way. They don't come back.
@export_range(0.1, 1000.0, 0.1) var expedition_minutes := 60.0

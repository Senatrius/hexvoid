class_name WorldRules extends Resource
## The map of the world and those who explore it.

@export_group("Land")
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

class_name TradeRules extends Resource
## Wagons and the routes between settlements.

@export var trade_discovery: DiscoveryDef
## How much one wagon takes, times the usual amount of a resource. Also for
## expeditions.
@export var wagon_load := 1000.0
@export var wagon_cost: Dictionary[ResourceDef, float] = {}
## Times pricier with every wagon there is.
@export_range(1.0, 10.0, 0.01) var wagon_cost_growth := 1.2
## One way.
@export_range(0.1, 1000.0, 0.1) var minutes_per_region := 2.5
## Times faster on the World road.
@export_range(1, 20) var road_speed := 3
## Share of its stores that a settlement never gives away.
@export_range(0.0, 1.0, 0.01) var kept_share := 0.2
## Share of a full load, or of all that is wanted, that is worth a trip.
@export_range(0.0, 1.0, 0.01) var least_load := 0.25

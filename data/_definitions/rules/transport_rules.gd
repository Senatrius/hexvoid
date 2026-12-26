class_name TransportRules extends Resource

@export_group("Carriers")
## Most that one carrier takes on a trip.
@export_range(1, 10000, 1, "or_greater") var carrier_load := 30
## Hexes per second on open land.
@export_range(0.1, 100.0, 0.1, "or_greater") var carrier_speed := 1.2
## Loads that fit in the store of a building. Work stops when it is full.
@export_range(1, 100, 1, "or_greater") var store_loads := 4

@export_group("Roads")
## Times faster on road than on open land.
@export_range(1.0, 20.0, 0.1) var road_speed := 2.0
## Times slower through forests and fields.
@export_range(1.0, 10.0, 0.1) var rough_step_cost := 1.5
## Times slower through a river or lake, until there are bridges.
@export_range(1.0, 20.0, 0.1) var wading_step_cost := 3.0
## Trips it takes to turn a hex into road.
@export_range(1.0, 1000.0, 0.5, "or_greater") var road_wear := 6.0
## Minutes until about a third of the wear is left.
@export_range(0.5, 1000.0, 0.5, "or_greater") var road_fade_minutes := 15.0

@export_group("Supply routes")
## Allows sending goods straight to the building that uses them.
@export var routing: DiscoveryDef
## How far a building looks for suppliers when all are switched at once.
@export_range(1, 10, 1, "or_greater") var route_reach := 3

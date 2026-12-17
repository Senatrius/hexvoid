class_name FarmBalance
extends Resource
## Tuning numbers for the farm. Edit farm_balance.tres in the inspector;
## the game never changes these values while running.

@export_group("Farmland")
## Seconds for farmland to go from bare to ripe.
@export_range(0.1, 60.0, 0.1, "or_greater") var grow_seconds := 4.0
## Food gained per harvest, by hand or by a worker.
@export_range(1, 100, 1, "or_greater") var food_per_harvest := 1
## Cost of the second farmland. The first one is free.
@export_range(1, 1000, 1, "or_greater") var farmland_base_cost := 3
## Each farmland costs this many times more than the one before.
@export_range(1.0, 3.0, 0.01) var farmland_cost_growth := 1.2

@export_group("Workers")
@export_range(1, 1000, 1, "or_greater") var worker_base_cost := 20
@export_range(1.0, 3.0, 0.01) var worker_cost_growth := 1.5
## Seconds a worker needs between two harvests.
@export_range(0.1, 60.0, 0.1, "or_greater") var worker_harvest_seconds := 2.0

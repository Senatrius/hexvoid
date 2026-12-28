class_name OutpostRules extends Resource
## Camps in other regions that send home what they gather.

@export var discovery: DiscoveryDef
## Times pricier with every outpost there is, of any kind.
@export_range(1.0, 10.0, 0.01) var cost_growth := 1.4
## Times pricier with every improvement of the same outpost.
@export_range(1.0, 10.0, 0.01) var improve_growth := 1.25
## What each improvement adds to what it gathers and to what its wagon takes.
@export_range(0.0, 10.0, 0.01) var improve_share := 0.25
## Every this many improvements is a milestone.
@export_range(1, 100) var levels_per_milestone := 5
## What each milestone adds on top.
@export_range(0.0, 10.0, 0.05) var share_per_milestone := 0.5
## What its wagon takes, times the usual amount of a resource.
@export var wagon_load := 250.0
## One way.
@export_range(0.1, 1000.0, 0.1) var minutes_per_region := 2.5
## Share of a full load that is worth a trip.
@export_range(0.0, 1.0, 0.01) var least_load := 0.25
## How many loads can wait there. Beyond that nobody gathers any more.
@export_range(1.0, 100.0, 0.5) var most_loads := 4.0


## How many times more an outpost gathers and its wagon takes after [param level]
## improvements.
func get_improvement(level: int) -> float:
	return 1.0 + level * improve_share + floori(float(level) / levels_per_milestone) \
			* share_per_milestone


## The first milestone after [param level].
func get_next_milestone(level: int) -> int:
	return (floori(float(level) / levels_per_milestone) + 1) * levels_per_milestone

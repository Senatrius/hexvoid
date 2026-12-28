class_name BuildingRules extends Resource

## Share of everything spent that comes back when something is taken down.
@export_range(0.0, 1.0, 0.05) var refund_share := 0.2
## Share faster that workers get with each upgrade level of their building.
@export_range(0.0, 1.0, 0.001) var speed_per_level := 0.01
@export_range(1.0, 2.0, 0.005) var level_cost_growth := 1.07
## Every this many levels is a milestone.
@export_range(1, 100) var levels_per_milestone := 10
## Share more that each milestone adds to every harvest, piece or batch.
@export_range(0.0, 10.0, 0.05) var output_per_milestone := 0.25
## Improving everything at once leaves these alone until the player says otherwise.
@export var kept_at_first: Array[ResourceDef] = []


func get_speed_factor(level: int) -> float:
	return 1.0 + level * speed_per_level


func get_output_factor(level: int) -> float:
	return 1.0 + floori(float(level) / levels_per_milestone) * output_per_milestone


## The first milestone after [param level].
func get_next_milestone(level: int) -> int:
	return (floori(float(level) / levels_per_milestone) + 1) * levels_per_milestone

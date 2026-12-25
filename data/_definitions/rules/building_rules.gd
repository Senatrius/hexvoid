class_name BuildingRules extends Resource

## Share of everything spent that comes back when something is taken down.
@export_range(0.0, 1.0, 0.05) var refund_share := 0.2
## Share faster that workers get with each upgrade level of their building.
@export_range(0.0, 1.0, 0.001) var speed_per_level := 0.01
@export_range(1.0, 2.0, 0.005) var level_cost_growth := 1.07

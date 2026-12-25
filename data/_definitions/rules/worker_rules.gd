class_name WorkerRules extends Resource

## Workers the camp has room for.
@export var camp_housing := 2
@export var cost: Dictionary[ResourceDef, float] = {}
@export_range(1.0, 3.0, 0.01) var cost_growth := 1.1
## Share of their speed that workers lose when their homes get nothing at all.
## The same goes for a workplace without its upkeep.
@export_range(0.0, 0.9, 0.05) var shortage_slowdown := 0.5

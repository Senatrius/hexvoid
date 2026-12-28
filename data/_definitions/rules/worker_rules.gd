class_name WorkerRules extends Resource

@export var cost: Dictionary[ResourceDef, float] = {}
@export_range(1.0, 3.0, 0.01) var cost_growth := 1.1
## Share of their speed that workers lose when their homes get nothing at all.
## The same goes for a workplace without its upkeep.
@export_range(0.0, 0.9, 0.05) var shortage_slowdown := 0.5
## Tells the player about goods that run out within this many minutes.
@export_range(1.0, 600.0, 1.0) var shortage_minutes := 60.0
## Idle people only get work whose ingredients last at least this many minutes. Longer
## than the above, or the work itself would cause a shortage.
@export_range(0.0, 1440.0, 1.0) var lasting_minutes := 180.0

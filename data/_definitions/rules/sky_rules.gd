class_name SkyRules extends Resource

## Minutes of play between two events.
@export var min_minutes := 7.0
@export var max_minutes := 13.0
## Pieces of a shower come down at most this many hexes from the camp.
@export_range(1, 30) var shower_distance := 7

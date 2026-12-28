class_name OutpostDef extends DataDef
## A small camp in another region, without a map of its own. It gathers what the land
## there holds and sends it to the settlement it was built from.

## Saved in data files as numbers, so only add new ones at the end.
enum Look { CAMP, FIELDS, QUARRY, STATION }

## Where it can stand.
@export var regions: Array[RegionDef] = []
@export var only_by_sea := false
@export var gathers: ResourceDef
## Before any improvement.
@export_range(0.1, 100000.0, 0.1) var per_minute := 30.0
@export var look := Look.CAMP
## People who go to live there for good.
@export_range(1, 50) var workers := 3
## Of the first outpost of any kind. Each next one costs more, see [OutpostRules].
@export var cost: Dictionary[ResourceDef, float] = {}
## Of the first improvement.
@export var improve_cost: Dictionary[ResourceDef, float] = {}

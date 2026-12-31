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

@export_group("Finding work by themselves")
## Lets people find work by themselves and opens the overview of all goods.
@export var bookkeeping: DiscoveryDef
## How often a settlement looks for something better to do.
@export_range(1.0, 600.0, 1.0) var manage_seconds := 10.0
## Nobody moves again before this is over. Stocks have to show what a move did, which
## takes [StockTrends] two minutes.
@export_range(0.0, 3600.0, 10.0) var rest_seconds := 180.0
## The share of the stores that has to be empty for people to go and make something. Too
## little, and they are back soon because it is full.
@export_range(0.0, 1.0, 0.05) var worth_going := 0.25

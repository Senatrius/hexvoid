class_name PlaceDef extends DataDef
## Something worth finding on the map of the world, such as an abandoned settlement.
## From afar one only sees that something is there.

@export_group("Where")
## Kinds of regions it can be in. Empty means any land.
@export var regions: Array[RegionDef] = []
@export var only_by_sea := false
## How many there are in a world.
@export_range(1, 50) var count := 1
## Regions from home at least.
@export_range(1, 40) var min_distance := 4
## Makes sure one is as close to home as allowed, as a first taste.
@export var is_one_near := false

## How often somebody guards it. Never the one that is as near as allowed.
@export_range(0.0, 1.0, 0.05) var guard_chance := 0.0

@export_group("Finds")
## Goods, as a share of what fits into the stores at home. How much of it comes home
## depends on how many go there.
@export var goods: Dictionary[ResourceDef, float] = {}
## Shows the world this far around.
@export_range(0, 20) var uncovers := 0
## A relic: these count everywhere, for good, once it is home.
@export var modifiers: Array[ModifierDef] = []


func is_relic() -> bool:
	return not modifiers.is_empty()

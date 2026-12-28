class_name CallingDef extends DataDef
## What a settlement away from home can make its living from. One chain of goods runs
## better there than anywhere else, so it isn't just a smaller copy of home.

## Land it suits.
@export var regions: Array[RegionDef] = []
@export var only_by_sea := false
## Count only in the settlement that has taken it up.
@export var modifiers: Array[ModifierDef] = []
## What it takes to begin with.
@export var workshop: BuildingDef
## Outposts of these kinds bring more to it.
@export var outposts: Array[OutpostDef] = []
## Share more that they gather and their wagons take.
@export_range(0.0, 10.0, 0.05) var outpost_share := 1.0


func suits(region: WorldRegion, map: WorldMap) -> bool:
	return regions.has(region.kind) and (not only_by_sea or map.is_by_sea(region.hex))

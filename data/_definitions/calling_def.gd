class_name CallingDef extends DataDef
## What a settlement away from home is for, chosen before settlers leave. It is much
## better at one thing and a little slower at another, so it isn't just a smaller copy
## of home. The weakness never costs anything extra: that couldn't be weighed against
## the bonus.

## Land it suits. Empty means any.
@export var regions: Array[RegionDef] = []
@export var only_by_sea := false
## Count only in the settlement that has taken it up.
@export var modifiers: Array[ModifierDef] = []
## What it takes to begin with, or null.
@export var workshop: BuildingDef
## What settlers put up when they arrive, besides what everyone does.
@export var first_buildings: Array[BuildingDef] = []
## Everything learnt there goes home, because no wagon could take it.
@export var sends_knowledge_home := false
## Share more that wagons bring on trade routes from there and to there.
@export_range(0.0, 10.0, 0.05) var wagon_share := 0.0
## Outposts of these kinds bring more to it.
@export var outposts: Array[OutpostDef] = []
## Share more that they gather and their wagons take.
@export_range(0.0, 10.0, 0.05) var outpost_share := 1.0


func suits(region: WorldRegion, map: WorldMap) -> bool:
	return (regions.is_empty() or regions.has(region.kind)) \
			and (not only_by_sea or map.is_by_sea(region.hex))

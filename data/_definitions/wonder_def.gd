class_name WonderDef extends ProjectDef
## Something great that people built long ago. It lies in ruins in one region of the
## world, and whoever settles there can restore it, stage by stage like any great
## project. Then it counts in every settlement.

enum Ground {
	LAND, ## Where nothing else is.
	MOUNTAIN, ## In the middle of a range.
	SHORE, ## On land, but next to a river or lake.
}

@export_group("Where")
## Kinds of regions it can be in. Empty means any land.
@export var regions: Array[RegionDef] = []
@export var only_by_sea := false
@export var only_with_river := false
## What it stands on in its region.
@export var ground := Ground.LAND

@export_group("Restored")
## Whether what it gives counts once for every settlement there is.
@export var counts_settlements := false
## How many travellers can stay there at the same time.
@export var stalls := 0

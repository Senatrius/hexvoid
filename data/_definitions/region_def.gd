class_name RegionDef extends DataDef
## A kind of region on the map of the world, such as desert or sea. The kind can be
## seen from far away; what a region of it holds has to be scouted.

enum Look { BARE, TREES, FIRS, DUNES, PEAKS }
enum Place {
	BELT, ## Everywhere between two latitudes, wherever nothing else is.
	HIGHLAND, ## Where the land lies highest, in any latitude.
	SEA, ## Where it lies lowest. Nobody can live there.
}

@export var place := Place.BELT
## For a belt: from 0.0 at the top of the world down to 1.0 at the bottom.
@export_range(0.0, 1.0) var latitude_from := 0.0
@export_range(0.0, 1.0) var latitude_to := 1.0
## Climates of the land in it, from the top down.
@export var climates: Array[TerrainMap.Climate] = []
@export var look := Look.BARE
## Rations it takes to cross it.
@export_range(1, 10) var travel_cost := 1
## Share of its land under mountains. Below zero it is the usual one of the climate.
@export_range(-1.0, 0.8, 0.01) var mountain_share := -1.0

@export_group("To be scouted")
## How often its soil is poor, normal or rich, compared to each other.
@export var soil_weights: Dictionary[TerrainMap.Soil, float] = {}
@export_range(0.0, 1.0) var river_chance := 0.5
## What can be in its mountains, and how many kinds of it there are.
@export var ores: Array[ResourceDef] = []
@export var fewest_ores := 1
@export var most_ores := 3

@export_group("Names")
## Every region gets one start and one end, such as "Frost" and "mere".
@export var name_starts: PackedStringArray = []
@export var name_ends: PackedStringArray = []


func is_sea() -> bool:
	return place == Place.SEA

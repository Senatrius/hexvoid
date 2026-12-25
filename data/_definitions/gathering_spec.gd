class_name GatheringSpec extends Resource
## A building whose workers take things from the land around it, or dig up what
## lies below it. A carrier brings them to the camp.

@export var tile_range := 0
@export var resource_tiles: Array[TileDef] = []
## Ripe tiles a worker takes in one go.
@export var tiles_per_trip := 1
## Times faster that tiles in reach grow.
@export var growth_factor := 1.0

@export_group("Mining")
## Works the deposit it stands on, without any tiles.
@export var digs_deposit := false
## Pieces of a second, unexpected kind for each piece of the first.
@export var second_deposit_share := 0.0

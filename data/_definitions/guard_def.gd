class_name GuardDef extends DataDef
## Whoever keeps others away from a place on the map of the world, such as wolves.
## The name is meant for sentences: "guarded by wolves".

enum Look { BEASTS, PEOPLE }

@export var look := Look.BEASTS
## Kinds of regions they live in. Empty means any land.
@export var regions: Array[RegionDef] = []
## Only at relics, and nobody else is there.
@export var guards_relics := false
## Never on the map of the world, only on the floors of a [DelveDef].
@export var only_below := false
## Compared to others at the same distance from home.
@export_range(0.1, 10.0, 0.05) var strength := 1.0

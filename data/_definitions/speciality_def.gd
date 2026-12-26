class_name SpecialityDef extends DataDef
## What one region does better than any other. Counts for the settlement there.

@export var modifiers: Array[ModifierDef] = []
## Kinds of regions that can have it.
@export var regions: Array[RegionDef] = []
## Only where there is a river.
@export var needs_river := false

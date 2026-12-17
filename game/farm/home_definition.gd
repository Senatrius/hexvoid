class_name HomeDefinition
extends BuildingTier
## Something a hut can be rebuilt into.

@export_group("Home")
## Room for workers, replacing that of the previous home.
@export_range(1, 1000, 1, "or_greater") var housing := 7
## Replaces the needs of the previous home.
@export var needs: HomeNeeds

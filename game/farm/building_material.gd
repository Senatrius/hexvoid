class_name BuildingMaterial
extends Resource
## Something that has to be built into every building of a kind from a certain
## number on. This is how later buildings need more than the first ones did. New
## ones are entries like this in farm_balance.tres.

## The kind of building that needs it.
@export var place := ResearchDefinition.Place.FARMSTEADS
## Limits CRAFT_BUILDINGS to one kind. Empty means all of them.
@export var craft_building: CraftBuildingDefinition
## The craft building whose product is needed.
@export var made_by: CraftBuildingDefinition
## The first building that needs it: 3 is the third of its kind.
@export_range(1, 100, 1, "or_greater") var first_at := 3
@export_range(1, 10000, 1, "or_greater") var amount := 10
## Each further building needs this many times more.
@export_range(1.0, 10.0, 0.01) var growth := 3.0


func get_amount(owned: int) -> int:
	return 0 if owned + 1 < first_at else ceili(amount * pow(growth, owned + 1 - first_at))

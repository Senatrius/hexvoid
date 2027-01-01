class_name MegaprojectDef extends DataDef
## Something so large that it stands on the map of the world and takes the goods of
## many settlements. What it gives multiplies with everything else, other than most
## bonuses, which add up with others of their kind.

enum Kind {
	PLACE, ## Stands on a few regions the player picks.
	ROAD, ## Grows from settlement to settlement, as far as the player likes.
}

@export var kind := Kind.PLACE
## All of these megaprojects have to be finished before this one can be started. A script
## with a list of its own kind would never be freed, so the type is a wider one.
@export var needs: Array[DataDef] = []
## What the whole of it gives everywhere.
@export var modifiers: Array[ModifierDef] = []

@export_group("What it changes")
## Shows every region of the world, as if scouts had been there.
@export var reveals_world := false
## Rivers and the sea are as good as a road from then on.
@export var opens_waters := false
## Joined settlements share their stores, and what one kind of settlement is good at
## counts in all of them.
@export var unites_settlements := false

@export_group("Place")
@export var parts: Array[MegaprojectPart] = []
## At least one of its regions has to be next to the sea.
@export var only_by_sea := false

@export_group("Road")
## For one region of easy land. Harder land costs as many times more as rations to
## cross it.
@export var region_cost: Dictionary[ResourceDef, float] = {}
## The same for the sea, which takes bridges.
@export_range(1, 20) var sea_factor := 4
## It counts as finished once it joins this many settlements. It can still grow then.
@export_range(2, 20) var settlements_to_join := 4


func get_regions(at: Vector2i) -> Array[Vector2i]:
	var regions: Array[Vector2i] = []
	for part in parts:
		regions.append(at + part.offset)
	return regions


## What everything together takes. Nothing for a road, where that depends on the way.
func get_whole_cost() -> Dictionary[ResourceDef, float]:
	var cost: Dictionary[ResourceDef, float] = {}
	for part in parts:
		Amounts.add_all(cost, part.cost)
	return cost

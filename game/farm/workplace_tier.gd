class_name WorkplaceTier
extends BuildingTier
## A better farmstead, lumber camp, mine or craft building. It can do something
## the plain one can't, while upgrades only make things faster or bigger.

enum Ability {
	FIELDS_PER_TRIP, ## Ripe fields a farm worker harvests in one go.
	FOREST_REGROWTH, ## How many times faster trees in reach grow back.
	SECOND_MINERAL, ## Share of dug up pieces that come with one of another mineral.
	PRODUCTS_PER_BATCH, ## Products made from the ingredients for one.
}

@export_group("Workplace")
## The craft building this is a better version of. Empty for other workplaces.
@export var craft_building: CraftBuildingDefinition
@export var ability := Ability.FIELDS_PER_TRIP
@export_range(0.0, 100.0, 0.05, "or_greater") var amount := 1.0
## Short text for the player about the ability.
@export var description := ""

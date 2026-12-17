class_name UpgradeDefinition
extends Resource
## One upgrade line that can be bought level by level. Applies to the whole
## settlement. The craft building that lists it supplies the currency.

enum Effect {
	GROWTH_SPEED, ## Share added to farmland's natural growth speed. Clicks stay the same.
	SOIL_YIELD, ## Share of the soil's basic food added to every harvest.
	FARMSTEAD_REACH, ## Hexes added to every farmstead's reach.
	HARVEST_SPEED, ## Share added to the speed of farm workers.
	WOOD_PER_CHOP, ## Wood added to every chop.
	HUT_HOUSING, ## Workers added to every hut's room.
}

@export var display_name := ""
## Short text for the player about what one level does.
@export var description := ""
@export var effect := Effect.GROWTH_SPEED
@export var amount_per_level := 1.0
@export_range(1, 100, 1, "or_greater") var max_level := 1
@export_range(1, 10000, 1, "or_greater") var base_cost := 5
## Each level costs this many times more than the one before.
@export_range(1.0, 10.0, 0.01) var cost_growth := 2.0

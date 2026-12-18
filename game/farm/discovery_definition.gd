class_name DiscoveryDefinition
extends Resource
## Something the settlement learns once and for all. Tiers and craft buildings
## that name it can't be built before. New ones are a file like this, listed in
## farm_balance.tres.

## Something that has to stand on the map before the discovery can be made.
enum Place { ANYWHERE, HOME_IN_COLD, FIELD_IN_HOT, FIELD_BY_MOUNTAIN, MINE_ON_LANDMARK }
## What a discovery changes besides unlocking what names it.
enum Effect {
	NONE,
	## Homes in the cold burn this share less fuel.
	COLD_HEATING,
	## Fields in the heat grow this much faster on their own.
	HOT_GROWTH,
	## Fields next to a mountain give this much more food per harvest.
	MOUNTAIN_FIELD_FOOD,
	## Every worker works this share faster.
	WORK_SPEED,
	## Homes need this share less food.
	FOOD_NEEDS,
}

## Saves refer to this. Never change it once players have saves.
@export var id: StringName
@export var display_name := ""
## Short text for the player about what it allows.
@export var description := ""
## Discoveries that have to come first. Each sits next to this one on the grid.
@export var prerequisites: Array[DiscoveryDefinition] = []
## Its spot on the discovery grid, around the camp at (0, 0). It shows once
## something next to it is made, so nearby discoveries give a preview.
@export var grid_hex := Vector2i(1, 0)
@export var needs_place := Place.ANYWHERE
## For MINE_ON_LANDMARK: the landmark the mine has to stand on.
@export var landmark: LandmarkDefinition
@export var effect := Effect.NONE
@export var effect_amount := 0.0

@export_group("Cost")
## Paid with the product of balance.knowledge_source.
@export_range(0, 1000000, 1, "or_greater") var knowledge_cost := 50
## Products of craft buildings, besides knowledge.
@export var product_costs: Dictionary[CraftBuildingDefinition, int] = {}
@export var mineral_costs: Dictionary[MineralDefinition, int] = {}

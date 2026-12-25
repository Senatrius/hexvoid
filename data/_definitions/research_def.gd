class_name ResearchDef extends DataDef
## Something that can be bought again and again, for the whole world.

## What each level gives.
@export var modifiers: Array[ModifierDef] = []
## 0 means there is no last level.
@export_range(0, 100, 1, "or_greater") var max_level := 1
## Price of the first level. Each next one costs cost_growth times more.
@export var cost: Dictionary[ResourceDef, float] = {}
@export_range(1.0, 10.0, 0.01) var cost_growth := 2.0


## Whether it improves [param building] in particular, not just everything.
func is_for(building: BuildingDef) -> bool:
	return modifiers.any(func(modifier: ModifierDef) -> bool:
		if modifier.targets.is_empty():
			return false
		return modifier.is_for(building) or (building.gathering != null \
				and building.gathering.resource_tiles.any(modifier.is_for)))

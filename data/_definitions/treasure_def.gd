class_name TreasureDef extends DataDef
## Something from the depths that makes one single building better: the one the player
## puts it into. There is one of each. Found again, it grows stronger.

## Ids or groups of the buildings it can be put into.
@export var fits_into: Array[StringName] = []
## What it does there. At higher levels all of it is more.
@export var modifiers: Array[ModifierDef] = []
## Share of the first level that every further one adds.
@export_range(0.0, 1.0, 0.05) var level_share := 0.25
## What it does, for the player: "{percent}% more ..." or "{count} more ..." with the
## number of its first bonus.
@export var effect := ""


func fits(building: BuildingDef) -> bool:
	return building.get_groups().any(
			func(group: StringName) -> bool: return fits_into.has(group))


## Times as strong as on the first level.
func get_strength(level: int) -> float:
	return 1.0 + level_share * (level - 1)


## For bonuses that are whole numbers, such as hexes, half of one rounds up.
func describe(level: int) -> String:
	var amount := absf(modifiers[0].amount) * get_strength(level)
	return effect.format({"percent": roundi(amount * 100.0), "count": roundi(amount)})

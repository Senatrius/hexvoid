class_name TradeValues extends RefCounted
## What things are worth to travellers, in the currency they pay with.

## What the work on a product adds to what goes into it.
const WORK_FACTOR := 2.0

var _recipes: Array[RecipeDef] = []


func _init(recipes: Array[RecipeDef]) -> void:
	_recipes = recipes


## As set in its file, or worked out from what goes into making it.
func get_value(resource: ResourceDef) -> float:
	if resource.trade_value > 0.0:
		return resource.trade_value
	for recipe in _recipes:
		if recipe.output.has(resource):
			var worth := 0.0
			for part in recipe.input:
				worth += recipe.input[part] * get_value(part)
			return maxf(worth * WORK_FACTOR / recipe.output[resource], 1.0)
	return 1.0

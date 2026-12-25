class_name ProductionSpec extends Resource
## A building that turns resources into others.

## The player picks one of these for each building.
@export var recipes: Array[RecipeDef] = []
## Times more made from the same ingredients.
@export var output_factor := 1.0

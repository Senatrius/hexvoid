class_name BuildingGoods extends RefCounted
## What goes into a building and what comes out of it, whatever kind it is.

var _mining: Mining
var _production: Production


func _init(mining: Mining, production: Production) -> void:
	_mining = mining
	_production = production


## The main one first. Empty for buildings nobody works in.
func get_products(building: BuildingInstance) -> Array[ResourceDef]:
	var products: Array[ResourceDef] = []
	var definition := building.definition
	if definition.production != null:
		products.assign(_production.get_batch(building).keys())
	elif definition.is_mine():
		products.assign(_mining.get_output_per_piece(building).keys())
	elif definition.gathering != null:
		for tile in definition.gathering.resource_tiles:
			products.append_array(tile.yields.keys())
	return products


func get_ingredients(building: BuildingInstance) -> Array[ResourceDef]:
	var ingredients: Array[ResourceDef] = []
	if building.definition.production != null:
		ingredients.assign(_production.get_recipe(building).input.keys())
	return ingredients

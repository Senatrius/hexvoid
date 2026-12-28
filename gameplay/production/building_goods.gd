class_name BuildingGoods extends RefCounted
## What goes into a building and what comes out of it, whatever kind it is.

var _gathering: Gathering
var _mining: Mining
var _production: Production


func _init(gathering: Gathering, mining: Mining, production: Production) -> void:
	_gathering = gathering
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


## As long as it lacks nothing and its carrier keeps up.
func get_output_per_minute(building: BuildingInstance) -> Dictionary[ResourceDef, float]:
	if building.definition.production != null:
		return _production.get_output_per_minute(building)
	if building.definition.is_mine():
		return _mining.get_output_per_minute(building)
	return _gathering.get_output_per_minute(building)


func get_ingredients(building: BuildingInstance) -> Array[ResourceDef]:
	var ingredients: Array[ResourceDef] = []
	if building.definition.production != null:
		ingredients.assign(_production.get_recipe(building).input.keys())
	return ingredients

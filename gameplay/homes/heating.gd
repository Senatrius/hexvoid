class_name Heating extends RefCounted
## How much fuel homes burn, depending on the climate and what stands around them.

var _map: RegionMap
var _buildings: Buildings
var _modifiers: Modifiers
var _rules: HomeRules


func _init(map: RegionMap, buildings: Buildings, modifiers: Modifiers, rules: HomeRules) -> void:
	_map = map
	_buildings = buildings
	_modifiers = modifiers
	_rules = rules


## Fuel compared with a lone home on temperate land. Neighbours keep it warm.
func get_factor(hex: Vector2i) -> float:
	var warmth := 0.0
	for near in HexMath.neighbors(hex):
		var building := _buildings.get_at(near)
		if building != null:
			warmth += building.definition.warmth
	return _rules.climate_heating.get(_map.get_climate(hex), 1.0) \
			* _modifiers.get_factor(ModifierDef.Stat.HEATING, null, hex) \
			* maxf(1.0 - warmth, _rules.least_heating_share)

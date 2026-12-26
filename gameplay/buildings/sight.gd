class_name Sight extends RefCounted
## How far the buildings of one settlement see, and shows the land they do.

var _map: WorldMap
var _buildings: Buildings
var _modifiers: Modifiers
var _rules: ExplorationRules


func _init(map: WorldMap, buildings: Buildings, modifiers: Modifiers,
		rules: ExplorationRules) -> void:
	_map = map
	_buildings = buildings
	_modifiers = modifiers
	_rules = rules
	modifiers.changed.connect(look_from_all)


func get_radius(building: BuildingInstance) -> int:
	var radius := building.definition.reveal_radius
	if building.position == _buildings.center:
		radius = maxi(radius, _rules.camp_sight)
	return radius + roundi(_modifiers.get_sum(ModifierDef.Stat.SIGHT, building.definition))


func look_from(building: BuildingInstance) -> void:
	_map.reveal_around(building.position, get_radius(building))


## Again after every new bonus, which can make all of them see further.
func look_from_all() -> void:
	for building in _buildings.get_all():
		look_from(building)


func look_from_tile(hex: Vector2i) -> void:
	_map.reveal_around(hex, _rules.tile_sight)

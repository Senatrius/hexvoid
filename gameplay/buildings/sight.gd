class_name Sight extends RefCounted
## How far the buildings of one settlement see, its great projects included, and
## shows the land they do.

var _map: RegionMap
var _buildings: Buildings
var _modifiers: Modifiers
var _projects: Projects
var _region: Vector2i
var _rules: ExplorationRules


func _init(map: RegionMap, buildings: Buildings, modifiers: Modifiers, projects: Projects,
		region: Vector2i, rules: ExplorationRules) -> void:
	_map = map
	_buildings = buildings
	_modifiers = modifiers
	_projects = projects
	_region = region
	_rules = rules
	modifiers.changed.connect(look_from_all)
	projects.changed.connect(look_from_all)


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
	for site in _projects.get_sites_in(_region):
		if site.is_finished():
			for hex in site.get_hexes():
				_map.reveal_around(hex, site.definition.reveal_radius)


## Settlers have been to the ruins of a wonder on their land.
func look_from_ruin(hexes: Array[Vector2i]) -> void:
	for hex in hexes:
		_map.reveal_around(hex, _rules.ruin_sight)


func look_from_tile(hex: Vector2i) -> void:
	_map.reveal_around(hex, _rules.tile_sight)

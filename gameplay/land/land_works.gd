class_name LandWorks extends RefCounted
## What the buildings of one settlement do to the land around them: vents keep it
## warm, channels bring it water, great projects cover it. [RegionMap] knows what that means for the land.

## A vent that gets less than the first share of what it uses goes out, and starts
## again above the second. The gap keeps the land from freezing and thawing all the
## time.
const GOES_OUT_BELOW := 0.25
const STARTS_ABOVE := 0.75

var _map: RegionMap
var _buildings: Buildings
var _upkeep: Upkeep
var _projects: Projects
var _region: Vector2i
# Set of kinds of buildings that are out for lack of fuel.
var _resting: Dictionary[BuildingDef, bool] = {}


func _init(map: RegionMap, buildings: Buildings, upkeep: Upkeep, projects: Projects,
		region: Vector2i) -> void:
	_map = map
	_buildings = buildings
	_upkeep = upkeep
	_projects = projects
	_region = region
	buildings.changed.connect(_update_map)
	projects.changed.connect(_update_projects)


func tick(_delta: float) -> void:
	var has_changed := false
	for building in _buildings.get_all():
		var definition := building.definition
		if definition.warms_land == 0:
			continue
		var share := _upkeep.get_share(definition)
		if is_resting(definition) and share > STARTS_ABOVE:
			_resting.erase(definition)
			has_changed = true
		elif not is_resting(definition) and share < GOES_OUT_BELOW:
			_resting[definition] = true
			has_changed = true
	if has_changed:
		_update_map()


## Whether all buildings of this kind are out for lack of fuel.
func is_resting(definition: BuildingDef) -> bool:
	return _resting.has(definition)


func to_save_data() -> Dictionary:
	return {"resting": _resting.keys().map(
			func(definition: BuildingDef) -> String: return String(definition.id))}


func load_save_data(data: Dictionary, catalog: Catalog) -> void:
	for id: String in data.get("resting", []):
		if catalog.buildings.has(StringName(id)):
			_resting[catalog.buildings[StringName(id)]] = true
	_update_projects()


func _update_projects() -> void:
	var covered: Dictionary[Vector2i, bool] = {}
	for site in _projects.get_sites_in(_region):
		for hex in site.get_hexes():
			covered[hex] = true
	_map.set_project_hexes(covered)
	_update_map()


func _update_map() -> void:
	var warmed: Dictionary[Vector2i, bool] = {}
	var channels: Dictionary[Vector2i, bool] = {}
	for building in _buildings.get_all():
		var definition := building.definition
		if definition.carries_water:
			channels[building.position] = true
		if definition.warms_land > 0 and not is_resting(definition):
			for hex in HexMath.hexes_in_range(building.position, definition.warms_land):
				warmed[hex] = true
	for site in _projects.get_sites_in(_region):
		if site.definition.carries_water and site.is_finished():
			for hex in site.get_hexes():
				channels[hex] = true
	_map.set_land_works(warmed, channels)

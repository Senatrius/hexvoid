class_name LandWorks extends RefCounted
## What the buildings of one settlement do to the land around them: vents keep it
## warm, channels bring it water. [WorldMap] knows what that means for the land.

## A vent that gets less than the first share of what it uses goes out, and starts
## again above the second. The gap keeps the land from freezing and thawing all the
## time.
const GOES_OUT_BELOW := 0.25
const STARTS_ABOVE := 0.75

var _map: WorldMap
var _buildings: Buildings
var _upkeep: Upkeep
# Set of kinds of buildings that are out for lack of fuel.
var _resting: Dictionary[BuildingDef, bool] = {}


func _init(map: WorldMap, buildings: Buildings, upkeep: Upkeep) -> void:
	_map = map
	_buildings = buildings
	_upkeep = upkeep
	buildings.changed.connect(_update_map)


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
	_update_map()


func _update_map() -> void:
	var warmed: Array[Vector2i] = []
	var channels: Array[Vector2i] = []
	for building in _buildings.get_all():
		var definition := building.definition
		if definition.carries_water:
			channels.append(building.position)
		if definition.warms_land > 0 and not is_resting(definition):
			warmed.append_array(HexMath.hexes_in_range(building.position, definition.warms_land))
	_map.set_land_works(_buildings.center, warmed, channels)

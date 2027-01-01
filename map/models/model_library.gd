class_name ModelLibrary extends RefCounted
## Finds the model for everything on the map: the one somebody made, if there is
## one, or else the simple shape built in code. Each is only made once.

## So neighbouring forests and mountains don't all look the same.
const VARIANTS := 4

var _style: MapStyle
# By definition, by the function that makes it, or by the name of a part of the land.
var _models: Dictionary[Variant, MapModel] = {}


func _init(style: MapStyle) -> void:
	_style = style


## [param size] is only for buildings that grow in place.
func get_building(definition: DataDef, size := 0) -> MapModel:
	if definition.map_model != null or size == 0:
		return _find(definition, definition.map_model, BuildingModels.build.bind(definition))
	return _find("%s %d" % [definition.id, size], null,
			BuildingModels.build.bind(definition, size))


## What stands around a building, or null if nothing does. A model somebody made
## brings its own. [param variant] can be any number.
func get_yard(definition: DataDef, variant: int) -> MapModel:
	if definition.map_model != null or not YardModels.has(definition.id):
		return null
	var number := variant % VARIANTS
	return _find("yard %s %d" % [definition.id, number], null,
			YardModels.build.bind(definition.id, number))


func get_landmark(definition: LandmarkDef) -> MapModel:
	return _find(definition, definition.map_model, PlaceModels.landmark.bind(definition))


## A whole great project, or null if it has neither a model nor a shape of its own.
func get_project(definition: ProjectDef) -> MapModel:
	if definition.map_model == null and not ProjectModels.has(definition.id):
		return null
	return _find(definition, definition.map_model, ProjectModels.build.bind(definition.id))


## The same for something on the map of the world.
func get_megaproject(definition: MegaprojectDef) -> MapModel:
	if definition.map_model == null and not MegaprojectModels.has(definition.id):
		return null
	return _find(definition, definition.map_model, MegaprojectModels.build.bind(definition.id))


## One hex of a great project that has nothing of its own.
func get_project_block() -> MapModel:
	return _find(&"project_block", null, BuildingModels.project_block)


## What grows or lies on a whole hex. [param variant] can be any number.
func get_tile(tile: TileDef, variant: int, is_cold: bool) -> MapModel:
	if tile.map_model != null:
		return _find(tile, tile.map_model, Callable())
	match tile.origin:
		TileDef.Origin.PLANTED:
			return _find(&"crops", null, LandModels.crops)
		TileDef.Origin.FORESTS:
			var number := variant % VARIANTS
			return _find("forest %d %s" % [number, is_cold], null,
					LandModels.forest.bind(number, is_cold))
	return get_heaps(variant)


func get_heaps(variant: int) -> MapModel:
	var number := variant % VARIANTS
	return _find("heaps %d" % number, null, LandModels.heaps.bind(number))


func get_mountain(variant: int) -> MapModel:
	if _style.mountain_model != null:
		return _find(&"mountain", _style.mountain_model, Callable())
	var number := variant % VARIANTS
	return _find("mountain %d" % number, null, LandModels.mountain.bind(number))


func get_ground() -> MapModel:
	return _find(&"ground", _style.ground_model, LandModels.ground)


func get_water() -> MapModel:
	return _find(&"water", _style.water_model, LandModels.water)


## Anything that only has a shape built in code.
func get_plain(make: Callable) -> MapModel:
	return _find(make, null, make)


func _find(key: Variant, scene: PackedScene, make: Callable) -> MapModel:
	if not _models.has(key):
		_models[key] = MapModel.from_scene(scene) if scene != null \
				else MapModel.from_mesh(make.call())
	return _models[key]

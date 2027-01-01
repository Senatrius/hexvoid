class_name ModelLibrary extends RefCounted
## Finds the model for everything on the map: the one in [ModelFiles], if somebody made
## one, or else the simple shape built in code. Each is only made once.

## Of simple shapes, so neighbouring forests and mountains don't all look the same.
const LOOKS := 4

var _files: ModelFiles
# Simple shapes, by name and look.
var _shapes: Dictionary[String, MapModel] = {}
# By the function that makes the shape.
var _names: Dictionary[Callable, String] = {}


func _init(files := ModelFiles.new()) -> void:
	_files = files


## Whether somebody made a model for it.
func is_made(model_name: String) -> bool:
	return _files.has(model_name)


## [param variant] can be any number, and decides between several looks. [param size]
## is only for buildings that grow in place.
func get_building(definition: DataDef, variant := 0, size := 0) -> MapModel:
	# A size without a model looks like the one before.
	for smaller in range(size, -1, -1):
		var model_name := ModelNames.of_size(definition, smaller)
		for made: String in [model_name + ModelNames.WHOLE_TILE, model_name]:
			if is_made(made):
				return _find(made, variant, Callable())
	return _find(ModelNames.of_size(definition, size), variant,
			BuildingModels.build.bind(definition, size))


## What stands around a building. Nothing if its model brings its own.
func get_yard(definition: DataDef, variant: int) -> Array[YardModels.Prop]:
	if is_made(ModelNames.of(definition) + ModelNames.WHOLE_TILE):
		return []
	return YardModels.get_props(definition.id, variant % LOOKS)


func get_landmark(definition: LandmarkDef) -> MapModel:
	return _find(ModelNames.of(definition), 0, PlaceModels.landmark.bind(definition))


## A whole great project, or null if it has neither a model nor a shape of its own.
func get_project(definition: ProjectDef) -> MapModel:
	if not is_made(ModelNames.of(definition)) and not ProjectModels.has(definition.id):
		return null
	return _find(ModelNames.of(definition), 0, ProjectModels.build.bind(definition.id))


## The same for something on the map of the world.
func get_megaproject(definition: MegaprojectDef) -> MapModel:
	if not is_made(ModelNames.of(definition)) and not MegaprojectModels.has(definition.id):
		return null
	return _find(ModelNames.of(definition), 0, MegaprojectModels.build.bind(definition.id))


## What grows or lies on a whole hex.
func get_tile(tile: TileDef, variant: int, is_cold: bool) -> MapModel:
	match tile.origin:
		TileDef.Origin.PLANTED:
			return _find(ModelNames.of(tile), variant, LandModels.crops)
		TileDef.Origin.FORESTS:
			return _find(ModelNames.FIR_FOREST if is_cold else ModelNames.of(tile), variant,
					LandModels.forest.bind(is_cold), LOOKS)
	return _find(ModelNames.of(tile), variant, LandModels.heaps, LOOKS)


func get_mountain(variant: int) -> MapModel:
	return _find("land/mountain", variant, LandModels.mountain, LOOKS)


## Anything else, by the function that makes its simple shape.
func get_plain(make: Callable, variant := 0) -> MapModel:
	if not _names.has(make):
		_names[make] = ModelNames.of_shape(make)
	return _find(_names[make], variant, make)


# With more than one look, [param make] takes the number of the look.
func _find(model_name: String, variant: int, make: Callable, looks := 1) -> MapModel:
	var made := _files.find(model_name)
	if not made.is_empty():
		return made[variant % made.size()]
	var key := model_name if looks == 1 else "%s %d" % [model_name, variant % looks]
	if not _shapes.has(key):
		_shapes[key] = MapModel.from_mesh(
				make.call() if looks == 1 else make.call(variant % looks))
	return _shapes[key]

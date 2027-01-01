class_name ModelNames
## What the model of each thing is called: its folder and name inside
## [constant ModelFiles.FOLDER], such as "buildings/hut". Everything that is drawn on
## the map has one.

## Added to the name of a building whose model brings its own yard.
const WHOLE_TILE := "_tile"
const FIR_FOREST := "land/forest_cold"
## Takes a colour on the map, such as that of the ground or of what it carries. Only
## materials marked with [constant MapModel.TINT] do.
const TINTED: Array[String] = [
	"buildings/project_block", "land/channel_arm_water", "land/channel_middle_water",
	"land/fog", "land/ford", "land/forest", "land/forest_cold", "land/grain_field",
	"land/ground", "land/ice", "land/mountain", "land/paving", "land/road", "land/rocks",
	"land/sands", "land/trail", "land/water", "places/ore", "places/person",
	"places/star_piece", "world/beast", "world/dunes", "world/fir_woods",
	"world/leafy_woods", "world/lump", "world/river", "world/ruined_houses",
]
## All of these do too: grey while they are ruins or unfinished.
const TINTED_FOLDERS: Array[String] = ["wonders", "megaprojects"]


static func of(definition: DataDef) -> String:
	return "%s/%s" % [_get_folder(definition), definition.id]


## For one that grows in place, counted from 0.
static func of_size(definition: DataDef, size: int) -> String:
	return of(definition) if size == 0 else "%s_size_%d" % [of(definition), size]


## For a shape that is a function without parameters.
static func of_shape(make: Callable) -> String:
	var script: Script = make.get_object()
	return "%s/%s" % [script.get_script_constant_map().get("FOLDER", "markers"),
			make.get_method()]


static func is_tinted(model_name: String) -> bool:
	return model_name in TINTED or model_name.get_slice("/", 0) in TINTED_FOLDERS


## By name, the functions that make the simple shape: one for each of its looks.
static func get_all(catalog: Catalog) -> Dictionary[String, Array]:
	var all: Dictionary[String, Array] = {}
	var buildings: Array = catalog.buildings.values()
	buildings.append(catalog.rules.camp)
	for building: BuildingDef in buildings:
		# Channels are put together from pieces, see [LandModels].
		if building.carries_water:
			continue
		for size in BuildingModels.LARGEST + 1 if building.grows_in_place else 1:
			all[of_size(building, size)] = [BuildingModels.build.bind(building, size)]
	for landmark: LandmarkDef in catalog.landmarks.values():
		all[of(landmark)] = [PlaceModels.landmark.bind(landmark)]
	for project: ProjectDef in catalog.projects.values() + catalog.wonders.values():
		all[of(project)] = [ProjectModels.build.bind(project.id)] \
				if ProjectModels.has(project.id) else []
	for megaproject: MegaprojectDef in catalog.megaprojects.values():
		if megaproject.kind == MegaprojectDef.Kind.PLACE:
			all[of(megaproject)] = [MegaprojectModels.build.bind(megaproject.id)] \
					if MegaprojectModels.has(megaproject.id) else []
	for tile: TileDef in catalog.tiles.values():
		# What holds several harvests, such as game and fish, isn't drawn.
		if tile.capacity == 1:
			all[of(tile)] = _get_tile_looks(tile)
	all[FIR_FOREST] = _get_looks(LandModels.forest.bind(true))
	all["land/mountain"] = _get_looks(LandModels.mountain)
	# Each has its own FOLDER.
	for script: Script in [BuildingModels, LandModels, WallModels, PropModels, PlaceModels,
			WorldModels, DelveModels]:
		for make in _get_shapes(script):
			# Crops are found by the field they grow on.
			if make != LandModels.crops:
				all[of_shape(make)] = [make]
	return all


static func _get_folder(definition: DataDef) -> String:
	if definition is TileDef:
		return "land"
	if definition is LandmarkDef:
		return "landmarks"
	if definition is WonderDef:
		return "wonders"
	if definition is ProjectDef:
		return "projects"
	if definition is MegaprojectDef:
		return "megaprojects"
	return "buildings"


static func _get_tile_looks(tile: TileDef) -> Array[Callable]:
	match tile.origin:
		TileDef.Origin.PLANTED:
			return [LandModels.crops]
		TileDef.Origin.FORESTS:
			return _get_looks(LandModels.forest.bind(false))
	return _get_looks(LandModels.heaps)


static func _get_looks(make: Callable) -> Array[Callable]:
	var looks: Array[Callable] = []
	for look in ModelLibrary.LOOKS:
		looks.append(func() -> ArrayMesh: return make.call(look))
	return looks


# Every public function without parameters that makes a mesh.
static func _get_shapes(script: Script) -> Array[Callable]:
	var shapes: Array[Callable] = []
	for method in script.get_script_method_list():
		if method.args.is_empty() and method.return.class_name == &"ArrayMesh" \
				and not method.name.begins_with("_"):
			shapes.append(Callable(script, method.name))
	return shapes

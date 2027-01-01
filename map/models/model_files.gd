class_name ModelFiles extends RefCounted
## The models somebody made, found by folder and name: "buildings/hut.glb" is the hut,
## "hut_1.glb" and "hut_2.glb" are two looks for it. See README.md in the folder. Each
## is only loaded once something wants to show it.

const FOLDER := "res://assets/models"
## Scenes, which is what a .glb is once Godot has imported it, and single meshes.
const KINDS: Array[String] = ["glb", "gltf", "blend", "fbx", "tscn", "scn", "res", "tres", "obj"]

# By name without the number of a look.
var _paths: Dictionary[String, PackedStringArray] = {}
var _loaded: Dictionary[String, Array] = {}


func _init(folder := FOLDER) -> void:
	_look_into(folder, "")


func has(model_name: String) -> bool:
	return not find(model_name).is_empty()


## All looks of a model, none if nobody made one.
func find(model_name: String) -> Array:
	if not _paths.has(model_name):
		return []
	if not _loaded.has(model_name):
		_loaded[model_name] = _load_all(_paths[model_name])
	return _loaded[model_name]


## Also of models that nothing in the game asks for.
func get_names() -> Array[String]:
	return _paths.keys()


func get_paths(model_name: String) -> PackedStringArray:
	return _paths.get(model_name, PackedStringArray())


# Asks Godot instead of the disk, because an exported game has no .glb files any more.
func _look_into(folder: String, prefix: String) -> void:
	var files := ResourceLoader.list_directory(folder)
	files.sort()
	for file in files:
		if file.ends_with("/"):
			_look_into(folder.path_join(file), prefix + file)
		elif file.get_extension().to_lower() in KINDS:
			var model_name := prefix + _without_number(file.get_basename())
			if not _paths.has(model_name):
				_paths[model_name] = PackedStringArray()
			_paths[model_name].append(folder.path_join(file))


# "hut_2" is a look of "hut", but "storehouse_size_2" is a model of its own.
static func _without_number(file_name: String) -> String:
	var end := file_name.get_slice("_", file_name.get_slice_count("_") - 1)
	var start := file_name.trim_suffix("_" + end)
	return start if end.is_valid_int() and not start.ends_with("_size") else file_name


static func _load_all(paths: PackedStringArray) -> Array[MapModel]:
	var models: Array[MapModel] = []
	for path in paths:
		var model := MapModel.from_resource(load(path))
		if model == null:
			push_error("%s has no mesh in it, so it isn't shown" % path)
		else:
			models.append(model)
	return models

extends TestCase
## Panels and views have few tests of their own. This at least notices when one of them
## doesn't load any more.

const FOLDERS: Array[String] = ["res://data/_definitions", "res://game", "res://gameplay",
		"res://map", "res://prototypes", "res://tools"]


func test_every_script_and_scene_loads() -> void:
	var count := 0
	for folder in FOLDERS:
		for path in _get_files(folder):
			if path.get_extension() == "gd":
				var script := load(path) as GDScript
				check(script != null and (script.can_instantiate() or script.is_abstract()), path)
				count += 1
			elif path.get_extension() == "tscn":
				var scene := load(path) as PackedScene
				check(scene != null and scene.can_instantiate(), path)
	check(count > 100, "looked in the right folders")


func _get_files(folder: String) -> Array[String]:
	var files: Array[String] = []
	for file in DirAccess.get_files_at(folder):
		files.append(folder.path_join(file))
	for inner in DirAccess.get_directories_at(folder):
		files.append_array(_get_files(folder.path_join(inner)))
	return files

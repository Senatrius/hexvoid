extends SceneTree
## Loads every file in data/ and reports mistakes that Godot itself keeps quiet
## about: files that don't load, missing or doubled ids, properties the script no
## longer has, empty recipes and costs in resources that don't exist.
##
## Names none of the game's classes, so it works even while some don't compile:
## godot --headless -s res://tests/check_data.gd

const DATA_FOLDER := "res://data"
## What bonuses can be for besides ids, see BuildingDef.get_groups.
const GROUPS: Array[StringName] = [&"home", &"gathering", &"production", &"crafts", &"learning",
		&"food"]
## Kinds that players meet in lists, so each has to say what it is for.
const DESCRIBED: Array[StringName] = [&"ResourceDef", &"BuildingDef", &"DiscoveryDef",
		&"ResearchDef", &"ProjectDef", &"WonderDef", &"RegionDef", &"SpecialityDef", &"OutpostDef",
		&"CallingDef", &"PlaceDef", &"LandmarkDef", &"MegaprojectDef",
		&"DelveDef", &"TreasureDef", &"GuardDef"]

var _problems := 0
# By kind and id, the file that has it.
var _ids: Dictionary[String, String] = {}
# By file, the ids that its bonuses are for.
var _targets: Dictionary[String, Array] = {}
# By id of a building, the id of its better version.
var _better: Dictionary[StringName, StringName] = {}
# By spot on the discovery grid, the file that has it.
var _grid: Dictionary[Vector2i, String] = {}


func _init() -> void:
	var paths := _find_files(DATA_FOLDER)
	for path in paths:
		_check_file(path)
	_check_targets()
	print("%d data files, %d problems" % [paths.size(), _problems])
	quit(1 if _problems > 0 else 0)


func _find_files(folder: String) -> PackedStringArray:
	var result := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".tres"):
			result.append(folder.path_join(file))
	for child in DirAccess.get_directories_at(folder):
		result.append_array(_find_files(folder.path_join(child)))
	return result


func _check_file(path: String) -> void:
	var missing := _get_missing_links(path)
	if not missing.is_empty():
		_report(path, "links to missing files: " + ", ".join(missing))
		return
	var resource := load(path)
	if resource == null or resource.get_script() == null:
		_report(path, "doesn't load; its script has an error")
		return
	_check_unknown_properties(path, resource)
	# Rules have no id: each kind exists only once.
	if &"id" in resource:
		_check_names(path, resource)
	if &"fits_into" in resource:
		_targets[path] = resource.get(&"fits_into")
	if &"modifiers" in resource:
		_check_modifiers(path, resource)
	if _get_kind(resource) in DESCRIBED:
		_check_description(path, resource)
	match _get_kind(resource):
		&"RecipeDef":
			_check_recipe(path, resource)
		&"BuildingDef":
			_check_building(path, resource)
		&"DiscoveryDef":
			_check_discovery(path, resource)
		&"TileDef":
			_check_tile(path, resource)
		&"ResearchDef":
			_check_research(path, resource)
		&"OutpostDef":
			_check_outpost(path, resource)


func _get_kind(resource: Resource) -> StringName:
	return resource.get_script().get_global_name()


func _get_missing_links(path: String) -> PackedStringArray:
	var missing := PackedStringArray()
	for link in ResourceLoader.get_dependencies(path):
		# "uid::type::path", or just a path.
		var target := link.get_slice("::", link.get_slice_count("::") - 1)
		if not FileAccess.file_exists(target):
			missing.append(target)
	return missing


## Godot drops a property the script doesn't have without a word, and the next
## save in the editor deletes it from the file.
func _check_unknown_properties(path: String, resource: Resource) -> void:
	var known: Dictionary[String, bool] = {}
	for property in resource.get_property_list():
		known[property.name] = true
	var text := FileAccess.get_file_as_string(path)
	for line in text.get_slice("[resource]", 1).split("\n"):
		var name := line.get_slice(" = ", 0)
		if line.contains(" = ") and name.is_valid_ascii_identifier() and not known.has(name):
			_report(path, "'%s' isn't in %s and gets lost" % [
					name, resource.get_script().resource_path.get_file()])


func _check_names(path: String, def: Resource) -> void:
	var id: StringName = def.get(&"id")
	if id.is_empty():
		_report(path, "has no id")
		return
	if String(def.get(&"display_name")).is_empty():
		_report(path, "has no display name")
	var key := "%s/%s" % [_get_kind(def), id]
	if _ids.has(key):
		_report(path, "has the same id as %s" % _ids[key])
	else:
		_ids[key] = path


func _check_description(path: String, def: Resource) -> void:
	if (def.get(&"description") as String).strip_edges().is_empty():
		_report(path, "has no description")


func _check_recipe(path: String, recipe: Resource) -> void:
	if recipe.get(&"input").is_empty():
		_report(path, "uses nothing")
	if recipe.get(&"output").is_empty():
		_report(path, "makes nothing")


## A text that promises another percentage than its bonuses give.
func _check_research(path: String, research: Resource) -> void:
	var given: Array = research.get(&"modifiers").map(
			func(modifier: Resource) -> int: return roundi(absf(modifier.get(&"amount")) * 100.0))
	for found in RegEx.create_from_string("(\\d+)%").search_all(research.get(&"description")):
		if not given.has(int(found.get_string(1))):
			_report(path, "says %s, but gives %s" % [found.get_string(), given])


func _check_outpost(path: String, outpost: Resource) -> void:
	if outpost.get(&"gathers") == null:
		_report(path, "gathers nothing")
	if outpost.get(&"regions").is_empty():
		_report(path, "can't stand anywhere")


func _check_modifiers(path: String, def: Resource) -> void:
	for modifier: Resource in def.get(&"modifiers"):
		if modifier.get(&"amount") == 0.0:
			_report(path, "has a bonus of nothing")
		_targets.get_or_add(path, []).append_array(modifier.get(&"targets"))


## Bonuses name things by id, so a typing mistake would just do nothing.
func _check_targets() -> void:
	for path in _targets:
		for target: StringName in _targets[path]:
			if not GROUPS.has(target) and not _ids.has("BuildingDef/%s" % target) \
					and not _ids.has("TileDef/%s" % target):
				_report(path, "has a bonus for '%s', which doesn't exist" % target)
			# Improving a building must not take a bonus away from it.
			if _better.has(target) and not _targets[path].has(_better[target]):
				_report(path, "has a bonus for '%s', but not for its better version '%s'" % [
						target, _better[target]])


## A tile the player pays for must not stand still wherever it may be planted.
func _check_tile(path: String, tile: Resource) -> void:
	for pair: Array in [[&"allowed_climate", &"climate_growth"], [&"allowed_soil", &"soil_growth"]]:
		for kind: int in tile.get(pair[0]):
			if tile.get(pair[1]).get(kind, 1.0) <= 0.0:
				_report(path, "allows %d in %s but never grows there" % [kind, pair[0]])


func _check_discovery(path: String, discovery: Resource) -> void:
	var hex: Vector2i = discovery.get(&"hex")
	if _grid.has(hex):
		_report(path, "is on the same spot as %s" % _grid[hex])
	_grid[hex] = path


func _check_building(path: String, building: Resource) -> void:
	var tier: int = building.get(&"tier")
	var next: Resource = building.get(&"tier_upgrade")
	if next != null and next.get(&"tier") <= tier:
		_report(path, "is tier %d but upgrades to %s, tier %d" % [
				tier, next.get(&"id"), next.get(&"tier")])
	if next != null:
		_better[building.get(&"id")] = next.get(&"id")
	if building.get(&"housing") != null and building.get(&"pop_capacity") <= 0:
		_report(path, "is a home without room for anyone")


func _report(path: String, problem: String) -> void:
	_problems += 1
	print("%s: %s" % [path.trim_prefix(DATA_FOLDER + "/"), problem])

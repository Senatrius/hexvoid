extends SceneTree
## Looks through assets/models: what is there already, what nothing in the game asks
## for, and what doesn't fit.
##
## godot --headless -s res://tools/models/check_models.gd
## With "-- missing" it also lists everything that still has a simple shape.

## Much more than that on every hex, and large maps get slow.
const MANY_TRIANGLES := 2000
## A little over the edge of the hex doesn't matter.
const REACH := 1.1


func _init() -> void:
	# The tree has to be running before anything can be loaded that uses it.
	_check.call_deferred()


func _check() -> void:
	var files := ModelFiles.new()
	var names := ModelNames.get_all(Catalog.load_all())
	var problems := 0
	var made_count := 0
	for file_name in files.get_names():
		var model_name := file_name.trim_suffix(ModelNames.WHOLE_TILE)
		if not names.has(model_name):
			# Materials may lie next to the models that use them.
			if load(files.get_paths(file_name)[0]) is Material:
				continue
			print("? %s: nothing in the game has this name" % file_name)
			problems += 1
			continue
		made_count += 1
		var made := files.find(file_name)
		if made.is_empty():
			problems += 1
		for model: MapModel in made:
			print("+ %s: %d triangles" % [file_name, model.count_triangles()])
			for problem in _get_problems(model_name, model):
				print("    " + problem)
				problems += 1
	print("%d of %d models made, %d problems" % [made_count, names.size(), problems])
	if "missing" in OS.get_cmdline_user_args():
		for model_name in names:
			if not files.has(model_name) and not files.has(model_name + ModelNames.WHOLE_TILE):
				print("- " + model_name)
	quit()


func _get_problems(model_name: String, model: MapModel) -> Array[String]:
	var problems: Array[String] = []
	var box := model.get_aabb()
	if model.count_triangles() > MANY_TRIANGLES:
		problems.append("more than %d triangles" % MANY_TRIANGLES)
	# Projects, wonders and megaprojects stand on several hexes.
	if model_name.get_slice("/", 0) not in ["projects", "wonders", "megaprojects"] \
			and maxf(maxf(-box.position.x, box.end.x), maxf(-box.position.z, box.end.z)) > REACH:
		problems.append("reaches over the edge of its hex: %.1f wide, %.1f deep"
				% [box.size.x, box.size.z])
	if ModelNames.is_tinted(model_name) and not model.is_tinted():
		problems.append("gets a colour on the map, but no material is called ...%s" % MapModel.TINT)
	return problems

extends TestCase
## Models somebody made, which replace the shapes built in code.

const FOLDER := "user://test_models"

var hut := _make_building(&"hut")


func test_a_file_replaces_the_shape_with_its_name() -> void:
	_start()
	check_equal(_get_width(ModelLibrary.new(ModelFiles.new(FOLDER)).get_building(hut)) > 1.5, false,
			"from code at first")
	_save("buildings/hut.tscn", _make_scene(2.0))
	var library := ModelLibrary.new(ModelFiles.new(FOLDER))
	var model := library.get_building(hut)
	check_near(_get_width(model), 2.0, "then the one from the file")
	check_equal(model.parts[0].place.origin, Vector3(1, 2, 0), "where it is in the scene")
	check(library.get_building(hut) == model, "loaded only once")
	check_equal(library.get_yard(hut, 0).size(), YardModels.get_props(&"hut", 0).size(),
			"things around it stay")


func test_a_mesh_works_too() -> void:
	_start()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _make_box(3.0).get_mesh_arrays())
	_save("walls/palisade.res", mesh)
	check_near(_get_width(ModelLibrary.new(ModelFiles.new(FOLDER)).get_plain(WallModels.palisade)),
			3.0, "for a shape without a definition")


func test_a_whole_tile_has_no_yard() -> void:
	_start()
	_save("buildings/hut_tile.tscn", _make_scene(2.0))
	var library := ModelLibrary.new(ModelFiles.new(FOLDER))
	check_near(_get_width(library.get_building(hut)), 2.0, "it is used")
	check(library.get_yard(hut, 0).is_empty(), "and brings its own yard")


func test_numbers_are_looks() -> void:
	_start()
	_save("land/mountain_1.tscn", _make_scene(1.0))
	_save("land/mountain_2.tscn", _make_scene(2.0))
	var library := ModelLibrary.new(ModelFiles.new(FOLDER))
	check_near(_get_width(library.get_mountain(0)), 1.0, "the first")
	check_near(_get_width(library.get_mountain(1)), 2.0, "the second")
	check(library.get_mountain(2) == library.get_mountain(0), "and round again")


func test_a_size_without_a_model_looks_like_the_one_before() -> void:
	_start()
	_save("buildings/hut.tscn", _make_scene(1.0))
	_save("buildings/hut_size_2.tscn", _make_scene(2.0))
	var library := ModelLibrary.new(ModelFiles.new(FOLDER))
	for size: Array in [[0, 1.0], [1, 1.0], [2, 2.0], [3, 2.0]]:
		check_near(_get_width(library.get_building(hut, 0, size[0])), size[1], "size %d" % size[0])


func test_only_marked_materials_take_a_colour() -> void:
	var skin := StandardMaterial3D.new()
	skin.resource_name = "skin"
	var clothes := StandardMaterial3D.new()
	clothes.resource_name = "clothes_tint"
	clothes.albedo_texture = PlaceholderTexture2D.new()
	for material: StandardMaterial3D in [skin, clothes]:
		var mesh := _make_box(1.0)
		mesh.material = material
		var model := MapModel.from_resource(mesh)
		var used: StandardMaterial3D = model.parts[0].mesh.surface_get_material(0)
		check_equal(used.vertex_color_use_as_albedo, material == clothes, material.resource_name)
		check_equal(used.albedo_texture, material.albedo_texture, "the texture stays")
	check(not clothes.vertex_color_use_as_albedo, "the file itself isn't changed")


func test_hidden_and_empty_scenes_show_nothing() -> void:
	var top := Node3D.new()
	check(MapModel.from_resource(_pack(top)) == null, "nothing in it")
	var hidden := MeshInstance3D.new()
	hidden.mesh = _make_box(1.0)
	hidden.visible = false
	top = Node3D.new()
	top.add_child(hidden)
	hidden.owner = top
	check(MapModel.from_resource(_pack(top)) == null, "only something hidden")


## Or nobody could find out what to call the file for it.
func test_every_shape_has_a_name_that_works() -> void:
	var catalog := Catalog.load_all()
	var names := ModelNames.get_all(catalog)
	for model_name in names:
		check(not names[model_name].is_empty(), "%s has a shape" % model_name)
		check_equal(ModelFiles._without_number(model_name.get_file()), model_name.get_file(),
				"%s isn't taken for a look" % model_name)
	for model_name: String in ModelNames.TINTED + ["buildings/hut", "buildings/storehouse_size_3",
			"props/barrels", "walls/stone_gate", "world/wagon", "delves/ice_cave",
			"wonders/lost_city", "megaprojects/capital", "projects/great_gate"]:
		check(names.has(model_name), model_name)


func _start() -> void:
	_remove(FOLDER)


func _save(path: String, resource: Resource) -> void:
	var full_path := FOLDER.path_join(path)
	DirAccess.make_dir_recursive_absolute(full_path.get_base_dir())
	# Tests use the same names again, so nothing may come from the last one.
	resource.take_over_path(full_path)
	ResourceSaver.save(resource, full_path)


func _remove(folder: String) -> void:
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	for inside in DirAccess.get_directories_at(folder):
		_remove(folder.path_join(inside))
		DirAccess.remove_absolute(folder.path_join(inside))


# A box inside another node, off to the side.
func _make_scene(width: float) -> PackedScene:
	var top := Node3D.new()
	var holder := Node3D.new()
	holder.position.y = 2.0
	var body := MeshInstance3D.new()
	body.mesh = _make_box(width)
	body.position.x = 1.0
	top.add_child(holder)
	holder.add_child(body)
	holder.owner = top
	body.owner = top
	return _pack(top)


func _pack(top: Node) -> PackedScene:
	var scene := PackedScene.new()
	scene.pack(top)
	top.free()
	return scene


func _get_width(model: MapModel) -> float:
	return model.parts[0].mesh.get_aabb().size.x


static func _make_box(width: float) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, 1, 1)
	return mesh


static func _make_building(id: StringName) -> BuildingDef:
	var definition := BuildingDef.new()
	definition.id = id
	return definition

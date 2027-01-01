extends TestCase
## Models for the map, and layers that place them.

var library := ModelLibrary.new(load("res://map/map_style.tres"))


func test_everything_in_the_game_has_a_model() -> void:
	var catalog := Catalog.load_all()
	var definitions: Array[DataDef] = []
	definitions.append_array(catalog.buildings.values())
	definitions.append(catalog.rules.camp)
	for definition in definitions:
		_check_model(library.get_building(definition), definition.id)
	for landmark: LandmarkDef in catalog.landmarks.values():
		_check_model(library.get_landmark(landmark), landmark.id)
	for tile: TileDef in catalog.tiles.values():
		_check_model(library.get_tile(tile, 12345, true), tile.id)


## Or a wonder would stick out over fields and houses next to it. A little doesn't matter.
func test_wonders_have_a_shape_that_stays_on_their_hexes() -> void:
	for wonder: WonderDef in Catalog.load_all().wonders.values():
		var model := library.get_project(wonder)
		check(model != null, "%s has a shape" % wonder.id)
		if model == null:
			continue
		_check_model(model, wonder.id)
		_check_stays_on(model, wonder.shape, wonder.id)


func test_megaprojects_have_a_shape() -> void:
	for megaproject: MegaprojectDef in Catalog.load_all().megaprojects.values():
		if megaproject.kind == MegaprojectDef.Kind.PLACE:
			var model := library.get_megaproject(megaproject)
			check(model != null, "%s has a shape" % megaproject.id)
			if model != null:
				_check_model(model, megaproject.id)
				_check_stays_on(model, megaproject.get_regions(Vector2i.ZERO), megaproject.id)


func test_models_fit_on_a_hex() -> void:
	for definition: BuildingDef in Catalog.load_all().buildings.values():
		var box := library.get_building(definition).parts[0].mesh.get_aabb()
		check(box.position.y > -0.2, "%s stands on the ground" % definition.id)
		check(maxf(-box.position.x, box.end.x) < 1.0 and maxf(-box.position.z, box.end.z) < 1.0,
				"%s stays on its hex" % definition.id)


func test_yards_fit_on_a_hex_and_differ() -> void:
	for definition: BuildingDef in Catalog.load_all().buildings.values():
		var looks: Dictionary[PackedVector3Array, bool] = {}
		for variant in ModelLibrary.VARIANTS:
			var yard := library.get_yard(definition, variant)
			if yard == null:
				continue
			var points: PackedVector3Array = \
					yard.parts[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			looks[points] = true
			for near in HexMath.NEIGHBOR_OFFSETS:
				var way := MapLayer.get_center(near).normalized()
				check(Array(points).all(func(point: Vector3) -> bool:
					return point.dot(way) < LandModels.HEX_EDGE), "%s keeps within" % definition.id)
		check(looks.size() != 1, "%s doesn't always look the same" % definition.id)


func test_a_model_of_its_own_has_no_yard() -> void:
	var definition := BuildingDef.new()
	definition.id = &"hut"
	check(library.get_yard(definition, 0) != null, "the simple shape has one")
	definition.map_model = PackedScene.new()
	check(library.get_yard(definition, 0) == null, "a model brings its own")


func test_models_can_be_moved_and_resized() -> void:
	var model := LowPoly.new()
	model.place = Transform3D(Basis.from_scale(Vector3(2, 1, 1)), Vector3(3, 0, 0))
	var box := model.box(Vector3.ZERO, Vector3.ONE, Color.WHITE).build().get_aabb()
	check(box.is_equal_approx(AABB(Vector3(2, 0, -0.5), Vector3(2, 1, 1))), "twice as wide, aside")


func test_faces_look_outwards() -> void:
	var mesh := LowPoly.new().box(Vector3.ZERO, Vector3.ONE, Color.WHITE).build()
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in points.size():
		check(normals[i].dot(points[i] - Vector3(0, 0.5, 0)) > 0.0, "corner %d" % i)


func test_a_scene_replaces_the_shape_from_code() -> void:
	var top := Node3D.new()
	var holder := Node3D.new()
	holder.position.y = 2.0
	var body := MeshInstance3D.new()
	body.mesh = BoxMesh.new()
	body.position.x = 1.0
	var paint := StandardMaterial3D.new()
	body.set_surface_override_material(0, paint)
	top.add_child(holder)
	holder.add_child(body)
	holder.owner = top
	body.owner = top
	var definition := BuildingDef.new()
	definition.id = &"hut"
	definition.map_model = PackedScene.new()
	definition.map_model.pack(top)
	top.free()
	var model := library.get_building(definition)
	check_equal(model.parts.size(), 1, "one mesh")
	check_equal(model.parts[0].place.origin, Vector3(1, 2, 0), "where it is in the scene")
	check(model.parts[0].mesh.surface_get_material(0) is StandardMaterial3D, "with its material")
	check(library.get_building(definition) == model, "made only once")


func test_buildings_show_once_they_are_built() -> void:
	var game := TestWorld.new().start()
	var layer: BuildingLayer = _show(BuildingLayer.new(), game)
	var hut := library.get_building(game.data.building(&"hut"))
	check(not layer._copies.has(hut), "no hut yet")
	game.put(&"hut", Vector2i(1, 0))
	layer._process(0.0)
	check_equal(layer._copies[hut].places.size(), 1, "there it is")
	check_equal(layer._copies[hut].drawn[0].instance_count, 1, "and drawn")
	game.settlement.buildings.remove(Vector2i(1, 0))
	layer._process(0.0)
	check_equal(layer._copies[hut].drawn[0].instance_count, 0, "gone again")
	layer.free()


func test_only_known_land_is_shown() -> void:
	var game := TestWorld.new().start()
	var layer: LandLayer = _show(LandLayer.new(), game)
	var ground := library.get_ground()
	var before := layer._copies[ground].places.size()
	check_equal(before, game.settlement.map.revealed.size(), "what is known")
	game.settlement.map.reveal_around(TestWorld.CAMP, 8)
	layer._process(0.0)
	check(layer._copies[ground].places.size() > before, "more after exploring")
	layer.free()


func test_crops_grow_on_the_map() -> void:
	var game := TestWorld.new().start()
	var layer: GrowthLayer = _show(GrowthLayer.new(), game)
	var field := game.data.tile(&"field")
	var crops := layer._growing.filter(func(growth: GrowthLayer.Growth) -> bool:
		return growth.tile == field)
	check_equal(crops.size(), 1, "the first field")
	var low := layer._get_place(crops[0]).basis.y.length()
	game.settlement.land.set_amount(field, crops[0].hex, 1.0)
	layer._process(1.0)
	check(layer._get_place(crops[0]).basis.y.length() > low, "ripe crops are taller")
	layer.free()


func test_bridges_meet_on_a_landing() -> void:
	var middle := Vector2i(3, 0)
	var game := TestWorld.new().with_water([middle]).start()
	game.world.bonuses.set_source(Bonuses.Source.DISCOVERY, &"a",
			[TestData.modifier(ModifierDef.Stat.WATER_SPEED, 99.0)])
	var layer: RoadLayer = _show(RoadLayer.new(), game)
	_walk(game, [middle + Vector2i(1, 0), middle, middle + Vector2i(-1, 0)])
	layer._process(0.0)
	check_equal(_count(layer, LandModels.bridge), 2, "straight across")
	check_equal(_count(layer, LandModels.landing), 0, "without a stop")
	check_equal(_count(layer, LandModels.road), 2, "and road on both shores")
	_walk(game, [middle + Vector2i(0, 1), middle, middle + Vector2i(-1, 0)])
	layer._process(0.0)
	check_equal(_count(layer, LandModels.bridge), 0, "now three ways meet")
	check_equal(_count(layer, LandModels.landing), 1, "on one landing")
	check_equal(_count(layer, LandModels.bridge_from_landing), 3, "a bridge to each")
	check_equal(_count(layer, LandModels.landing_railing), 3, "railings on the rest")
	layer.free()


func test_roads_are_dotted_through_fields() -> void:
	var game := TestWorld.new().start()
	var layer: RoadLayer = _show(RoadLayer.new(), game)
	var middle := Vector2i(3, 0)
	var field := game.data.tile(&"field")
	game.settlement.land.clear(middle)
	_walk(game, [middle + Vector2i(1, 0), middle, middle + Vector2i(-1, 0)])
	layer._process(0.0)
	var roads := _count(layer, LandModels.road)
	check_equal(_count(layer, LandModels.trail), 0, "open land")
	game.settlement.land.plant(field, middle)
	layer._process(0.0)
	check_equal(_count(layer, LandModels.trail), 2, "in and out of the field")
	check_equal(_count(layer, LandModels.road), roads - 2, "instead of the road")
	game.settlement.land.clear(middle)
	layer._process(0.0)
	check_equal(_count(layer, LandModels.trail), 0, "a road again without the field")
	layer.free()


func test_mountains_stay_low_in_front_of_things() -> void:
	var mountain := Vector2i(3, 0)
	var behind := mountain + Vector2i(0, -1)
	var game := TestWorld.new()
	for hex: Vector2i in [mountain, mountain + Vector2i(1, 0)]:
		game.terrain.soil.erase(hex)
		game.terrain.mountains[hex] = true
	game.start()
	var layer: MountainLayer = _show(MountainLayer.new(), game)
	check(layer._get_size(mountain).y > MountainLayer.LOWEST + 0.1, "taller in a range")
	game.settlement.land.clear(behind)
	game.put(&"hut", behind)
	check_near(layer._get_size(mountain).y, MountainLayer.LOWEST, "a hut behind it")
	game.settlement.map.revealed.erase(behind)
	check(layer._get_size(mountain).y > MountainLayer.LOWEST + 0.1, "nothing known there")
	layer.free()


func test_water_knows_its_shores() -> void:
	var hex := Vector2i(2, 1)
	var nowhere := func(_near: Vector2i) -> bool: return false
	var everywhere := func(_near: Vector2i) -> bool: return true
	var right := func(near: Vector2i) -> bool: return near == hex + HexMath.NEIGHBOR_OFFSETS[0]
	check_equal(MapLayer.get_shore_mask(hex, nowhere), 0.0, "open sea")
	check_equal(MapLayer.get_shore_mask(hex, everywhere), 1.0, "a pond")
	check_equal(roundi(MapLayer.get_shore_mask(hex, right) * 63.0), 1, "the first bit")


func test_the_town_gets_walls_as_it_grows() -> void:
	var game := TestWorld.new().start()
	var style: MapStyle = load("res://map/map_style.tres")
	var layer: WallLayer = _show(WallLayer.new(), game)
	var hexes := HexMath.nearest_hexes(TestWorld.CAMP, style.stone_wall_from)
	for i in range(1, hexes.size()):
		check_equal(_count(layer, WallModels.palisade) > 0, i >= style.palisade_from,
				"logs with %d hexes" % i)
		game.settlement.land.clear(hexes[i])
		game.put(&"hut", hexes[i])
		layer._process(0.0)
	check_equal(_count(layer, WallModels.palisade), 0, "logs make way")
	var walls := _count(layer, WallModels.stone_wall)
	check(walls > 0, "for stone")
	var side: Array = HexOutline.get_sides(game.settlement.buildings.get_town())[0]
	_walk(game, [side[0], side[1], side[1] * 2 - side[0]])
	layer._process(0.0)
	check_equal(_count(layer, WallModels.stone_gate), 1, "a gate for the road")
	check_equal(_count(layer, WallModels.stone_wall), walls - 1, "in place of a wall")
	layer.free()


func _walk(game: TestWorld, way: Array[Vector2i]) -> void:
	var traffic := Traffic.new()
	traffic.add_way(way, game.settlement.buildings, 100.0)
	game.settlement.roads.wear(traffic)


func _count(layer: MapLayer, shape: Callable) -> int:
	var model := library.get_plain(shape)
	return layer._copies[model].places.size() if layer._copies.has(model) else 0


func _show(layer: MapLayer, game: TestWorld) -> MapLayer:
	layer.setup(library, load("res://map/map_style.tres"))
	layer.show_world(game.world)
	layer._process(0.0)
	return layer


func _check_model(model: MapModel, what: StringName) -> void:
	check(not model.parts.is_empty() and model.parts[0].mesh.get_surface_count() > 0,
			"%s has one" % what)


# A little over the edge doesn't matter.
func _check_stays_on(model: MapModel, hexes: Array[Vector2i], id: StringName) -> void:
	var middle := Vector2.ZERO
	for hex in hexes:
		middle += HexMath.to_pixel(hex, 1.0) / hexes.size()
	var points: PackedVector3Array = model.parts[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var outside := Array(points).filter(func(point: Vector3) -> bool:
		var inwards := Vector2(point.x, point.z).move_toward(middle, 0.25)
		return not hexes.has(HexMath.from_pixel(inwards, 1.0)))
	check(outside.is_empty(), "%s: %d of %d points stick out" % [id, outside.size(), points.size()])

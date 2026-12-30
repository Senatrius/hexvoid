extends TestCase

## As large as the land of a region.
const SIZE := 3000


func test_climate_comes_in_bands_from_top_to_bottom() -> void:
	var terrain := _generate(1)
	var last := -1
	for y in range(-31, 32):
		if terrain.has_hex(Vector2i(-floori(y / 2.0), y)):
			var band := TerrainMap.CLIMATE_ORDER.find(
					terrain.get_climate(Vector2i(-floori(y / 2.0), y)))
			check(band >= last, "row %d isn't colder than the one above" % y)
			last = band
	check_equal(last, TerrainMap.CLIMATE_ORDER.size() - 1, "all five are there")


func test_every_map_has_the_same_shares() -> void:
	var first := _generate(1)
	var second := _generate(2)
	check_equal(first.mountains.size(), second.mountains.size(), "mountains")
	check_equal(first.soil.size() + first.mountains.size() + first.water.size(), SIZE,
			"every hex is one of the three")
	for hex in first.forests:
		check(first.soil.has(hex), "forests grow on land")


func test_rivers_run_from_the_mountains_off_the_map() -> void:
	for map_seed in 8:
		var terrain := _generate(map_seed)
		for river in _get_rivers(terrain):
			check(river.any(func(hex: Vector2i) -> bool:
				return HexMath.neighbors(hex).any(func(near: Vector2i) -> bool:
					return terrain.mountains.has(near))), "map %d: starts at a mountain" % map_seed)
			check(river.any(func(hex: Vector2i) -> bool:
				return HexMath.neighbors(hex).any(func(near: Vector2i) -> bool:
					return not terrain.has_hex(near))), "map %d: leaves the map" % map_seed)


func test_every_camp_has_water_near() -> void:
	var catalog := Catalog.load_all()
	for map_seed in 12:
		var terrain := _generate(map_seed)
		var camp := StartingLayout.generate(terrain, map_seed, catalog).settlement_hex
		check(terrain.soil.has(camp), "map %d: stands on land" % map_seed)
		check(terrain.water.keys().any(func(hex: Vector2i) -> bool:
			return HexMath.distance(hex, camp) <= StartingLayout.WATER_MAX_DISTANCE),
				"map %d: near water" % map_seed)


func test_every_camp_has_room_to_grow() -> void:
	var catalog := Catalog.load_all()
	for map_seed in 12:
		var terrain := _generate(map_seed)
		var camp := StartingLayout.generate(terrain, map_seed, catalog).settlement_hex
		check(StartingLayout._count_room(terrain, camp) >= StartingLayout.MIN_ROOM,
				"map %d: open land around it" % map_seed)


func test_basic_minerals_are_near_but_not_in_view() -> void:
	var catalog := Catalog.load_all()
	for map_seed in 12:
		var layout := StartingLayout.generate(_generate(map_seed), map_seed, catalog)
		for resource in catalog.get_deposits():
			if resource.max_camp_distance == 0:
				continue
			var distances := layout.deposits.keys().filter(func(hex: Vector2i) -> bool:
				return layout.deposits[hex] == resource).map(func(hex: Vector2i) -> int:
					return HexMath.distance(hex, layout.settlement_hex))
			check(distances.min() <= resource.max_camp_distance, "map %d: %s is near"
					% [map_seed, resource.id])
			check(distances.min() >= StartingLayout.CAVE_MIN_DISTANCE, "but has to be found")


func test_carriers_can_get_to_every_cave_and_landmark() -> void:
	var catalog := Catalog.load_all()
	for map_seed in 8:
		var terrain := _generate(map_seed)
		var layout := StartingLayout.generate(terrain, map_seed, catalog)
		var reachable := StartingLayout._find_reachable(terrain, layout.settlement_hex)
		for hex: Vector2i in layout.deposits.keys() + layout.landmarks.keys():
			check(StartingLayout._touches(reachable, hex), "map %d: a way to %s"
					% [map_seed, hex])


func test_landmarks_find_fitting_spots_away_from_the_camp() -> void:
	var catalog := Catalog.load_all()
	for map_seed in 5:
		var untouched := _generate(map_seed)
		var layout := StartingLayout.generate(_generate(map_seed), map_seed, catalog)
		check(layout.landmarks.size() >= 15, "map %d has nearly all" % map_seed)
		for hex in layout.landmarks:
			check(HexMath.distance(hex, layout.settlement_hex)
					>= StartingLayout.LANDMARK_MIN_DISTANCE, "not next to the camp")
			check(layout.landmarks[hex].any_climate
					or untouched.get_climate(hex) == layout.landmarks[hex].climate,
					"%s in its climate" % layout.landmarks[hex].id)


func test_landmarks_shape_the_land() -> void:
	var catalog := Catalog.load_all()
	var terrain := _generate(4)
	var layout := StartingLayout.generate(terrain, 4, catalog)
	for hex in layout.landmarks:
		var landmark := layout.landmarks[hex]
		match landmark.effect:
			LandmarkDef.Effect.DEPOSIT, LandmarkDef.Effect.OLD_DELVE:
				check(layout.deposits[hex] == landmark.mineral, "%s holds it" % landmark.id)
			LandmarkDef.Effect.WARM_LAND:
				for near in HexMath.hexes_in_range(hex, landmark.reach):
					check(not terrain.soil.has(near) or catalog.tiles[&"grain_field"].get_obstacle(
							terrain.ground[near], terrain.soil[near],
							TerrainMap.Climate.TEMPERATE) == TileDef.Obstacle.NONE,
							"crops fit at %s" % near)
			LandmarkDef.Effect.FROZEN_LAKE:
				check(not layout.ice.is_empty(), "ice")
			LandmarkDef.Effect.OLD_ROAD:
				check(not layout.old_roads.is_empty(), "road")


# Water that hangs together.
func _get_rivers(terrain: TerrainMap) -> Array[Array]:
	var rivers: Array[Array] = []
	var left := terrain.water.duplicate()
	while not left.is_empty():
		var river: Array[Vector2i] = [left.keys()[0]]
		left.erase(river[0])
		var i := 0
		while i < river.size():
			for near in HexMath.neighbors(river[i]):
				if left.erase(near):
					river.append(near)
			i += 1
		rivers.append(river)
	return rivers


func _generate(map_seed: int) -> TerrainMap:
	return TerrainMap.generate(HexMath.nearest_hexes(Vector2i.ZERO, SIZE), map_seed)

extends TestCase
## Land for new settlements, with the real data: it has to be what scouts promised,
## and somebody has to be able to live there.

const WORLDS := 4

var catalog := Catalog.load_all()


func test_the_land_is_what_scouts_said() -> void:
	for region in _get_some_of_each_kind():
		var land := RegionLand.make(region, catalog)
		var terrain := land.terrain
		var name := "%s (%s)" % [region.display_name, region.kind.id]
		check_equal(terrain.climates, region.kind.climates, name + " climate")
		check_equal(not terrain.water.is_empty(), region.has_river, name + " river")
		var found: Dictionary[ResourceDef, bool] = {}
		for hex in land.layout.deposits:
			if not land.layout.landmarks.has(hex):
				found[land.layout.deposits[hex]] = true
		for ore in region.ores:
			check(found.has(ore), "%s has %s" % [name, ore.id])
		check_equal(found.size(), region.ores.size(), name + " has nothing else")


func test_settlers_find_a_place_to_live() -> void:
	for region in _get_some_of_each_kind():
		var land := RegionLand.make(region, catalog)
		var name := "%s (%s)" % [region.display_name, region.kind.id]
		var camp := land.layout.settlement_hex
		check(land.terrain.soil.has(camp) and not land.terrain.forests.has(camp),
				name + " camp stands on open land")
		var room := HexMath.hexes_in_range(camp, 5).filter(func(hex: Vector2i) -> bool:
			return land.terrain.soil.has(hex)).size()
		check(room >= 20, "%s has room around the camp, %d hexes" % [name, room])


func test_the_same_region_always_has_the_same_land() -> void:
	var region := _get_some_of_each_kind()[0]
	check_equal(RegionLand.make(region, catalog).terrain.to_save_data(),
			RegionLand.make(region, catalog).terrain.to_save_data(), "land")
	check_equal(RegionLand.make(region, catalog).layout.to_save_data(),
			RegionLand.make(region, catalog).layout.to_save_data(), "what stands on it")


func test_soil_differs() -> void:
	var region: WorldRegion = _get_some_of_each_kind().filter(
			func(each: WorldRegion) -> bool: return each.kind.id == &"temperate")[0]
	region.soil = TerrainMap.Soil.POOR
	var poor := _count_rich(region)
	region.soil = TerrainMap.Soil.RICH
	check(_count_rich(region) > 3 * poor, "rich land has much more rich soil")


func _count_rich(region: WorldRegion) -> int:
	return RegionLand.make(region, catalog).terrain.soil.values().count(TerrainMap.Soil.RICH)


# Two of every kind from a few worlds.
func _get_some_of_each_kind() -> Array[WorldRegion]:
	var picked: Array[WorldRegion] = []
	for world_seed in WORLDS:
		var counts: Dictionary[RegionDef, int] = {}
		for region: WorldRegion in WorldMap.generate(world_seed, catalog).regions.values():
			if region.kind.is_sea() or region.hex == World.HOME \
					or counts.get(region.kind, 0) >= 2:
				continue
			counts[region.kind] = counts.get(region.kind, 0) + 1
			picked.append(region)
	return picked

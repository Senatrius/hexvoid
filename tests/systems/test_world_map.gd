extends TestCase
## The map of the world: how it is made and which ways lead through it.

const EAST := Vector2i(1, 0)
const FAR_EAST := Vector2i(2, 0)

var data := TestData.new()


func _init() -> void:
	data.add_regions()


func test_the_same_seed_gives_the_same_world() -> void:
	data.catalog.rules.world.sea_share = 0.2
	var first := WorldMap.generate(5, data.catalog).to_save_data()
	check_equal(WorldMap.generate(5, data.catalog).to_save_data(), first, "same seed")
	check(WorldMap.generate(6, data.catalog).to_save_data() != first, "another seed")


func test_home_is_known_and_the_rest_is_not() -> void:
	var map := WorldMap.generate(5, data.catalog)
	check_equal(map.regions.size(), HexMath.hexes_in_range(World.HOME, 3).size(), "size")
	for region: WorldRegion in map.regions.values():
		check_equal(region.is_scouted, region.hex == World.HOME, "scouted")
		check(region.hex == World.HOME or region.speciality != null, "best at something")
		check(region.hex == World.HOME or not region.ores.is_empty(), "something to dig for")


func test_the_cold_is_at_the_top() -> void:
	var map := WorldMap.generate(5, data.catalog)
	for region: WorldRegion in map.regions.values():
		if absi(region.hex.y) == 3:
			check_equal(region.kind.id, &"cold_land" if region.hex.y < 0 else &"warm_land",
					"kind at the edge")


func test_nobody_starts_on_an_island() -> void:
	data.catalog.rules.world.sea_share = 0.3
	for world_seed in 20:
		var map := WorldMap.generate(world_seed, data.catalog)
		var land := HexMath.neighbors(World.HOME).filter(func(hex: Vector2i) -> bool:
			return not map.get_region(hex).kind.is_sea())
		check(land.size() >= WorldMap.LAND_NEAR_HOME, "land next to home")


func test_ways_lead_through_scouted_land() -> void:
	var map := WorldMap.generate(5, data.catalog)
	check_equal(map.get_way(World.HOME, EAST, false).size(), 2, "next to home")
	check(map.get_way(World.HOME, FAR_EAST, false).is_empty(), "nobody knows the way")
	map.get_region(EAST).is_scouted = true
	check_equal(map.get_way(World.HOME, FAR_EAST, false), [World.HOME, EAST, FAR_EAST], "now")


func test_the_sea_takes_boats() -> void:
	var map := WorldMap.generate(5, data.catalog)
	map.get_region(EAST).kind = data.catalog.regions[&"sea"]
	check(map.get_way(World.HOME, FAR_EAST, false).is_empty(), "on foot")
	check_equal(map.get_way(World.HOME, FAR_EAST, true).size(), 3, "by boat")


func test_far_regions_lie_in_fog() -> void:
	data.catalog.rules.world.first_sight = 1
	var map := WorldMap.generate(5, data.catalog)
	check(map.get_region(EAST).is_seen, "next to home")
	check(not map.get_region(FAR_EAST).is_seen, "further away")
	check(not map.get_way(World.HOME, EAST, false, true).is_empty(), "scouts go where they see")
	check(map.get_way(World.HOME, FAR_EAST, false, true).is_empty(), "but not into the fog")
	check_equal(map.scout_around(EAST, 0, 1), 1, "one more region known")
	check(map.get_region(EAST).is_scouted and not map.get_region(FAR_EAST).is_scouted, "just that")
	check(map.get_region(FAR_EAST).is_seen, "and what lies behind it comes into sight")
	check_equal(map.scout_around(EAST, 0, 1), 0, "nothing new the second time")


func test_distances_match_the_ways() -> void:
	data.catalog.rules.world.sea_share = 0.3
	for world_seed in 5:
		var map := WorldMap.generate(world_seed, data.catalog)
		var distances := map.get_distances(World.HOME, false, true)
		for hex: Vector2i in map.regions:
			var way := map.get_way(World.HOME, hex, false, true)
			check_equal(way.size() - 1, distances.get(hex, -1), "steps to %s" % hex)


func test_only_places_with_people_have_names() -> void:
	var map := WorldMap.generate(5, data.catalog)
	check_equal(map.get_region(EAST).get_title(), map.get_region(EAST).kind.display_name, "no name")
	for hex: Vector2i in map.regions:
		map.name_region(hex)
	var names: Dictionary[String, bool] = {}
	for region: WorldRegion in map.regions.values():
		names[region.get_title()] = true
	check(names.size() >= 26, "different names, as long as there are enough")
	var before := map.get_region(EAST).display_name
	map.name_region(EAST)
	check_equal(map.get_region(EAST).display_name, before, "a name stays")


## Worlds used to be much smaller.
func test_an_old_world_gets_more_land_around_it() -> void:
	data.catalog.rules.world.radius = 2
	var small := WorldMap.generate(5, data.catalog)
	small.get_region(EAST).is_scouted = true
	small.name_region(EAST)
	var saved := small.to_save_data()
	for region: Dictionary in saved.regions:
		region.erase("is_seen")
	data.catalog.rules.world.radius = 6
	data.catalog.rules.world.sight = 2
	var map := WorldMap.from_save_data(saved, data.catalog)
	check_equal(map.regions.size(), HexMath.hexes_in_range(World.HOME, 6).size(), "bigger")
	check_equal(map.get_region(EAST).display_name, small.get_region(EAST).display_name,
			"the old part is the same")
	check(map.get_region(FAR_EAST).is_seen, "and still in sight")
	check(map.get_region(Vector2i(3, 0)).is_seen, "with a bit more")
	check(not map.get_region(Vector2i(5, 0)).is_seen, "the rest is fog")

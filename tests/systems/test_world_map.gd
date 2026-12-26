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

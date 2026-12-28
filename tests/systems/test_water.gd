extends TestCase
## Rivers and lakes, across the systems they touch.

const FAR := Vector2i(6, 0)
# Between the farm and the camp, with nothing on it.
const FORD := Vector2i(4, 0)
# In the middle row, which is temperate, and in the top row, which is freezing.
const LAKE := Vector2i(3, 0)
const COLD_LAKE := Vector2i(4, -8)

var game := TestWorld.new()


func test_nothing_is_built_or_planted_on_water() -> void:
	game.with_water([LAKE]).start()
	check(game.settlement.map.revealed.has(LAKE), "it can be seen")
	check(not game.settlement.construction.sites.is_free(LAKE), "but not used")
	check(game.settlement.construction.sites.is_free(LAKE + Vector2i(1, 0)), "the shore can")


func test_things_grow_faster_next_to_water() -> void:
	var watered := TestData.modifier(ModifierDef.Stat.GROWTH_SPEED, 0.5, [&"field"])
	watered.only_watered = true
	game.data.catalog.rules.land_modifiers = [watered]
	game.with_water([LAKE, LAKE + Vector2i(0, 1)]).start()
	var land := game.settlement.land
	var field := game.data.tile(&"field")
	check_near(land.get_expected_grow_seconds(field, Vector2i(0, 2)), 10.0, "dry land")
	check_near(land.get_expected_grow_seconds(field, Vector2i(2, 1)), 10.0 / 1.5,
			"next to two hexes of water it counts once")
	check(not game.settlement.map.is_watered(LAKE), "water itself isn't land")


func test_ice_waters_nothing_and_is_crossed_like_road() -> void:
	game.with_water([COLD_LAKE]).start()
	var map := game.settlement.map
	check_equal(map.get_climate(COLD_LAKE), TerrainMap.Climate.FREEZING, "up there")
	check(map.is_ice(COLD_LAKE) and not map.is_open_water(COLD_LAKE), "it froze over")
	check(not map.is_watered(COLD_LAKE + Vector2i(0, 1)), "ice waters nothing")
	check(game.settlement.roads.roads.has(COLD_LAKE), "carriers slide across")


func test_carriers_wade_until_there_are_bridges() -> void:
	# A river right across the map between the farm and the camp.
	var river: Array[Vector2i] = []
	for hex: Vector2i in game.terrain.soil:
		if hex.x == FORD.x:
			river.append(hex)
	var dry := TestWorld.new().start()
	dry.put(&"farm", FAR)
	game.with_water(river).start()
	game.put(&"farm", FAR)
	var ways := game.settlement.ways
	check(ways.get_way_to_camp(FAR).exists(), "a river stops nobody")
	check_near(ways.get_way_to_camp(FAR).seconds,
			dry.settlement.ways.get_way_to_camp(FAR).seconds + 2.0, "but takes 3 times as long")
	var crossing := Traffic.new()
	crossing.hexes[FORD] = 100.0
	game.settlement.roads.pave(crossing, 1000.0)
	check(ways.get_way_to_camp(FAR).seconds > dry.settlement.ways.get_way_to_camp(FAR).seconds,
			"wading makes no road")
	game.world.bonuses.set_source(Bonuses.Source.DISCOVERY, &"a",
			[TestData.modifier(ModifierDef.Stat.WATER_SPEED, 99.0)])
	check(ways.has_bridges(), "bridges")
	check_near(ways.get_way_to_camp(FAR).seconds,
			dry.settlement.ways.get_way_to_camp(FAR).seconds - 0.5, "as fast as road, not faster")


func test_huts_on_the_shore_catch_fish() -> void:
	var fish := game.data.add_fish()
	game.with_water([LAKE, COLD_LAKE]).start()
	var sites := game.settlement.construction.sites
	var fishery := game.data.building(&"fishery")
	check(sites.can_place(fishery, Vector2i(2, 0)), "next to water")
	check(not sites.can_place(fishery, Vector2i(1, 0)), "not further off")
	check(game.settlement.land.has(fish, COLD_LAKE), "fish live under ice too")
	game.put(&"fishery", Vector2i(2, 0), 1)
	TestWorld.advance(game.settlement.gathering, 7.0)
	check(game.settlement.stores.get_total(Vector2i(2, 0)) > 0.0, "a catch")
	check(game.settlement.land.get_amount(fish, LAKE) < 3.0, "which leaves fewer")
	TestWorld.advance(game.settlement.land, 30.0)
	check_near(game.settlement.land.get_amount(fish, LAKE), 3.0, "until they are back")


func test_water_is_saved_with_the_land() -> void:
	game.with_water([LAKE])
	var loaded := TerrainMap.from_save_data(game.terrain.to_save_data())
	check(loaded.water.has(LAKE) and loaded.has_hex(LAKE), "still there")
	var old := game.terrain.to_save_data()
	old.erase("water")
	check(TerrainMap.from_save_data(old).water.is_empty(), "older saves have none")

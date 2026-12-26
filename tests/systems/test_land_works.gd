extends TestCase
## Vents that warm cold land, and channels that bring it water.

# The top rows are freezing, the ones below them cold.
const VENT := Vector2i(4, -7)
const NEXT_TO_VENT := Vector2i(4, -6)
const LAKE := Vector2i(3, 0)

var game := TestWorld.new()
var field := game.data.tile(&"field")


func test_a_vent_thaws_the_land_around_it() -> void:
	game.data.add_vent()
	field.allowed_climate = [TerrainMap.Climate.TEMPERATE]
	game.terrain.soil[NEXT_TO_VENT] = TerrainMap.Soil.FROZEN
	game.terrain.ground[NEXT_TO_VENT] = TerrainMap.Ground.ROCK
	game.start().give({&"coal": 100})
	var map := game.settlement.map
	check(map.get_obstacle(field, NEXT_TO_VENT) != TileDef.Obstacle.NONE, "too cold before")
	game.put(&"vent", VENT)
	check_equal(map.get_climate(NEXT_TO_VENT), TerrainMap.Climate.TEMPERATE, "mild")
	check_equal(map.get_soil(NEXT_TO_VENT), TerrainMap.Soil.NORMAL, "thawed")
	check_equal(map.get_obstacle(field, NEXT_TO_VENT), TileDef.Obstacle.NONE, "crops grow")
	check(TerrainMap.is_cold(map.get_climate(VENT + Vector2i(0, 2))), "not further off")
	game.settlement.buildings.remove(VENT)
	check(TerrainMap.is_cold(map.get_climate(NEXT_TO_VENT)), "cold again without it")
	check_equal(map.get_soil(NEXT_TO_VENT), TerrainMap.Soil.FROZEN, "and frozen")


func test_vents_burn_fuel_and_go_out_without_it() -> void:
	var vent := game.data.add_vent()
	game.start().give({&"coal": 10})
	game.put(&"vent", VENT)
	TestWorld.advance(game.settlement, 5.0)
	check(game.get_amount(&"coal") < 6.0, "burns coal with nobody working there")
	check(not game.settlement.land_works.is_resting(vent), "still going")
	TestWorld.advance(game.settlement, 60.0)
	check(game.settlement.land_works.is_resting(vent), "out")
	check(TerrainMap.is_cold(game.settlement.map.get_climate(NEXT_TO_VENT)), "the land gets cold")
	game.give({&"coal": 500})
	TestWorld.advance(game.settlement, 60.0)
	check(not game.settlement.land_works.is_resting(vent), "goes on with new coal")
	check(not TerrainMap.is_cold(game.settlement.map.get_climate(NEXT_TO_VENT)), "warm again")


func test_vents_only_stand_on_cold_land_but_may_overlap() -> void:
	var vent := game.data.add_vent()
	game.start().give({&"coal": 100})
	game.settlement.map.reveal_around(TestWorld.CAMP, 8)
	var sites := game.settlement.construction.sites
	check(sites.can_place(vent, VENT), "cold")
	check(not sites.can_place(vent, Vector2i(2, 0)), "mild already")
	game.put(&"vent", VENT)
	check(sites.can_place(vent, NEXT_TO_VENT), "next to another vent")


func test_channels_lead_water_on() -> void:
	var channel := game.data.add_channel()
	game.with_water([LAKE]).start()
	var map := game.settlement.map
	var sites := game.settlement.construction.sites
	check(sites.can_place(channel, Vector2i(4, 0)), "from the lake")
	check(not sites.can_place(channel, Vector2i(5, 0)), "not from dry land")
	game.put(&"channel", Vector2i(4, 0))
	check(sites.can_place(channel, Vector2i(5, 0)), "from another channel")
	game.put(&"channel", Vector2i(5, 0))
	check(map.has_water(Vector2i(5, 0)) and map.is_watered(Vector2i(6, 0)), "water at the end")
	game.settlement.buildings.remove(Vector2i(4, 0))
	check(not map.has_water(Vector2i(5, 0)), "cut off")
	check(not map.is_watered(Vector2i(6, 0)), "so the land is dry")


func test_watered_sand_can_be_farmed() -> void:
	field.allowed_watered_ground = [TerrainMap.Ground.SAND]
	game.with_water([LAKE])
	for hex: Vector2i in [Vector2i(4, 0), Vector2i(5, 0)]:
		game.terrain.ground[hex] = TerrainMap.Ground.SAND
	game.start()
	check_equal(game.settlement.map.get_obstacle(field, Vector2i(4, 0)), TileDef.Obstacle.NONE, "wet")
	check_equal(game.settlement.map.get_obstacle(field, Vector2i(5, 0)), TileDef.Obstacle.GROUND, "dry")


func test_channels_are_no_town_and_stop_no_carriers() -> void:
	game.data.add_channel()
	game.start()
	game.put(&"farm", Vector2i(5, 0))
	for hex in HexMath.neighbors(Vector2i(5, 0)):
		game.put(&"channel", hex)
	check(game.settlement.ways.get_way_to_camp(Vector2i(5, 0)).exists(), "carriers step over")
	check(not game.put(&"channel", Vector2i(1, 0)).is_in_town, "next to the camp")

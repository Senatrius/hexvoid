extends TestCase

const FIELD := TestWorld.FIELD
const TREE := Vector2i(-3, 0)

var game := TestWorld.new().with_forests([TREE])
var land: Land
var field := game.data.tile(&"field")
var forest := game.data.tile(&"forest")
var wildlife := game.data.tile(&"game")


func test_fields_only_grow_near_a_farm() -> void:
	_start()
	TestWorld.advance(land, 20.0)
	check_equal(land.get_amount(field, FIELD), 0.0, "no farm")
	game.put(&"farm", Vector2i(4, 0))
	TestWorld.advance(land, 5.0)
	check_near(land.get_amount(field, FIELD), 0.5, "half of 10 s")
	TestWorld.advance(land, 20.0)
	check_equal(land.get_amount(field, FIELD), 1.0, "never more than ripe")


func test_clicks_grow_and_the_last_one_harvests() -> void:
	_start()
	for i in 4:
		game.settlement.click(FIELD)
	check_equal(game.get_amount(&"grain"), 0.0, "four of five")
	game.settlement.click(FIELD)
	check_equal(game.get_amount(&"grain"), 2.0, "harvested")
	check_equal(land.get_amount(field, FIELD), 0.0, "grows again")


func test_only_bonuses_change_what_a_harvest_gives() -> void:
	_start()
	var grain := game.data.resource(&"grain")
	var rich := Vector2i(0, 1)
	game.terrain.soil[rich] = TerrainMap.Soil.RICH
	check_equal(land.get_yield(field, rich)[grain], 2.0, "rich")
	check_equal(land.get_yield(field, FIELD)[grain], 2.0, "normal")
	game.world.modifiers.set_source(Modifiers.Source.RESEARCH, &"a",
			[TestData.modifier(ModifierDef.Stat.YIELD_SHARE, 0.5, [&"field"]),
			TestData.modifier(ModifierDef.Stat.YIELD, 1.0, [&"field"])])
	check_equal(land.get_yield(field, rich)[grain], 4.5, "(2 + 1) x 1.5")


func test_soil_decides_how_fast_fields_grow() -> void:
	game.terrain.soil[Vector2i(0, 2)] = TerrainMap.Soil.POOR
	game.terrain.soil[Vector2i(0, 1)] = TerrainMap.Soil.RICH
	_start()
	check_near(land.get_expected_grow_seconds(field, Vector2i(0, 1)), 5.0, "known before planting")
	game.put(&"farm", Vector2i(1, 1))
	game.plant([Vector2i(0, 1), Vector2i(0, 2)])
	check_near(land.get_grow_seconds(field, Vector2i(0, 1)), 5.0, "rich")
	check_near(land.get_grow_seconds(field, Vector2i(0, 2)), 20.0, "poor")
	check_near(land.get_grow_seconds(field, FIELD), 10.0, "normal")


func test_better_soil_speeds_up_what_already_grows() -> void:
	game.terrain.soil[FIELD] = TerrainMap.Soil.POOR
	_start()
	game.put(&"farm", Vector2i(4, 0))
	check_near(land.get_grow_seconds(field, FIELD), 20.0, "poor")
	game.terrain.soil[FIELD] = TerrainMap.Soil.NORMAL
	game.world.map.land_changed.emit()
	check_near(land.get_grow_seconds(field, FIELD), 10.0, "after clover made it better")


func test_climate_and_bonuses_change_growth_but_not_clicks() -> void:
	_start()
	var cold := Vector2i(0, -4)
	game.put(&"farm", Vector2i(0, -3))
	game.plant([cold])
	check_near(land.get_grow_seconds(field, cold), 20.0, "half as fast in the cold")
	game.world.modifiers.set_source(Modifiers.Source.RESEARCH, &"a",
			[TestData.modifier(ModifierDef.Stat.GROWTH_SPEED, 1.0, [&"field"])])
	check_near(land.get_grow_seconds(field, cold), 10.0, "twice as fast with research")
	land.click(field, cold)
	check_near(land.get_amount(field, cold), 0.2, "a click stays a fifth")


func test_wild_tiles_can_only_be_clicked_near_a_building() -> void:
	_start()
	check(land.get_clickable(TREE) == null, "no camp near")
	game.put(&"camp", Vector2i(-2, 0))
	check(land.get_clickable(TREE) == forest, "a camp in reach")
	check(game.settlement.click(TREE), "clicked")
	check_equal(game.get_amount(&"wood"), 1.0, "a full tree falls at the first click")


func test_rocky_ground_is_worked_where_nothing_stands_on_it() -> void:
	var rocks := game.data.add_rocks()
	for hex: Vector2i in [TestWorld.CAMP, Vector2i(0, 3), Vector2i(1, 3)]:
		game.terrain.ground[hex] = TerrainMap.Ground.ROCK
	game.with_deposit(Vector2i(4, 0), &"ore")
	_start()
	check_equal(land.get_hexes(rocks), [Vector2i(0, 3), Vector2i(1, 3)] as Array[Vector2i],
			"neither mountains nor the camp")
	check_equal(land.gather(rocks, Vector2i(0, 3)), game.data.amounts({&"ore": 1}), "stone")
	check(not land.has_forest(Vector2i(1, 3)), "can be built on")


func test_better_tools_make_clicks_count_for_more() -> void:
	_start()
	game.settlement.click(FIELD)
	check_near(land.get_amount(field, FIELD), 0.2, "a fifth")
	game.data.catalog.rules.camp.click_strength = 2.0
	game.settlement.click(FIELD)
	check_near(land.get_amount(field, FIELD), 0.6, "two fifths more")
	game.settlement.click(FIELD)
	check_equal(game.get_amount(&"grain"), 2.0, "harvested once, nothing kept")


func test_some_tiles_hold_several_harvests() -> void:
	_start()
	check_equal(land.get_amount(wildlife, TREE), 3.0, "full")
	for i in 3:
		check(not land.gather(wildlife, TREE).is_empty(), "one more")
	check(land.gather(wildlife, TREE).is_empty(), "nothing left")
	TestWorld.advance(land, 100.0)
	check_near(land.get_amount(wildlife, TREE), 1.0, "one back after its time", 0.01)


func test_clearing_gives_less_while_it_grows_back() -> void:
	_start()
	land.set_amount(forest, TREE, 0.5)
	check_equal(land.clear(TREE)[game.data.resource(&"wood")], 2.0, "half of 4")
	check(not land.has_forest(TREE), "gone")
	check(not land.has(wildlife, TREE), "its game too")


func test_a_better_building_makes_trees_grow_faster() -> void:
	game.data.building(&"camp").gathering.growth_factor = 2.0
	_start()
	check_near(land.get_grow_seconds(forest, TREE), 20.0, "alone")
	game.put(&"camp", Vector2i(-2, 0))
	game.put(&"camp", Vector2i(-4, 0))
	check_near(land.get_grow_seconds(forest, TREE), 10.0, "two don't add up")


func test_research_can_widen_the_reach() -> void:
	_start()
	var farm := game.data.building(&"farm")
	check(land.get_spots(farm, Vector2i.ZERO).is_empty(), "three steps are too far")
	game.world.modifiers.set_source(Modifiers.Source.RESEARCH, &"a",
			[TestData.modifier(ModifierDef.Stat.REACH, 1.0, [&"farm"])])
	check_equal(land.get_spots(farm, Vector2i.ZERO).size(), 1, "now it reaches")


func _start() -> void:
	land = game.start().settlement.land

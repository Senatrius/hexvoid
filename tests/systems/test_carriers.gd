extends TestCase

const MINE := Vector2i(5, 0)
const SMITH := Vector2i(-4, 0)

var game := TestWorld.new().with_deposit(MINE, &"ore")
var carriers: Carriers
var stores: Stores


func test_goods_count_once_they_reach_the_camp() -> void:
	_start()
	game.put(&"mine", MINE)
	stores.add(MINE, game.data.amounts({&"ore": 25}))
	TestWorld.advance(carriers, 0.1)
	check_equal(stores.get_total(MINE), 15.0, "took a load of 10")
	check_equal(game.get_amount(&"ore"), 0.0, "on its way")
	check_equal(carriers.get_goods_on_the_way(), game.data.amounts({&"ore": 25}), "shown")
	var seconds := game.settlement.ways.get_way_to_camp(MINE).seconds
	TestWorld.advance(carriers, seconds)
	check_equal(game.get_amount(&"ore"), 10.0, "arrived")
	TestWorld.advance(carriers, seconds * 4.0)
	check_equal(game.get_amount(&"ore"), 25.0, "all of it")


func test_both_legs_of_a_trip_wear_the_way() -> void:
	_start()
	game.put(&"mine", MINE)
	stores.add(MINE, game.data.amounts({&"ore": 10}))
	TestWorld.advance(carriers, 30.0)
	check_near(game.settlement.roads.get_wear(Vector2i(2, 0)), 2.0, "there and back")
	check_equal(game.settlement.roads.get_wear(MINE), 0.0, "not the ends")


func test_supply_routes_fill_the_building_first() -> void:
	_start()
	game.put(&"mine", MINE)
	game.put(&"smith", SMITH)
	game.settlement.ways.set_sends_to_production(MINE, true)
	stores.add(MINE, game.data.amounts({&"ore": 60}))
	TestWorld.advance(carriers, 400.0)
	check_equal(stores.get_amount(SMITH, game.data.resource(&"ore")), 40.0, "full: four loads")
	check_equal(game.get_amount(&"ore"), 20.0, "the rest went to the camp")


func test_unused_goods_do_not_block_the_store() -> void:
	_start()
	game.put(&"mine", MINE)
	game.put(&"smith", SMITH)
	game.settlement.ways.set_sends_to_production(MINE, true)
	stores.add(MINE, game.data.amounts({&"ore": 10, &"grain": 10}))
	TestWorld.advance(carriers, 1.0)
	check(not carriers.get_carrier(MINE).is_to_target, "a full load of them goes first")
	TestWorld.advance(carriers, 100.0)
	check_equal(game.get_amount(&"grain"), 10.0, "nobody uses it there, so to the camp")
	check_equal(stores.get_amount(SMITH, game.data.resource(&"ore")), 10.0, "ore still arrives")


func test_carriers_count_on_what_others_bring() -> void:
	_start()
	game.put(&"mine", MINE)
	game.put(&"smith", SMITH)
	game.settlement.ways.set_sends_to_production(MINE, true)
	stores.add(MINE, game.data.amounts({&"ore": 10}))
	check_equal(carriers.get_input_room(SMITH, game.data.resource(&"ore")), 40.0, "empty")
	TestWorld.advance(carriers, 1.0)
	check_equal(carriers.get_input_room(SMITH, game.data.resource(&"ore")), 30.0, "10 on the way")


func test_production_out_of_town_is_supplied_and_emptied() -> void:
	_start()
	game.give({&"ore": 100, &"coal": 100})
	game.put(&"smith", SMITH, 1)
	for i in 200:
		TestWorld.advance(carriers, 1.0)
		TestWorld.advance(game.settlement.production, 1.0)
	check(game.get_amount(&"bar") >= 5.0, "bars came back: %s" % game.get_amount(&"bar"))
	check(game.get_amount(&"ore") < 90.0, "ore went out")


func test_a_load_for_a_building_that_is_gone_goes_to_the_camp() -> void:
	_start()
	game.put(&"mine", MINE)
	game.put(&"smith", SMITH)
	game.settlement.ways.set_sends_to_production(MINE, true)
	stores.add(MINE, game.data.amounts({&"ore": 10}))
	TestWorld.advance(carriers, 1.0)
	check(carriers.get_carrier(MINE).is_to_target, "on its way to the smith")
	game.settlement.buildings.remove(SMITH)
	TestWorld.advance(carriers, 60.0)
	check_equal(game.get_amount(&"ore"), 10.0, "nothing lost")


func test_research_makes_loads_bigger() -> void:
	_start()
	game.world.modifiers.set_source(Modifiers.Source.RESEARCH, &"a",
			[TestData.modifier(ModifierDef.Stat.CARRIER_LOAD, 0.5),
			TestData.modifier(ModifierDef.Stat.CARRIER_SPEED, 1.0)])
	game.put(&"mine", MINE)
	check_equal(stores.get_carrier_load(), 15.0, "10 x 1.5")
	check_near(game.settlement.ways.get_way_to_camp(MINE).seconds, 2.75,
			"twice as fast: 4 steps, one through a field, one into the paved camp", 0.3)


func _start() -> void:
	game.start()
	carriers = game.settlement.carriers
	stores = game.settlement.stores

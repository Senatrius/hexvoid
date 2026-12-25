extends TestCase

var game := TestWorld.new()


func test_upgrades_are_paid_with_what_the_building_makes() -> void:
	game.with_deposit(Vector2i(4, 0), &"ore")
	game.data.building(&"mine").level_price = 10.0
	game.start().give({&"grain": 100, &"ore": 100})
	var mine := game.put(&"mine", Vector2i(4, 0), 1)
	check_equal(game.settlement.upgrades.buy(mine, BuyAmount.levels(2)), 2, "two levels")
	check_equal(game.get_amount(&"ore"), 75.0, "10 + 15")
	check_equal(game.get_amount(&"grain"), 100.0, "nothing else")
	check_near(game.settlement.work_speed.get_skill(mine), 1.2, "a tenth faster each")


func test_upgrades_stay_with_one_building() -> void:
	game.start().give({&"grain": 100})
	var farm := game.put(&"farm", Vector2i(1, 0))
	var other := game.put(&"farm", Vector2i(-1, 0))
	game.settlement.upgrades.buy(farm, BuyAmount.levels(1))
	check_equal([farm.level, other.level], [1, 0], "levels")


func test_some_have_a_last_level_and_some_none_at_all() -> void:
	game.data.building(&"farm").max_level = 2
	game.start().give({&"grain": 1000})
	var farm := game.put(&"farm", Vector2i(1, 0))
	check_equal(game.settlement.upgrades.buy(farm, BuyAmount.as_many_as_possible()), 2, "stops")
	var hut := game.put(&"hut", Vector2i(-1, 0))
	check_equal(game.settlement.upgrades.buy(hut, BuyAmount.levels(1)), 0, "homes have none")


func test_every_tenth_level_adds_to_what_a_building_makes() -> void:
	var rules := BuildingRules.new()
	rules.output_per_milestone = 0.5
	check_equal([0, 9, 10, 19, 20].map(rules.get_output_factor), [1.0, 1.0, 1.5, 1.5, 2.0],
			"times more")
	check_equal([0, 9, 10].map(rules.get_next_milestone), [10, 10, 20], "what comes next")


func test_milestones_count_for_every_kind_of_work() -> void:
	game.with_deposit(Vector2i(4, 0), &"ore")
	game.data.catalog.rules.buildings.output_per_milestone = 0.5
	game.data.catalog.rules.buildings.speed_per_level = 0.0
	game.start().give({&"ore": 100, &"coal": 100})
	var settlement := game.settlement
	var ore := game.data.resource(&"ore")
	var bar := game.data.resource(&"bar")
	var mine := game.put(&"mine", Vector2i(4, 0), 1)
	var smith := game.put(&"smith", Vector2i(1, 0), 1)
	mine.level = 10
	smith.level = 10
	TestWorld.advance(settlement.mining, 10.0)
	check_near(settlement.stores.get_amount(mine.position, ore), 1.5, "one bigger piece of ore")
	check_near(settlement.mining.get_output_per_minute(mine)[ore], 9.0, "as shown")
	TestWorld.advance(settlement.production, 10.0)
	check_near(game.get_amount(&"bar"), 1.5, "one bigger batch")
	check_near(game.get_amount(&"ore"), 98.0, "from the same ingredients")
	check_near(settlement.production.get_output_per_minute(smith)[bar], 9.0, "as shown")


func test_harvests_grow_with_milestones() -> void:
	game.data.catalog.rules.buildings.output_per_milestone = 0.5
	game.start()
	var field := Vector2i(2, 0)
	game.plant([field] as Array[Vector2i])
	var farm := game.put(&"farm", Vector2i(1, 0), 1)
	var grain := game.data.resource(&"grain")
	var before := game.settlement.gathering.get_output_per_minute(farm)[grain]
	farm.level = 10
	check(game.settlement.gathering.get_output_per_minute(farm)[grain] >= before * 1.5, "shown")
	var harvest := game.settlement.land.get_yield(game.data.tile(&"field"), field)[grain]
	for i in 600:
		game.settlement.land.tick(0.1)
		game.settlement.gathering.tick(0.1)
		if game.settlement.stores.get_amount(farm.position, grain) > 0.0:
			break
	check_near(game.settlement.stores.get_amount(farm.position, grain), harvest * 1.5, "stored")

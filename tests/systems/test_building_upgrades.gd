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

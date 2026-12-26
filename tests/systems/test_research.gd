extends TestCase

var game := TestWorld.new().start()
var research := game.world.research
var axes := game.data.catalog.research[&"axes"]


func test_research_is_known_once_its_price_was_seen() -> void:
	check(not research.is_known(axes, game.settlement.storage), "no bars yet")
	check_equal(research.buy(axes, BuyAmount.levels(1), game.settlement.storage), 0, "not for sale")
	game.give({&"bar": 1})
	check(research.is_known(axes, game.settlement.storage), "a bar was made")


func test_levels_cost_more_and_stop_at_the_last() -> void:
	game.give({&"bar": 1000})
	var storage := game.settlement.storage
	check_equal(research.buy(axes, BuyAmount.levels(1), storage), 1, "one")
	check_equal(game.get_amount(&"bar"), 990.0, "10")
	check_equal(research.buy(axes, BuyAmount.as_many_as_possible(), storage), 2, "up to the last")
	check_equal(game.get_amount(&"bar"), 930.0, "20 + 40")
	check(research.is_finished(axes), "finished")


func test_every_settlement_has_the_bonus() -> void:
	game.give({&"bar": 30})
	research.buy(axes, BuyAmount.levels(2), game.settlement.storage)
	var camp := game.data.building(&"camp")
	check_near(game.settlement.modifiers.get_factor(ModifierDef.Stat.WORK_SPEED, camp), 2.0, "camps")
	check_near(game.settlement.modifiers.get_factor(ModifierDef.Stat.WORK_SPEED,
			game.data.building(&"farm")), 1.0, "nobody else")

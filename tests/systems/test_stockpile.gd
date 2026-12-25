extends TestCase

var data := TestData.new()


func test_paying_takes_everything_or_nothing() -> void:
	var stock := Stockpile.new()
	stock.add_all(data.amounts({&"grain": 10, &"wood": 1}))
	check(not stock.pay(data.amounts({&"grain": 5, &"wood": 2})), "too little wood")
	check_equal(stock.get_amount(&"grain"), 10.0, "nothing half-taken")
	check(stock.pay(data.amounts({&"grain": 5, &"wood": 1})), "enough")
	check_equal(stock.get_amount(&"grain"), 5.0, "grain left")


func test_fractions_never_block_a_whole_price() -> void:
	var stock := Stockpile.new()
	for i in 10:
		stock.add(&"grain", 0.1)
	check(stock.has(&"grain", 1.0), "ten tenths are one")


func test_prices_round_up_but_not_by_a_hair() -> void:
	var price := Amounts.rounded_up(data.amounts({&"grain": 12.2, &"wood": 12.0000001, &"ore": 0}))
	check_equal(price[data.resource(&"grain")], 13.0, "rounded up")
	check_equal(price[data.resource(&"wood")], 12.0, "a hair above")
	check(not price.has(data.resource(&"ore")), "free things aren't listed")


func test_buying_several_levels() -> void:
	var stock := Stockpile.new()
	stock.add(&"bar", 70)
	var cost_at := func(level: int) -> Dictionary[ResourceDef, float]:
		return data.amounts({&"bar": 10 * pow(2, level)})
	check_equal(BuyAmount.levels(1).plan(0, 0, cost_at, stock).levels, 1, "one")
	var most := BuyAmount.as_many_as_possible().plan(0, 0, cost_at, stock)
	check_equal(most.levels, 3, "10 + 20 + 40")
	check_equal(most.cost[data.resource(&"bar")], 70.0, "their price")
	check_equal(BuyAmount.as_many_as_possible().plan(0, 2, cost_at, stock).levels, 2, "last level")
	check_equal(BuyAmount.share_of_stock(0.5).plan(0, 0, cost_at, stock).levels, 2, "half: 35")
	check_equal(BuyAmount.levels(5).plan(3, 0, cost_at, stock).levels, 0, "80 is too much")


func test_buying_always_ends() -> void:
	var stock := Stockpile.new()
	stock.add(&"bar", 1e14)
	var cost_at := func(_level: int) -> Dictionary[ResourceDef, float]:
		return data.amounts({&"bar": 1})
	check_equal(BuyAmount.as_many_as_possible().plan(0, 0, cost_at, stock).levels,
			BuyAmount.MAX_LEVELS_AT_ONCE, "stops somewhere")

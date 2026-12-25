extends TestCase

var game := TestWorld.new()
var prices: Prices


func test_each_building_costs_more() -> void:
	_start()
	_check_cost(&"farm", {&"grain": 20})
	game.put(&"farm", Vector2i(1, 0))
	_check_cost(&"farm", {&"grain": 40})
	game.put(&"farm", Vector2i(-1, 0))
	_check_cost(&"farm", {&"grain": 80})


func test_better_versions_count_as_well() -> void:
	_start()
	game.put(&"hut", Vector2i(1, 0))
	game.put(&"house", Vector2i(-1, 0))
	_check_cost(&"hut", {&"wood": 40})
	_check_cost(&"house", {&"wood": 100})


func test_the_first_one_can_have_its_own_price() -> void:
	game.data.building(&"camp").first_cost = game.data.amounts({&"grain": 5})
	_start()
	_check_cost(&"camp", {&"grain": 5})
	game.put(&"camp", Vector2i(1, 0))
	_check_cost(&"camp", {&"grain": 30, &"wood": 10})
	game.put(&"camp", Vector2i(-1, 0))
	_check_cost(&"camp", {&"grain": 60, &"wood": 20})


func test_later_ones_need_more_kinds_of_things() -> void:
	var later := LaterCost.new()
	later.resource = game.data.resource(&"bar")
	later.first_at = 2
	later.amount = 5.0
	game.data.building(&"farm").later_costs = [later]
	_start()
	_check_cost(&"farm", {&"grain": 20})
	game.put(&"farm", Vector2i(1, 0))
	_check_cost(&"farm", {&"grain": 40, &"bar": 5})
	game.put(&"farm", Vector2i(-1, 0))
	_check_cost(&"farm", {&"grain": 80, &"bar": 15})


func test_research_and_places_make_building_cheaper() -> void:
	var clay := LandmarkDef.new()
	clay.modifiers = [TestData.modifier(ModifierDef.Stat.BUILD_PRICE, -0.5)]
	clay.reach = 1
	game.with_landmark(Vector2i(4, 0), clay)
	_start()
	game.world.modifiers.set_source(Modifiers.Source.RESEARCH, &"a",
			[TestData.modifier(ModifierDef.Stat.BUILDING_WOOD, 1.0)])
	_check_cost(&"camp", {&"grain": 30, &"wood": 5})
	check_equal(prices.get_building_cost(game.data.building(&"camp"), Vector2i(4, 1)),
			game.data.amounts({&"grain": 15, &"wood": 3}), "half near the clay, rounded up")


func test_crowding_a_farm_and_building_more_make_fields_dear() -> void:
	_start()
	var field := game.data.tile(&"field")
	game.put(&"farm", Vector2i(1, 0))
	check_equal(prices.get_tile_cost(field), game.data.amounts({&"grain": 10}), "the first")
	game.plant([Vector2i(2, 0), Vector2i(2, 1)])
	check_equal(prices.get_tile_cost(field), game.data.amounts({&"grain": 40}), "10 x 2 x 2")
	game.put(&"farm", Vector2i(-1, 0))
	check_equal(prices.get_tile_cost(field), game.data.amounts({&"grain": 60}), "10 x 2 x 3")


func _start() -> void:
	prices = game.start().settlement.construction.prices


func _check_cost(id: StringName, expected: Dictionary) -> void:
	check_equal(prices.get_building_cost(game.data.building(id)), game.data.amounts(expected),
			"price of a %s" % id)

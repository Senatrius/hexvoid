extends TestCase

const IN_TOWN := Vector2i(1, 0)
const OUTSIDE := Vector2i(-4, 0)

var game := TestWorld.new()
var production: Production


func test_workers_turn_ingredients_into_products() -> void:
	_start({&"ore": 10, &"coal": 10})
	var smith := game.put(&"smith", IN_TOWN, 2)
	TestWorld.advance(production, 20.0)
	check_equal(game.get_amount(&"bar"), 4.0, "10 s each, two workers")
	check_equal(game.get_amount(&"ore"), 2.0, "two per bar")
	check_equal(game.get_amount(&"coal"), 6.0, "one per bar")
	check_near(production.get_output_per_minute(smith)[game.data.resource(&"bar")], 12.0, "shown")
	TestWorld.advance(production, 60.0)
	check_equal(game.get_amount(&"bar"), 5.0, "stops without ore")


func test_the_player_picks_the_recipe() -> void:
	_start({&"grain": 100, &"ore": 100, &"coal": 100})
	var smith := game.put(&"smith", IN_TOWN, 1)
	TestWorld.advance(production, 5.0)
	check(production.set_recipe(smith, game.data.catalog.recipes[&"write"]), "changed")
	check_equal(smith.progress, 0.0, "starts from nothing")
	TestWorld.advance(production, 5.0)
	check_equal(game.get_amount(&"knowledge"), 1.0, "writes")
	check_equal(game.get_amount(&"bar"), 0.0, "and doesn't smelt")


func test_a_work_list_makes_the_first_that_is_possible() -> void:
	var recipes := game.data.catalog.recipes
	_start({&"grain": 100, &"ore": 4, &"coal": 100})
	var smith := game.put(&"smith", IN_TOWN, 1)
	check(production.set_work_list(smith, [recipes[&"smelt"], recipes[&"write"]]), "both")
	TestWorld.advance(production, 20.0)
	check_equal(game.get_amount(&"bar"), 2.0, "bars come first")
	check_equal(game.get_amount(&"knowledge"), 0.0, "books wait")
	TestWorld.advance(production, 12.0)
	check_equal(game.get_amount(&"knowledge"), 2.0, "until the ore is gone")
	game.give({&"ore": 2})
	TestWorld.advance(production, 13.1)
	check_equal(game.get_amount(&"knowledge"), 3.0, "the book is finished")
	check_equal(game.get_amount(&"bar"), 3.0, "then a bar")


func test_a_work_list_goes_on_when_stores_are_full() -> void:
	var recipes := game.data.catalog.recipes
	_start({&"grain": 100, &"ore": 100, &"coal": 100, &"bar": 1000})
	var smith := game.put(&"smith", IN_TOWN, 1)
	production.set_work_list(smith, [recipes[&"smelt"], recipes[&"write"]])
	TestWorld.advance(production, 10.0)
	check_equal(game.get_amount(&"knowledge"), 2.0, "no room for bars")
	check_equal(game.settlement.goods.get_main_product(smith).id, &"bar",
			"levels are still paid with bars")
	check(not production.set_work_list(smith, []), "it always makes something")


func test_work_lists_are_saved() -> void:
	var recipes := game.data.catalog.recipes
	_start({&"grain": 100})
	var smith := game.put(&"smith", IN_TOWN, 1)
	var both: Array[RecipeDef] = [recipes[&"smelt"], recipes[&"write"]]
	production.set_work_list(smith, both)
	TestWorld.advance(production, 1.0)
	var data := production.to_save_data()
	production.set_recipe(smith, recipes[&"smelt"])
	production.load_save_data(data, game.data.catalog)
	check_equal(production.get_work_list(smith), both, "in the same order")
	check_equal(production.get_recipe(smith), recipes[&"write"], "and what it was at")
	data.recipes[IN_TOWN] = "write"
	data.erase("current")
	production.load_save_data(data, game.data.catalog)
	check_equal(production.get_work_list(smith), [recipes[&"write"]] as Array[RecipeDef],
			"older saves have only one")


func test_production_out_of_town_changes_its_recipe() -> void:
	var recipes := game.data.catalog.recipes
	_start({&"grain": 300, &"ore": 10, &"coal": 100})
	var smith := game.put(&"smith", OUTSIDE, 1)
	smith.is_in_town = false
	production.set_work_list(smith, [recipes[&"smelt"], recipes[&"write"]])
	TestWorld.advance(game.settlement, 240.0)
	check_equal(game.get_amount(&"bar"), 5.0, "all the ore, and all of it arrived")
	check(game.get_amount(&"knowledge") > 10.0, "then books")


func test_recipes_can_need_a_discovery() -> void:
	game.data.catalog.recipes[&"write"].discovery_req = [game.data.catalog.discoveries[&"metal"]]
	_start({})
	var smith := game.put(&"smith", IN_TOWN)
	check_equal(production.get_recipes(smith).size(), 1, "one to pick from")
	check(not production.set_recipe(smith, game.data.catalog.recipes[&"write"]), "not known")


func test_clicks_and_workers_share_the_progress() -> void:
	_start({&"ore": 10, &"coal": 10})
	var smith := game.put(&"smith", IN_TOWN, 1)
	for i in 2:
		check(game.settlement.click(IN_TOWN), "a click works")
	check_near(smith.progress, 0.5, "half by two of four clicks")
	TestWorld.advance(production, 5.1)
	check_equal(game.get_amount(&"bar"), 1.0, "the worker did the rest")
	game.settlement.storage.set_amount(&"ore", 0)
	check(not game.settlement.click(IN_TOWN), "nothing to work with")


func test_crafts_leave_what_homes_need() -> void:
	_start({&"grain": 62, &"wood": 100})
	game.put(&"hut", Vector2i(-1, 0))
	var smith := game.put(&"smith", IN_TOWN, 1)
	production.set_recipe(smith, game.data.catalog.recipes[&"write"])
	check(not production.can_make(smith), "60 are kept for the hut, 2 aren't enough")
	game.give({&"grain": 1})
	check(production.can_make(smith), "3 are")


func test_buildings_take_turns_at_scarce_ingredients() -> void:
	_start({})
	var writer := game.put(&"smith", IN_TOWN, 1)
	var other := BuildingDef.new()
	other.id = &"mill"
	other.production = ProductionSpec.new()
	var big := RecipeDef.new()
	big.input = game.data.amounts({&"grain": 9})
	big.output = game.data.amounts({&"meat": 1})
	big.seconds = 5.0
	other.production.recipes = [big]
	game.settlement.buildings.build(other, Vector2i(0, 1)).worker_count = 1
	production.set_recipe(writer, game.data.catalog.recipes[&"write"])
	for i in 240:
		# Less than even one of them could use.
		game.give({&"grain": 0.5})
		TestWorld.advance(production, 1.0)
	check(game.get_amount(&"meat") >= 5.0, "the one that needs more gets its turns")
	check(game.get_amount(&"knowledge") >= 5.0, "so does the other")


func test_a_full_product_stops_its_building() -> void:
	_start({&"ore": 10, &"coal": 10, &"bar": 999})
	game.put(&"smith", IN_TOWN, 1)
	TestWorld.advance(production, 60.0)
	check_equal(game.get_amount(&"bar"), 1000.0, "full")
	check_equal(game.get_amount(&"ore"), 8.0, "nothing wasted")


func test_better_buildings_make_more_from_the_same() -> void:
	game.data.building(&"smith").production.output_factor = 2.0
	_start({&"ore": 2, &"coal": 1})
	game.put(&"smith", IN_TOWN, 1)
	TestWorld.advance(production, 10.1)
	check_equal(game.get_amount(&"bar"), 2.0, "two from one batch")


func test_out_of_town_only_what_was_brought_counts() -> void:
	_start({&"ore": 10, &"coal": 10})
	game.put(&"smith", OUTSIDE, 1)
	TestWorld.advance(production, 20.0)
	check_equal(game.get_amount(&"ore"), 10.0, "the camp is far away")
	game.settlement.stores.add(OUTSIDE, game.data.amounts({&"ore": 2, &"coal": 1}))
	TestWorld.advance(production, 10.1)
	check_equal(game.settlement.stores.get_amount(OUTSIDE, game.data.resource(&"bar")), 1.0,
			"waits for the carrier")
	check_equal(game.get_amount(&"bar"), 0.0, "not at the camp yet")


func _start(stock: Dictionary) -> void:
	production = game.start().give(stock).settlement.production

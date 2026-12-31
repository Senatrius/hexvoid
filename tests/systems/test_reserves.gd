extends TestCase

const IN_TOWN := Vector2i(1, 0)

var game := TestWorld.new()
var settlement: Settlement
var reserves: Reserves
var ore: ResourceDef


func _start() -> void:
	game.start()
	settlement = game.settlement
	reserves = settlement.reserves
	ore = game.data.resource(&"ore")
	game.give({&"ore": 110, &"coal": 1000, &"grain": 100})


func test_workshops_leave_what_the_player_keeps() -> void:
	_start()
	var smith := game.put(&"smith", IN_TOWN, 1)
	check(reserves.set_share(ore, 0.1), "a tenth of 1000")
	TestWorld.advance(settlement.production, 100.0)
	check_equal(game.get_amount(&"ore"), 100.0, "the rest is left")
	check_equal(game.get_amount(&"bar"), 5.0, "made of what was free")
	check(not settlement.click(IN_TOWN), "clicks don't take it either")
	check(settlement.storage.pay(game.data.amounts({&"ore": 50})), "the player can")
	reserves.set_share(ore, 0.0)
	check(settlement.production.can_make(smith), "nothing is kept any more")


func test_a_work_list_goes_on_with_something_else() -> void:
	_start()
	var recipes := game.data.catalog.recipes
	var smith := game.put(&"smith", IN_TOWN, 1)
	settlement.production.set_work_list(smith, [recipes[&"smelt"], recipes[&"write"]])
	reserves.set_share(ore, 0.2)
	TestWorld.advance(settlement.production, 11.0)
	check_equal(game.get_amount(&"knowledge"), 2.0, "books instead of bars")


func test_carriers_do_not_take_it_out_of_town() -> void:
	_start()
	var smith := game.put(&"smith", Vector2i(-4, 0), 1)
	smith.is_in_town = false
	reserves.set_share(ore, 0.1)
	TestWorld.advance(settlement, 200.0)
	check_equal(game.get_amount(&"ore"), 100.0, "stays at the camp")


func test_it_is_kept_while_away() -> void:
	_start()
	game.put(&"smith", IN_TOWN, 1)
	reserves.set_share(ore, 0.1)
	TimeAway.apply(settlement, 3600.0)
	check_near(game.get_amount(&"ore"), 100.0, "as while playing")


func test_it_grows_with_the_stores_and_is_saved() -> void:
	_start()
	reserves.set_share(ore, 0.3)
	game.put(&"barn", Vector2i(0, 1))
	check_near(reserves.get_kept(ore), 600.0, "of 2000")
	check(reserves.set_share(ore, 2.0), "no more than the most")
	check_equal(reserves.get_share(ore), Reserves.MOST, "something is always left to use")
	check(not reserves.set_share(ore, 1.0), "nothing changes")
	var loaded := World.from_save_data(game.world.to_save_data(), game.data.catalog).current
	check_equal(loaded.reserves.get_share(ore), Reserves.MOST, "after loading")


func test_upkeep_still_counts() -> void:
	_start()
	game.put(&"hut", Vector2i(-1, 0))
	var grain := game.data.resource(&"grain")
	var needed := settlement.upkeep.get_reserve()[grain]
	reserves.set_share(ore, 0.1)
	check_equal(reserves.get_all()[grain], needed, "what homes need")
	reserves.set_share(grain, 0.1)
	check_equal(reserves.get_all()[grain], maxf(needed, reserves.get_kept(grain)),
			"whichever is more")

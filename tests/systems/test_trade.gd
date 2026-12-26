extends TestCase
## Trade routes: when wagons leave, how much they take, and what comes of it.

const EAST := Vector2i(1, 0)
const MINUTE := 60.0

var game := TestWorld.new(4)
var trade: TradeRoutes
var home: Settlement
var east: Settlement


func _init() -> void:
	game.data.add_regions()
	var rules := game.data.catalog.rules.trade
	rules.trade_discovery = game.data.catalog.discoveries[&"metal"]
	rules.wagon_load = 50.0
	rules.wagon_cost = game.data.amounts({&"wood": 10})
	rules.wagon_cost_growth = 2.0
	rules.minutes_per_region = 10.0
	rules.kept_share = 0.2
	rules.least_load = 0.25
	game.data.catalog.rules.storage.base_capacity = 200.0


func test_trade_has_to_be_learnt() -> void:
	_start(false)
	check(not trade.open(World.HOME, EAST, _get(&"ore")), "nobody knows how")
	_learn()
	check(trade.open(World.HOME, EAST, _get(&"ore")), "now they do")


func test_every_wagon_costs_more() -> void:
	_start()
	check_equal(game.world.wagons.get_cost(), game.data.amounts({&"wood": 40}), "the third")
	home.storage.set_amount(&"wood", 100.0)
	check(game.world.wagons.build(home.storage), "built")
	check_near(home.storage.get_amount(&"wood"), 60.0, "paid")
	check(not game.world.wagons.build(home.storage), "80 is too much now")
	check_equal(game.world.wagons.count, 3, "three")


func test_a_route_fills_the_stores_up_to_its_level() -> void:
	_start()
	var route := _open(&"ore")
	trade.tick(game.world, MINUTE)
	check_near(home.storage.get_amount(&"ore"), 150.0, "one load left")
	check_equal(trade.get_status(route, game.world), TradeRoutes.Status.GOING, "on the way")
	trade.tick(game.world, 10 * MINUTE)
	check_near(east.storage.get_amount(&"ore"), 50.0, "arrived")
	check_equal(trade.get_status(route, game.world), TradeRoutes.Status.RETURNING, "coming back")
	trade.tick(game.world, 20 * MINUTE)
	check_near(east.storage.get_amount(&"ore"), 100.0, "a second load")
	trade.tick(game.world, 60 * MINUTE)
	check_near(east.storage.get_amount(&"ore"), 100.0, "half full is enough")
	check_near(home.storage.get_amount(&"ore"), 100.0, "nothing got lost")
	check_equal(trade.get_status(route, game.world), TradeRoutes.Status.FULL, "waiting")
	route.fill_share = 1.0
	home.storage.set_amount(&"ore", 200.0)
	trade.tick(game.world, 60 * MINUTE)
	check_near(east.storage.get_amount(&"ore"), 200.0, "until the player wants more")


func test_small_amounts_are_not_worth_a_trip() -> void:
	_start()
	_open(&"ore")
	east.storage.set_amount(&"ore", 90.0)
	trade.tick(game.world, 60 * MINUTE)
	check_near(east.storage.get_amount(&"ore"), 90.0, "10 is less than a quarter of a load")
	east.storage.set_amount(&"ore", 80.0)
	trade.tick(game.world, 60 * MINUTE)
	check_near(east.storage.get_amount(&"ore"), 100.0, "20 is enough")


func test_nobody_gives_away_the_last() -> void:
	_start()
	var route := _open(&"ore")
	home.storage.set_amount(&"ore", 60.0)
	trade.tick(game.world, 60 * MINUTE)
	check_near(home.storage.get_amount(&"ore"), 40.0, "a fifth of the stores stays")
	check_equal(trade.get_status(route, game.world), TradeRoutes.Status.SHORT, "and it says so")


func test_the_same_goods_go_one_way_only() -> void:
	_start()
	_open(&"ore")
	check(not trade.can_open(World.HOME, EAST, _get(&"ore")), "not twice")
	check(not trade.can_open(EAST, World.HOME, _get(&"ore")), "nor back")
	check(trade.can_open(EAST, World.HOME, _get(&"coal")), "but something else")
	check(not trade.can_open(EAST, EAST, _get(&"coal")), "and not in circles")


func test_wagons_are_shared() -> void:
	_start()
	var ore := _open(&"ore")
	var coal := _open(&"coal")
	check_equal([ore.wagons, coal.wagons], [1, 1], "each gets one")
	check(not trade.add_wagon(ore), "there are only two")
	trade.remove_wagon(coal)
	check(trade.add_wagon(ore), "now there is one more")
	trade.tick(game.world, MINUTE)
	trade.remove_wagon(ore)
	check_equal(trade.get_free_wagons(), 0, "that one is still on the road")
	check(not trade.add_wagon(coal), "so nobody else can use it")
	check(trade.add_wagon(ore), "but it can be put back")
	trade.remove_wagon(ore)
	trade.tick(game.world, 20 * MINUTE)
	check(trade.add_wagon(coal), "free once it is back")


func test_two_routes_for_the_same_goods_count_together() -> void:
	_start()
	var south := game.world.found_settlement(Vector2i(0, 1), TestWorld.new(4).terrain,
			TestWorld.new(4).layout)
	_region(Vector2i(0, 1)).is_scouted = true
	south.storage.set_amount(&"ore", 200.0)
	game.data.catalog.rules.trade.wagon_load = 100.0
	_open(&"ore")
	check(trade.open(Vector2i(0, 1), EAST, _get(&"ore")), "from the south too")
	trade.tick(game.world, 60 * MINUTE)
	check_near(east.storage.get_amount(&"ore"), 100.0, "not twice as much")


func test_what_no_longer_fits_comes_back() -> void:
	_start()
	var route := _open(&"ore")
	route.fill_share = 1.0
	trade.tick(game.world, MINUTE)
	route.wagons = 0
	east.storage.set_amount(&"ore", 180.0)
	trade.tick(game.world, 60 * MINUTE)
	check_near(east.storage.get_amount(&"ore"), 200.0, "full")
	check_near(home.storage.get_amount(&"ore"), 180.0, "the rest went home")


func test_ending_a_route_loses_nothing() -> void:
	_start()
	var route := _open(&"ore")
	trade.tick(game.world, MINUTE)
	trade.close(route, game.world)
	check_near(home.storage.get_amount(&"ore"), 200.0, "back in the stores")
	check_equal(trade.get_free_wagons(), 2, "free again")


func test_better_wagons_take_more() -> void:
	_start()
	var before := game.world.wagons.get_load(_get(&"ore"))
	game.world.bonuses.set_source(Bonuses.Source.RESEARCH, &"wagons",
			[TestData.modifier(ModifierDef.Stat.WAGON_LOAD, 0.5)])
	check_near(game.world.wagons.get_load(_get(&"ore")), before * 1.5, "half as much again")


func test_trade_goes_on_while_the_game_is_closed() -> void:
	_start()
	var hut := game.data.building(&"hut")
	hut.upkeep = game.data.amounts({&"grain": 1})
	east.buildings.build(hut, Vector2i(1, 0))
	east.storage.set_amount(&"grain", 0.0)
	var route := _open(&"grain")
	trade.tick(game.world, MINUTE)
	var data := game.world.to_save_data()
	var loaded := World.from_save_data(data, game.data.catalog)
	check_equal(loaded.to_save_data().trade, data.trade, "saved as it was")
	check_equal(loaded.wagons.count, 2, "with the wagons")
	check_equal(loaded.trade.routes[0].fill_share, route.fill_share, "and its level")
	loaded.pass_time(2 * 60 * MINUTE)
	check(loaded.get_settlement(EAST).storage.get_amount(&"grain") > 20.0,
			"fed all along, though 2 hours need 120")
	# A single load is 50.
	check(loaded.get_settlement(World.HOME).storage.get_amount(&"grain") < 100.0,
			"by more than one trip")


func _start(does_know := true) -> void:
	home = game.start().settlement
	trade = game.world.trade
	_region(EAST).is_scouted = true
	var there := TestWorld.new(4)
	east = game.world.found_settlement(EAST, there.terrain, there.layout)
	for id: StringName in [&"grain", &"ore", &"coal"]:
		home.storage.set_amount(id, 200.0)
	game.world.wagons.count = 2
	if does_know:
		_learn()


func _learn() -> void:
	game.give({&"knowledge": 10})
	game.world.discoveries.make(
			game.data.catalog.rules.trade.trade_discovery, home.storage)


func _open(id: StringName) -> TradeRoute:
	trade.open(World.HOME, EAST, _get(id))
	return trade.routes[-1]


func _region(hex: Vector2i) -> WorldRegion:
	return game.world.map.get_region(hex)


func _get(id: StringName) -> ResourceDef:
	return game.data.resource(id)

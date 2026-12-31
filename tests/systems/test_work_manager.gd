extends TestCase
## People who find their work by themselves.

const MINE := Vector2i(2, 0)
const CHECK := 11.0

var game := TestWorld.new().with_deposit(MINE, &"ore")
var settlement: Settlement
var orders: WorkOrders
var mine: BuildingInstance
var smith: BuildingInstance


func _start() -> void:
	# The small stores here don't last long.
	game.data.catalog.rules.workers.lasting_minutes = 10.0
	game.start()
	settlement = game.settlement
	orders = settlement.work_orders
	mine = game.put(&"mine", MINE)
	smith = game.put(&"smith", Vector2i(-1, 0))
	settlement.workforce.count = 2


func test_nobody_moves_unless_the_player_wants_it() -> void:
	_start()
	TestWorld.advance(game.world, 60.0)
	check_equal(settlement.workforce.get_idle_count(), 2, "nothing is ticked")
	orders.set_group_managed(orders.get_group_of(mine), true)
	TestWorld.advance(game.world, CHECK)
	check_equal(mine.worker_count, 2, "both go to the mine")


func test_only_ticked_workplaces_get_people() -> void:
	_start()
	game.give({&"ore": 1000, &"coal": 1000})
	mine.worker_count = 2
	orders.set_group_managed(orders.get_group_of(mine), true)
	TestWorld.advance(game.world, CHECK)
	check_equal(smith.worker_count, 0, "the smithy isn't ticked")
	orders.set_group_managed(orders.get_group_of(smith), true)
	TestWorld.advance(game.world, CHECK)
	check(smith.worker_count > 0, "now they go where bars are of use")


func test_nobody_walks_back_and_forth() -> void:
	_start()
	orders.set_everything_managed(true)
	game.give({&"ore": 900, &"coal": 900, &"grain": 900})
	var changes: Array[int] = []
	settlement.workforce.assigned.connect(func() -> void: changes[-1] += 1)
	for i in 360:
		changes.append(0)
		TestWorld.advance(game.world, 10.0)
		# Something is used all the time, so stores are never full for long.
		settlement.storage.pay(game.data.amounts({&"bar": 1}))
	var last := -1000
	for i in changes.size():
		if changes[i] > 0:
			check(i - last >= 17, "%d s after the last move" % ((i - last) * 10))
			last = i


func test_some_are_kept_free() -> void:
	_start()
	mine.worker_count = 2
	game.give({&"ore": 1000})
	orders.set_everything_managed(true)
	orders.free_count = 1
	TestWorld.advance(game.world, CHECK)
	check_equal(settlement.workforce.get_idle_count(), 1, "one of them stops working")


func test_people_help_out_where_something_is_missing() -> void:
	_start()
	mine.worker_count = 2
	game.give({&"ore": 900})
	var farm := game.put(&"farm", Vector2i(0, 2))
	settlement.land.plant(game.data.catalog.tiles[&"field"], Vector2i(0, 3))
	game.put(&"hut", Vector2i(0, 1))
	orders.set_everything_managed(true)
	TestWorld.advance(game.world, 400.0)
	check(farm.worker_count > 0, "the hut has nothing to eat, ore lasts")


func test_it_goes_on_while_away() -> void:
	_start()
	mine.worker_count = 2
	game.give({&"coal": 1000})
	orders.set_everything_managed(true)
	game.world.pass_time(8.0 * 3600.0)
	check(game.get_amount(&"bar") > 0.0, "somebody made bars out of the ore")


func test_switches_are_saved() -> void:
	_start()
	orders.set_everything_managed(true)
	orders.set_group_managed(orders.get_group_of(smith), false)
	orders.free_count = 1
	check(orders.is_managed(mine), "everything")
	check(not orders.is_managed(smith), "but that")
	check(not orders.is_everything_managed(), "so not everything")
	var loaded := WorkOrders.new(settlement.buildings, settlement.goods,
			game.data.catalog.buildings.values())
	loaded.load_save_data(orders.to_save_data())
	check(loaded.is_managed(mine), "loaded")
	check(not loaded.is_managed(smith), "with its exception")
	check_equal(loaded.free_count, 1, "and who stays free")
	check_equal(orders.get_group_of(mine), &"mine ore", "mines go by what they dig")
	check_equal(orders.get_groups().size(), 2, "the mine and the smithy")
